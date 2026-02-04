-- Сумма начисленных процентов на конкретный счёт за период


SELECT 
    a.account_id,
    a.account_number,
    pt.product_name,
    -- Общая сумма начисленных процентов
    SUM(o.amount) as total_interest_accrued,
    -- Количество начислений
    COUNT(o.operation_id) as interest_payments_count,
    -- Средняя сумма начисления
    ROUND(AVG(o.amount), 2) as average_interest_payment,
    -- Первое начисление в периоде
    MIN(o.operation_date) as first_interest_date,
    -- Последнее начисление в периоде
    MAX(o.operation_date) as last_interest_date
FROM account a
JOIN operation o ON a.account_id = o.account_id
JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
JOIN product_type pt ON a.product_type_id = pt.product_type_id
WHERE a.account_id = 1  -- Параметр: ID счета
    AND ot.operation_code = 'INTEREST'  -- Только операции начисления процентов
    -- Параметр: период времени
    AND o.operation_date BETWEEN '2023-01-01' AND '2023-12-31'
GROUP BY a.account_id, a.account_number, pt.product_name;

-- Пояснение:
-- 1. WHERE фильтрует по конкретному счету и типу операции 'INTEREST'
-- 2. operation_code = 'INTERENT' гарантирует, что считаются только начисления процентов
-- 3. SUM суммирует все начисления за период
-- 4. COUNT считает количество начислений
-- 5. AVG вычисляет среднюю сумму начисления
-- 6. MIN и MAX находят диапазон дат начислений
-- 7. Можно изменить account_id и даты для анализа разных периодов
-- Ваш SQL код здесь
