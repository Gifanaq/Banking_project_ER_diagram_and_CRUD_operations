-- Вывести все счета клиента, доступные для операций, с суммой операций за октябрь 2025
SELECT 
    a.account_id AS "ID счета",
    pt.product_name AS "Тип счета",
    a.account_status AS "Текущее состояние",
    COALESCE(SUM(ABS(o.amount)), 0) AS "Сумма операций за месяц"
FROM account a
JOIN product_type pt ON a.product_type_id = pt.product_type_id
LEFT JOIN operation o ON a.account_id = o.account_id
    AND o.operation_date >= '2025-10-01' 
    AND o.operation_date < '2025-11-01'
WHERE a.account_status IN ('ACTIVE', 'OPENED')  -- Доступные для операций
    AND a.closing_date IS NULL  -- Счет не закрыт
GROUP BY a.account_id, pt.product_name, a.account_status
ORDER BY a.account_id;
-- Ваш SQL код здесь
