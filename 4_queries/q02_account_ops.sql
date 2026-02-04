
-- Показать все операции по выбранному счёту за заданный период времени, 
-- включая название продукта, к которому относится счёт

SELECT 
    o.operation_id,
    o.operation_date,
    ot.operation_name,
    o.amount,
    -- Форматируем сумму
    CASE 
        WHEN ot.is_income THEN '+' || o.amount::VARCHAR
        ELSE '-' || ABS(o.amount)::VARCHAR
    END as formatted_amount,
    o.balance_after,
    o.description,
    pt.product_name,
    a.account_number,
    -- Добавляем информацию о клиенте для контекста
    c.first_name || ' ' || c.last_name as client_name
FROM operation o
JOIN account a ON o.account_id = a.account_id
JOIN client c ON a.client_id = c.client_id
JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
JOIN product_type pt ON a.product_type_id = pt.product_type_id
WHERE a.account_id = 1  -- Параметр: ID счета (можно изменить)
    -- Параметр: период времени (можно изменить)
    AND o.operation_date BETWEEN '2023-01-01' AND '2023-12-31'
ORDER BY o.operation_date DESC;  -- Сначала новые операции

-- Пояснение:
-- 1. JOIN связывает операцию со счетом, клиентом, типом операции и типом продукта
-- 2. WHERE фильтрует по конкретному счету и периоду времени
-- 3. CASE форматирует сумму для удобного чтения (доходы со знаком +, расходы со знаком -)
-- 4. ORDER BY DESC показывает сначала последние операции
-- 5. Можно легко изменить параметры account_id и даты для разных сценариев