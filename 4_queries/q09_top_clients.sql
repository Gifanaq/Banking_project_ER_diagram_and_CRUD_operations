-- Пять клиентов с наибольшим оборотом операций за период


WITH period_operations AS (
    -- Все операции за выбранный период
    SELECT 
        o.operation_id,
        o.operation_date,
        o.amount,
        ot.is_income,
        a.account_id,
        a.client_id,
        a.account_number,
        pt.product_name
    FROM operation o
    JOIN account a ON o.account_id = a.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    WHERE o.operation_date BETWEEN '2023-01-01' AND '2023-12-31'  -- Параметр: период
        AND a.closing_date IS NULL  -- Только активные счета
),
client_turnover_calc AS (
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        c.phone,
        -- Количество всех операций
        COUNT(DISTINCT po.operation_id) as total_operations,
        -- Оборот (сумма абсолютных значений операций)
        SUM(ABS(po.amount)) as total_turnover,
        -- Чистый приток/отток
        SUM(CASE WHEN po.is_income THEN po.amount ELSE -po.amount END) as net_flow,
        -- Количество уникальных счетов с операциями
        COUNT(DISTINCT po.account_id) as accounts_with_activity,
        -- Количество уникальных продуктов
        COUNT(DISTINCT po.product_name) as products_with_activity,
        -- Максимальная операция
        MAX(ABS(po.amount)) as max_operation_amount,
        -- Минимальная операция (больше 0)
        MIN(CASE WHEN ABS(po.amount) > 0 THEN ABS(po.amount) END) as min_operation_amount,
        -- Средняя операция
        ROUND(AVG(ABS(po.amount)), 2) as avg_operation_amount,
        -- Дата первой операции в периоде
        MIN(po.operation_date) as first_operation_date,
        -- Дата последней операции в периоде
        MAX(po.operation_date) as last_operation_date
    FROM client c
    JOIN period_operations po ON c.client_id = po.client_id
    GROUP BY c.client_id, c.first_name, c.last_name, c.phone
),
ranked_clients AS (
    SELECT 
        *,
        -- Ранжируем клиентов по обороту
        ROW_NUMBER() OVER (ORDER BY total_turnover DESC) as turnover_rank,
        -- Также ранжируем по количеству операций
        ROW_NUMBER() OVER (ORDER BY total_operations DESC) as operations_rank
    FROM client_turnover_calc
    WHERE total_operations > 0  -- Только клиенты с операциями в периоде
)
SELECT 
    turnover_rank as rank,
    client_id,
    client_name,
    phone,
    total_operations,
    total_turnover,
    net_flow,
    accounts_with_activity,
    products_with_activity,
    max_operation_amount,
    min_operation_amount,
    avg_operation_amount,
    first_operation_date,
    last_operation_date,
    -- Период между первой и последней операцией (в днях)
    EXTRACT(DAY FROM (last_operation_date - first_operation_date)) as activity_period_days,
    -- Интенсивность (операций в день)
    ROUND(total_operations / NULLIF(EXTRACT(DAY FROM (last_operation_date - first_operation_date)), 0), 2) 
        as operations_per_day
FROM ranked_clients
WHERE turnover_rank <= 5  -- Только топ-5 клиентов
ORDER BY turnover_rank;

-- Пояснение:
-- 1. Первый CTE выбирает все операции за указанный период
-- 2. Второй CTE вычисляет все метрики оборота по клиентам
-- 3. Третий CTE ранжирует клиентов по обороту и количеству операций
-- 4. ABS(amount) используется для расчета оборота (сумма всех движений)
-- 5. net_flow показывает чистый приток/отток средств
-- 6. WHERE turnover_rank <= 5 ограничивает вывод топ-5 клиентами
-- 7. NULLIF защищает от деления на ноль при расчете операций в день
-- Ваш SQL код здесь
