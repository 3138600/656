<?php
if (!defined('BOOTSTRAP')) { die('Access denied'); }

use Tygh\Registry;
use Tygh\Addons\MsGeminiQuiz\GeminiClient;

if ($mode == 'process_chat') {
    if ($_SERVER['REQUEST_METHOD'] != 'POST') { exit; }

    $product_id = (int)$_REQUEST['product_id'];
    $is_init = !empty($_REQUEST['init']);
    $user_text = trim($_REQUEST['user_text'] ?? '');

    // Инициализируем сессию при старте по клику на кнопку (работает и для гостей)
    if ($is_init) {
        Tygh::$app['session']['gemini_quiz'][$product_id] = [
            'active' => true,
            'messages' => []
        ];
    }

    if (empty(Tygh::$app['session']['gemini_quiz'][$product_id]['active'])) { exit; }
    $session_data = &Tygh::$app['session']['gemini_quiz'][$product_id];

    // Получаем характеристики товара для формирования анкеты
    list($product_features) = fn_get_product_features(['product_id' => $product_id, 'display_on' => 'A'], 0, 'ru');
    
    $expected_features = [];
    if (!empty($product_features)) {
        foreach ($product_features as $f) {
            if (!empty($f['description'])) {
                $expected_features[] = $f['description'];
            }
        }
    }
    
    // ДОБАВЛЯЕМ СБОР КОНТАКТОВ: ИИ теперь обязан спросить имя и телефон у гостя
    $expected_features[] = 'Имя клиента';
    $expected_features[] = 'Контактный телефон';

    $features_list_text = implode(', ', $expected_features);

    if ($is_init && empty($session_data['messages'])) {
        $user_text = "Привет! Я хочу получить персональное предложение. Выступи в роли премиум-брокера. Твоя задача выяснить у меня следующие данные: [ " . $features_list_text . " ]. Задавай мне вопросы СТРОГО ПО ОДНОМУ. Как только соберешь все данные — сообщи об этом.";
    }

    if (empty($user_text)) { exit; }

    $session_data['messages'][] = ['role' => 'user', 'text' => $user_text];

    $contents = [];
    foreach ($session_data['messages'] as $msg) {
        $contents[] = [
            'role' => $msg['role'] == 'user' ? 'user' : 'model',
            'parts' => [['text' => $msg['role'] == 'user' ? $msg['text'] : json_encode(['message' => $msg['text']], JSON_UNESCAPED_UNICODE)]]
        ];
    }

    // Формируем инструкции для ИИ с требованием выдавать массив подсказок (hints)
    $base_prompt = "Ты — премиальный независимый ИИ-брокер коммерческой недвижимости. Твоя задача: путем диалога выявить потребности клиента.\nСПИСОК ПАРАМЕТРОВ ДЛЯ СБОРА: " . $features_list_text . ".\nПравила:\n1. Задавай вопросы строго по одному.\n2. Будь вежлив, лаконичен и придерживайся минималистичного, профессионального стиля общения.\n3. Когда выяснишь ВСЕ значения, установи is_complete: true и заполни массив extracted_features объектами (name и value).\n4. ВАЖНО: Всегда предлагай 2-4 вероятных варианта ответа (подсказки) для пользователя в массиве hints.";
    
    $system_instruction = db_get_field("SELECT gemini_prompt FROM ?:products WHERE product_id = ?i", $product_id);
    $system_instruction = empty($system_instruction) ? $base_prompt : $system_instruction . "\n\nСПИСОК ПАРАМЕТРОВ ДЛЯ СБОРА: " . $features_list_text . "\nВАЖНО: Всегда предлагай 2-4 коротких варианта ответа (подсказки) в массиве hints.";

    // Структура Structured JSON Output
    $post_data = [
        'systemInstruction' => ['parts' => [['text' => $system_instruction]]],
        'contents' => $contents,
        'generationConfig' => [
            'temperature' => 0.2,
            'responseMimeType' => 'application/json',
            'responseSchema' => [
                'type' => 'OBJECT',
                'properties' => [
                    'message' => ['type' => 'STRING'],
                    'is_complete' => ['type' => 'BOOLEAN'],
                    'hints' => [
                        'type' => 'ARRAY',
                        'items' => ['type' => 'STRING']
                    ],
                    'extracted_features' => [
                        'type' => 'ARRAY',
                        'items' => [
                            'type' => 'OBJECT',
                            'properties' => [
                                'name' => ['type' => 'STRING'],
                                'value' => ['type' => 'STRING']
                            ],
                            'required' => ['name', 'value']
                        ]
                    ]
                ],
                'required' => ['message', 'is_complete']
            ]
        ]
    ];

    $class_path = Registry::get('config.dir.addons') . 'ms_gemini_quiz/Tygh/Addons/MsGeminiQuiz/GeminiClient.php';
    if (file_exists($class_path)) { require_once $class_path; }
    
    $gemini = new \Tygh\Addons\MsGeminiQuiz\GeminiClient();
    $result = $gemini->sendRequest($post_data);

    if (isset($result['success']) && $result['success']) {
        $raw_data = trim($result['data']);
        $ai_response = json_decode($raw_data, true);

        if (is_array($ai_response) && !empty($ai_response['message'])) {
            // Сохраняем только текст ответа в историю сессии
            $session_data['messages'][] = ['role' => 'model', 'text' => $ai_response['message']];
            
            // Если ИИ собрал все данные — создаем заявку на обратный звонок
            if (!empty($ai_response['is_complete'])) {
                
                $customer_name = 'Гость (ИИ Квиз)';
                $customer_phone = 'Не указан';
                
                // Если пользователь авторизован, подтянем его данные как резервные
                if (!empty($auth['user_id'])) {
                    $user_info = fn_get_user_info($auth['user_id']);
                    $customer_name = !empty($user_info['firstname']) ? trim($user_info['firstname'] . ' ' . $user_info['lastname']) : $customer_name;
                    $customer_phone = !empty($user_info['phone']) ? $user_info['phone'] : $customer_phone;
                }

                $notes = "ЗАЯВКА ОТ ИИ-БРОКЕРА\n";
                $notes .= "====================\n";
                $notes .= "Собранные параметры:\n";

                // Парсим ответ ИИ: извлекаем параметры, Имя и Телефон клиента из массива extracted_features
                if (!empty($ai_response['extracted_features']) && is_array($ai_response['extracted_features'])) {
                    foreach ($ai_response['extracted_features'] as $f) {
                        $f_name_lower = mb_strtolower($f['name']);
                        
                        if (strpos($f_name_lower, 'имя') !== false) {
                            $customer_name = $f['value'];
                        } elseif (strpos($f_name_lower, 'телефон') !== false) {
                            $customer_phone = $f['value'];
                        } else {
                            $notes .= "— " . $f['name'] . ": " . $f['value'] . "\n";
                        }
                    }
                }
                
                $notes .= "\n====================\n";
                $notes .= "СТЕНОГРАММА ДИАЛОГА:\n";
                foreach ($session_data['messages'] as $m) {
                    if (strpos($m['text'], 'Привет! Я хочу получить персональное предложение') !== false) continue;
                    $role = $m['role'] == 'user' ? 'Клиент' : 'ИИ-Брокер';
                    $notes .= "[$role]: " . $m['text'] . "\n\n";
                }

                $call_request_data = [
                    'name'       => $customer_name,
                    'phone'      => $customer_phone,
                    'product_id' => $product_id,
                    'notes'      => trim($notes),
                    'user_id'    => $auth['user_id'] ?? 0,
                    'status'     => 'P' // P - Pending (Ожидает)
                ];

                if (fn_allowed_for('MULTIVENDOR')) {
                    $call_request_data['company_id'] = db_get_field("SELECT company_id FROM ?:products WHERE product_id = ?i", $product_id);
                }

                // Интеграция с базовым модулем "Обратный звонок" (Call requests)
                if (function_exists('fn_update_call_request')) {
                    fn_update_call_request($call_request_data, 0);
                } else {
                    $call_request_data['timestamp'] = time();
                    db_query("INSERT INTO ?:call_requests ?e", $call_request_data);
                }

                fn_log_event('general', 'notice', [
                    'message' => "AI-Брокер: Создана заявка (Лид) на объект ID {$product_id}. Имя: {$customer_name}, Тел: {$customer_phone}."
                ]);

                // Очищаем сессию квиза после успешного создания заявки
                unset(Tygh::$app['session']['gemini_quiz'][$product_id]);
                Tygh::$app['ajax']->assign('request_created', true);
            }

            Tygh::$app['ajax']->assign('status', 'success');
            // Передаем весь распарсенный массив от ИИ (включая hints) во фронтенд
            Tygh::$app['ajax']->assign('chat_response', $ai_response);
        } else {
            Tygh::$app['ajax']->assign('status', 'error');
            Tygh::$app['ajax']->assign('error_text', 'Сбой при расшифровке ответа ИИ.');
        }
    } else {
        Tygh::$app['ajax']->assign('status', 'error');
        Tygh::$app['ajax']->assign('error_text', $result['error']);
    }
    exit;
}