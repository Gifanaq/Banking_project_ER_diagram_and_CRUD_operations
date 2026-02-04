-- Количество операций за последний месяц по каждому клиенту

WITH last_month_operations AS (
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        -- Все операции клиента за последний месяц
        o.operation_id,
        o.operation_date,
        o.amount,
        ot.operation_name,
        ot.is_income,
        a.account_number,
        pt.product_name
    FROM client c
    JOIN account a ON c.client_id = a.client_id
    JOIN operation o ON a.account_id = o.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    WHERE o.operation_date >= CURRENT_DATE - INTERVAL '1 month'
        AND a.closing_date IS NULL  -- Только активные счета
),
client_operations_summary AS (
    SELECT 
        client_id,
        client_name,
        -- Общее количество операций
        COUNT(operation_id) as total_operations,
        -- Количество доходных операций
        COUNT(CASE WHEN is_income THEN operation_id END) as income_operations,
        -- Количество расходных операций
        COUNT(CASE WHEN NOT is_income THEN operation_id END) as outcome_operations,
        -- Общая сумма доходов
        SUM(CASE WHEN is_income THEN amount ELSE 0 END) as total_income,
        -- Общая сумма расходов
        SUM(CASE WHEN NOT is_income THEN ABS(amount) ELSE 0 END) as total_outcome,
        -- Чистый поток средств
        SUM(CASE WHEN is_income THEN amount ELSE -amount END) as net_flow,
        -- Количество уникальных счетов с операциями
        COUNT(DISTINCT account_number) as active_accounts_count,
        -- Список продуктов с операциями
        STRING_AGG(DISTINCT product_name, ', ') as active_products
    FROM last_month_operations
    GROUP BY client_id, client_name
)
SELECT 
    client_id,
    client_name,
    total_operations,
    income_operations,
    outcome_operations,
    total_income,
    total_outcome,
    net_flow,
    active_accounts_count,
    active_products,
    -- Средняя сумма операции
    ROUND((total_income + total_outcome) / NULLIF(total_operations, 0), 2) as avg_operation_amount,
    -- Интенсивность операций (операций в день)
    ROUND(total_operations / 30.0, 2) as operations_per_day,
    -- Категория активности
    CASE 
        WHEN total_operations >= 20 THEN 'Очень активный'
        WHEN total_operations >= 10 THEN 'Активный'
        WHEN total_operations >= 5 THEN 'Умеренный'
        WHEN total_operations >= 1 THEN 'Малоактивный'
        ELSE 'Неактивный'
    END as activity_level
FROM client_operations_summary
ORDER BY total_operations DESC, net_flow DESC;

-- Пояснение:
-- 1. Первый CTE выбирает все операции за последний месяц с деталями
-- 2. Второй CTE агрегирует операции по клиентам
-- 3. CURRENT_DATE - INTERVAL '1 month' динамически вычисляет период
-- 4. CASE подсчитывает доходные и расходные операции отдельно
-- 5. STRING_AGG показывает, на каких продуктах были операции
-- 6. CASE categorizes clients by activity level
-- 7. NULLIF защищает от деления на ноль при расчете средней суммы
-- 8. Показывает самых активных клиентов вверху
-- Ваш SQL код здесь
