-- Счета с подозрительно большим числом операций за короткий период


WITH operation_sequences AS (
    SELECT 
        a.account_id,
        a.account_number,
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        pt.product_name,
        o.operation_id,
        o.operation_date,
        o.amount,
        ot.operation_name,
        ot.is_income,
        -- Время предыдущей операции
        LAG(o.operation_date) OVER (PARTITION BY a.account_id ORDER BY o.operation_date) 
            as prev_operation_date,
        -- Интервал между операциями (в секундах)
        EXTRACT(EPOCH FROM (o.operation_date - LAG(o.operation_date) 
            OVER (PARTITION BY a.account_id ORDER BY o.operation_date))) 
            as seconds_since_prev,
        -- Номер операции в последовательности
        ROW_NUMBER() OVER (PARTITION BY a.account_id ORDER BY o.operation_date) 
            as operation_sequence
    FROM account a
    JOIN client c ON a.client_id = c.client_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    JOIN operation o ON a.account_id = o.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    WHERE a.closing_date IS NULL  -- Только активные счета
        -- Операции за последние 7 дней (можно изменить период)
        AND o.operation_date >= CURRENT_DATE - INTERVAL '7 days'
),
suspicious_windows AS (
    SELECT 
        account_id,
        account_number,
        client_id,
        client_name,
        product_name,
        -- Начало окна (первая операция в последовательности)
        MIN(operation_date) as window_start,
        -- Конец окна (последняя операция в последовательности)
        MAX(operation_date) as window_end,
        -- Количество операций в окне
        COUNT(*) as operations_count,
        -- Общая сумма операций в окне
        SUM(ABS(amount)) as total_turnover,
        -- Чистый поток средств
        SUM(CASE WHEN is_income THEN amount ELSE -amount END) as net_flow,
        -- Количество доходных операций
        COUNT(CASE WHEN is_income THEN 1 END) as income_count,
        -- Количество расходных операций
        COUNT(CASE WHEN NOT is_income THEN 1 END) as outcome_count,
        -- Минимальный интервал между операциями (в минутах)
        ROUND(MIN(seconds_since_prev) / 60.0, 1) as min_interval_minutes,
        -- Средний интервал между операциями (в минутах)
        ROUND(AVG(seconds_since_prev) / 60.0, 1) as avg_interval_minutes,
        -- Максимальная сумма операции
        MAX(ABS(amount)) as max_operation_amount,
        -- Средняя сумма операции
        ROUND(AVG(ABS(amount)), 2) as avg_operation_amount,
        -- Общее время окна (в минутах)
        EXTRACT(EPOCH FROM (MAX(operation_date) - MIN(operation_date))) / 60.0 
            as window_duration_minutes
    FROM operation_sequences
    -- Группируем операции, которые идут последовательно с малыми интервалами
    WHERE seconds_since_prev IS NULL  -- Первая операция
        OR seconds_since_prev <= 300  -- Интервал <= 5 минут (можно изменить)
    GROUP BY account_id, account_number, client_id, client_name, product_name
    HAVING COUNT(*) >= 5  -- Параметр: минимальное количество операций для подозрения
),
suspicious_metrics AS (
    SELECT 
        *,
        -- Интенсивность операций (операций в минуту)
        operations_count / NULLIF(window_duration_minutes, 0) as operations_per_minute,
        -- Средняя сумма операции в минуту
        total_turnover / NULLIF(window_duration_minutes, 0) as turnover_per_minute,
        -- Категория подозрительности
        CASE 
            WHEN operations_per_minute > 1.0 THEN 'Очень подозрительно (>1 оп/мин)'
            WHEN operations_per_minute > 0.5 THEN 'Подозрительно (0.5-1 оп/мин)'
            WHEN operations_per_minute > 0.2 THEN 'Необычно активно (0.2-0.5 оп/мин)'
            ELSE 'Активно'
        END as suspicion_level
    FROM suspicious_windows
)
SELECT 
    account_id,
    account_number,
    client_name,
    product_name,
    window_start,
    window_end,
    operations_count,
    total_turnover,
    net_flow,
    income_count,
    outcome_count,
    min_interval_minutes,
    avg_interval_minutes,
    max_operation_amount,
    avg_operation_amount,
    window_duration_minutes,
    ROUND(operations_per_minute, 2) as operations_per_minute,
    ROUND(turnover_per_minute, 2) as turnover_per_minute,
    suspicion_level,
    -- Рекомендуемое действие
    CASE 
        WHEN suspicion_level = 'Очень подозрительно (>1 оп/мин)' THEN 'Блокировать, проверить'
        WHEN suspicion_level = 'Подозрительно (0.5-1 оп/мин)' THEN 'Требует внимания'
        ELSE 'Мониторить'
    END as recommended_action
FROM suspicious_metrics
ORDER BY operations_per_minute DESC, window_duration_minutes ASC;

-- Пояснение:
-- 1. Первый CTE анализирует последовательности операций с временными интервалами
-- 2. LAG() находит время предыдущей операции для расчета интервалов
-- 3. Второй CTE группирует операции, идущие с малыми интервалами (<= 5 минут)
-- 4. HAVING COUNT(*) >= X фильтрует последовательности с множеством операций
-- 5. Третий CTE вычисляет метрики интенсивности и уровень подозрительности
-- 6. WHERE seconds_since_prev <= 300 определяет "малый интервал" (5 минут)
-- 7. operations_per_minute показывает интенсивность активности
-- 8. CASE categorizes activity by suspicion level
-- 9. CURRENT_DATE - INTERVAL '7 days' анализирует последнюю неделю
-- Ваш SQL код здесь
