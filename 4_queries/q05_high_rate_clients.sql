-- Клиенты с хотя бы одним продуктом со ставкой выше указанного значения


SELECT 
    c.client_id,
    c.first_name || ' ' || c.last_name as client_name,
    c.phone,
    c.email,
    a.account_number,
    pt.product_name,
    a.interest_rate,
    a.current_balance,
    a.opening_date,
    -- Вычисляем потенциальный годовой доход
    ROUND((a.current_balance * a.interest_rate / 100), 2) as estimated_annual_income
FROM client c
JOIN account a ON c.client_id = a.client_id
JOIN product_type pt ON a.product_type_id = pt.product_type_id
WHERE a.interest_rate > 7.0  -- Параметр: пороговая ставка (можно изменить)
    AND a.closing_date IS NULL  -- Только активные счета
    -- Опционально: только определенный тип продукта
    -- AND pt.is_term_deposit = true  -- Только вклады
ORDER BY 
    a.interest_rate DESC,  -- Сначала самые высокие ставки
    a.current_balance DESC;  -- Затем самые крупные балансы

-- Пояснение:
-- 1. WHERE interest_rate > X фильтрует счета с высокой ставкой
-- 2. closing_date IS NULL исключает закрытые счета
-- 3. ROUND((balance * rate / 100), 2) вычисляет примерный годовой доход
-- 4. ORDER BY показывает сначала самых "ценных" клиентов (высокая ставка + большой баланс)
-- 5. Можно добавить фильтр по типу продукта (вклады/накопительные) для более точного анализа
-- Ваш SQL код здесь
