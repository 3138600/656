<?php
if (!defined('BOOTSTRAP')) { die('Access denied'); }

/**
 * Выполняется при установке модуля: создает таблицу связей
 */
function fn_ms_gemini_quiz_install() {
    db_query("CREATE TABLE IF NOT EXISTS `?:gemini_quiz_products` (
        `product_id` int(11) unsigned NOT NULL,
        `user_id` int(11) unsigned NOT NULL,
        `original_product_id` int(11) unsigned NOT NULL,
        `timestamp` int(11) unsigned NOT NULL,
        PRIMARY KEY (`product_id`),
        KEY `user_id` (`user_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8;");
}

/**
 * Выполняется при удалении модуля: очищает БД
 */
function fn_ms_gemini_quiz_uninstall() {
    db_query("DROP TABLE IF EXISTS `?:gemini_quiz_products`;");
}

// Старые функции клонирования и сохранения характеристик удалены за ненадобностью, 
// так как теперь мы отправляем данные напрямую в модуль "Обратный звонок".