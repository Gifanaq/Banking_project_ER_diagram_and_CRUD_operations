-- Аналитика по каждому клиенту: суммы и количество операций для открытых и заблокированных счетов за октябрь 2025
SELECT 
    c.client_id AS "ID клиента",
    c.first_name || ' ' || c.last_name AS "Имя клиента",
    -- Суммы по активным счетам
    COALESCE(SUM(CASE 
        WHEN a.account_status IN ('ACTIVE', 'OPENED') 
        THEN a.current_balance 
        ELSE 0 
    END), 0) AS "Сумма активных счетов",
    
    -- Суммы по заблокированным счетам
    COALESCE(SUM(CASE 
        WHEN a.account_status = 'BLOCKED' 
        THEN a.current_balance 
        ELSE 0 
    END), 0) AS "Сумма заблокированных счетов",
    
    -- Операции по активным счетам
    COUNT(DISTINCT CASE 
        WHEN a.account_status IN ('ACTIVE', 'OPENED')
            AND o.operation_date >= '2025-10-01' 
            AND o.operation_date < '2025-11-01'
        THEN o.operation_id 
    END) AS "Операций по активным счетам",
    
    -- Операции по заблокированным счетам
    COUNT(DISTINCT CASE 
        WHEN a.account_status = 'BLOCKED'
            AND o.operation_date >= '2025-10-01' 
            AND o.operation_date < '2025-11-01'
        THEN o.operation_id 
    END) AS "Операций по заблокированным счетам"
FROM client c
LEFT JOIN account a ON c.client_id = a.client_id
LEFT JOIN operation o ON a.account_id = o.account_id
    AND o.operation_date >= '2025-10-01' 
    AND o.operation_date < '2025-11-01'
GROUP BY c.client_id, c.first_name, c.last_name
ORDER BY c.client_id;
-- Ваш SQL код здесь
