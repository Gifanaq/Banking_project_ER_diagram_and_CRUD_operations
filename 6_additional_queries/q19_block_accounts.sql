-- Заблокировать счета с суммой операций за октябрь 2025 > 1_000_000 и вывести их

WITH accounts_to_block AS (
    SELECT 
        a.account_id,
        SUM(ABS(o.amount)) as total_amount
    FROM account a
    JOIN operation o ON a.account_id = o.account_id
    WHERE o.operation_date >= '2025-10-01' 
        AND o.operation_date < '2025-11-01'
        AND a.account_status IN ('ACTIVE', 'OPENED')
        AND a.closing_date IS NULL
    GROUP BY a.account_id
    HAVING SUM(ABS(o.amount)) > 1000000
)
UPDATE account a
SET account_status = 'BLOCKED'
FROM accounts_to_block atb
WHERE a.account_id = atb.account_id
-- Записываем в историю
RETURNING 
    a.account_id AS "ID счета",
    (SELECT product_name FROM product_type WHERE product_type_id = a.product_type_id) AS "Тип счета",
    a.account_status AS "Новое состояние";
-- Ваш SQL код здесь
