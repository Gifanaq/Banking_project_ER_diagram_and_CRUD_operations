

-- Основной запрос
SELECT 
    a.account_id,
    a.account_number,
    pt.product_name,
    CASE 
        WHEN pt.is_term_deposit THEN 'Вклад'
        ELSE 'Накопительный счет'
    END as product_type,
    a.currency_code,
    a.interest_rate as current_rate,
    a.opening_date,
    a.current_balance
FROM account a
JOIN product_type pt ON a.product_type_id = pt.product_type_id
WHERE a.client_id = 1  -- Параметр: ID клиента
    AND a.closing_date IS NULL  -- Только активные счета
ORDER BY a.opening_date DESC;

-- Комментарии к запросу:
-- 1. JOIN связывает счета с типами продуктов для получения названий
-- 2. Фильтр closing_date IS NULL отбирает только открытые счета
-- 3. CASE определяет тип продукта на основе флага is_term_deposit
-- 4. Для использования с другим клиентом измените значение в WHERE a.client_id = X