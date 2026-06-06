<div class="premium-chat-modal-backdrop" id="gemini_quiz_chat_modal">
    <div class="premium-chat-overlay" id="gemini_quiz_chat_container">
        <button class="quiz-modal-close" onclick="closeGeminiQuizModal();">&times;</button>
        <div class="premium-chat-window">
            <div class="premium-chat-header">
                <div class="ai-avatar-glow" id="ai_status_indicator" style="box-shadow: none; background: #555;"></div>
                <div>
                    <h3>ИИ-Брокер | Commercial Real Estate</h3>
                    <span class="online-status" id="ai_status_text">Ожидание запуска...</span>
                </div>
            </div>
            
            <div class="premium-chat-messages" id="quiz_chat_history">
                <div id="quiz_start_zone" class="start-zone-container">
                    <div class="ai-welcome-icon">
                        <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="#dfba73" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z"></path><polyline points="3.27 6.96 12 12.01 20.73 6.96"></polyline><line x1="12" y1="22.08" x2="12" y2="12"></line></svg>
                    </div>
                    <h4 style="color:#fff; margin-bottom:10px; font-size:18px;">Интеллектуальный подбор</h4>
                    <p style="color:#aaa; font-size:14px; line-height:1.6; max-width:80%; margin:0 auto 25px auto;">
                        Ответьте на несколько уточняющих вопросов нашего ИИ-ассистента. Он проанализирует потребности и передаст информацию эксперту для подготовки предложения.
                    </p>
                    <button id="quiz_init_btn" class="send-gold-btn">Начать диалог</button>
                </div>
            </div>

            <div class="quiz-hints-zone" id="quiz_hints_container"></div>

            <div class="premium-chat-footer" id="quiz_input_zone" style="display:none;">
                <input type="text" id="quiz_user_text" placeholder="Введите ваш ответ или выберите вариант...">
                <button id="quiz_send_btn" class="send-gold-btn">Ответить</button>
            </div>
        </div>
    </div>
</div>

<script>
function openGeminiQuizModal() {
    Tygh.$('#gemini_quiz_chat_modal').fadeIn(300);
}
function closeGeminiQuizModal() {
    Tygh.$('#gemini_quiz_chat_modal').fadeOut(300);
}

(function(_, $) {
    let productId = '{$product.product_id|intval}';
    if (!productId || productId == '0') {
        productId = $('form[name^="product_form_"] input[name="product_id"]').first().val();
    }
    
    {literal}
    let isFeatureSaved = false;

    function scrollToBottom() {
        let history = $('#quiz_chat_history');
        history.animate({ scrollTop: history.prop("scrollHeight") }, 400);
    }

    function showTypingIndicator() {
        let indicator = `<div class="msg-row ai-row" id="typing_indicator">
            <div class="msg-bubble ai-bubble typing"><span class="dot"></span><span class="dot"></span><span class="dot"></span></div>
        </div>`;
        $('#quiz_chat_history').append(indicator);
        scrollToBottom();
    }

    function renderHints(hints) {
        let container = $('#quiz_hints_container');
        container.empty();
        if (hints && hints.length > 0) {
            hints.forEach(hint => {
                container.append(`<button class="hint-chip">${hint}</button>`);
            });
        }
    }

    function sendChatRequest(text, isInit = false) {
        if (!isInit) {
            $('#quiz_chat_history').append(`<div class="msg-row user-row animation-fade-up"><div class="msg-bubble user-bubble">${text}</div></div>`);
            $('#quiz_user_text').val('');
            $('#quiz_hints_container').empty(); // Очищаем подсказки после ответа
        }
        
        showTypingIndicator();
        $('#quiz_user_text').prop('disabled', true);
        $('#quiz_send_btn').prop('disabled', true);

        $.ceAjax('request', fn_url('gemini_quiz.process_chat'), {
            method: 'post',
            data: { product_id: productId, user_text: text, init: isInit ? 1 : 0 },
            callback: function(response) {
                $('#typing_indicator').remove();
                $('#quiz_user_text').prop('disabled', false).focus();
                $('#quiz_send_btn').prop('disabled', false);

                if (response.status === 'success') {
                    let aiMsg = response.chat_response.message;
                    $('#quiz_chat_history').append(`<div class="msg-row ai-row animation-fade-up"><div class="msg-bubble ai-bubble">${aiMsg}</div></div>`);
                    
                    // Выводим новые подсказки, если диалог не окончен
                    if (!response.request_created && response.chat_response.hints) {
                        renderHints(response.chat_response.hints);
                    }
                    
                    if (response.request_created && !isFeatureSaved) {
                        isFeatureSaved = true;
                        $('#quiz_input_zone').hide(); 
                        $('#quiz_hints_container').hide();
                        
                        let finalSuccessHtml = `
                        <div class="msg-row ai-row animation-fade-up">
                            <div class="msg-bubble ai-bubble final-gold-bubble">
                                <strong>✓ Заявка успешно передана</strong><br>
                                Контактные данные и спецификация получены. Я передал вашу анкету эксперту, ожидайте звонка.
                            </div>
                        </div>`;
                        $('#quiz_chat_history').append(finalSuccessHtml);
                        $('#ai_status_text').text('Диалог завершен. Ожидайте звонка.');
                        $('#ai_status_indicator').css('background', '#4CAF50').css('box-shadow', '0 0 12px #4CAF50');
                    }
                } else {
                    alert('Ошибка связи с ИИ: ' + (response.error_text || 'Неизвестная ошибка'));
                }
                scrollToBottom();
            }
        });
    }

    $(document).ready(function() {
        $('#quiz_init_btn').on('click', function() {
            $('#quiz_start_zone').fadeOut(300, function() {
                $('#ai_status_text').text('На связи. Анализирую параметры...');
                $('#ai_status_indicator').css('background', '#dfba73').css('box-shadow', '0 0 12px #dfba73');
                $('#quiz_input_zone').css('display', 'flex').hide().fadeIn(300);
                sendChatRequest('', true);
            });
        });

        $('#quiz_send_btn').on('click', function() {
            let text = $('#quiz_user_text').val().trim();
            if(text) sendChatRequest(text);
        });

        $('#quiz_user_text').on('keypress', function(e) {
            if(e.which === 13) $('#quiz_send_btn').click();
        });

        // Обработка клика по кнопкам-подсказкам
        $(document).on('click', '.hint-chip', function() {
            let text = $(this).text();
            sendChatRequest(text);
        });
    });
    {/literal}
})(Tygh, Tygh.$);
</script>

<style>
/* Стили бэкдропа для модального окна */
.premium-chat-modal-backdrop { display: none; position: fixed; top: 0; left: 0; width: 100%; height: 100%; background: rgba(0, 0, 0, 0.7); z-index: 10000; align-items: center; justify-content: center; backdrop-filter: blur(5px); }
.premium-chat-modal-backdrop[style*="display: block"] { display: flex !important; }
.quiz-modal-close { position: absolute; top: 15px; right: 20px; background: transparent; border: none; color: #888; font-size: 28px; cursor: pointer; transition: 0.3s; z-index: 10; }
.quiz-modal-close:hover { color: #dfba73; transform: scale(1.1); }

.premium-chat-overlay { background: #0b0b0b; border: 1px solid #2a2415; border-radius: 12px; overflow: hidden; width: 100%; max-width: 600px; position: relative; box-shadow: 0 15px 40px rgba(0,0,0,0.5); margin: 20px;}
.premium-chat-window { display: flex; flex-direction: column; height: 600px; max-height: 85vh; }
.premium-chat-header { padding: 20px; border-bottom: 1px solid #2a2415; display: flex; align-items: center; gap: 15px; }
.ai-avatar-glow { width: 12px; height: 12px; border-radius: 50%; transition: all 0.4s ease; }
.premium-chat-header h3 { margin: 0; color: #fff; font-size: 18px; font-weight: 500; }
.online-status { color: #888; font-size: 12px; }
.premium-chat-messages { flex: 1; padding: 25px; overflow-y: auto; display: flex; flex-direction: column; gap: 20px; position: relative; scroll-behavior: smooth;}
.start-zone-container { text-align: center; position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%); width: 100%; }
.ai-welcome-icon { margin-bottom: 15px; animation: float 3s ease-in-out infinite; }
@keyframes float { 0% { transform: translateY(0px); } 50% { transform: translateY(-10px); } 100% { transform: translateY(0px); } }

/* Стили для подсказок */
.quiz-hints-zone { padding: 0 20px 15px 20px; display: flex; flex-wrap: wrap; gap: 8px; justify-content: flex-end; }
.hint-chip { background: #1c1c1c; border: 1px solid #333; color: #dfba73; padding: 8px 16px; border-radius: 20px; font-size: 13px; cursor: pointer; transition: all 0.2s; animation: fadeUp 0.3s forwards; }
.hint-chip:hover { background: #2a2415; border-color: #dfba73; transform: translateY(-2px); }

.msg-row { display: flex; width: 100%; }
.ai-row { justify-content: flex-start; }
.user-row { justify-content: flex-end; }
.msg-bubble { padding: 15px 22px; border-radius: 18px; max-width: 70%; font-size: 15px; line-height: 1.6; }
.ai-bubble { background: #1c1c1c; color: #e0e0e0; border: 1px solid #2b2b2b; border-bottom-left-radius: 4px; }
.user-bubble { background: linear-gradient(135deg, #dfba73 0%, #b88e3c 100%); color: #000; font-weight: 500; border-bottom-right-radius: 4px; }
.final-gold-bubble { background: rgba(223, 186, 115, 0.05); border: 1px solid #dfba73; color: #dfba73; text-align: center; max-width: 100%; margin-top: 10px; }

.premium-chat-footer { padding: 15px; background: #111; border-top: 1px solid #2a2415; display: flex; gap: 10px; }
#quiz_user_text { flex: 1; background: #000; border: 1px solid #333; color: #fff; padding: 12px 15px; border-radius: 6px; font-size: 15px; }
#quiz_user_text:focus { border-color: #dfba73; outline: none; }
.send-gold-btn { background: #dfba73; color: #000; font-weight: 600; border: none; padding: 12px 25px; border-radius: 6px; cursor: pointer; text-transform: uppercase; font-size: 13px; transition: 0.3s; }
.send-gold-btn:hover { background: #eed093; }

.animation-fade-up { animation: fadeUp 0.4s forwards; }
@keyframes fadeUp { from { opacity: 0; transform: translateY(10px); } to { opacity: 1; transform: translateY(0); } }

.typing .dot { display: inline-block; width: 6px; height: 6px; background: #dfba73; border-radius: 50%; margin-right: 4px; animation: wave 1.3s infinite; }
.typing .dot:nth-child(2) { animation-delay: 0.15s; }
.typing .dot:nth-child(3) { animation-delay: 0.3s; }
@keyframes wave { 0%, 60%, 100% { transform: translateY(0); } 30% { transform: translateY(-6px); } }
</style>