-- Клиенты с переводами, значительно превышающими средние значения по системе


WITH transaction_stats AS (
    -- Статистика по всем операциям в системе
    SELECT 
        ABS(o.amount) as transaction_amount,
        ot.operation_name,
        EXTRACT(MONTH FROM o.operation_date) as transaction_month,
        -- Средняя сумма операции по типу
        AVG(ABS(o.amount)) OVER (PARTITION BY ot.operation_type_id) as avg_amount_by_type,
        -- Стандартное отклонение по типу
        STDDEV(ABS(o.amount)) OVER (PARTITION BY ot.operation_type_id) as stddev_amount_by_type
    FROM operation o
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    WHERE o.operation_date >= CURRENT_DATE - INTERVAL '1 year'  -- Анализ за год
        AND ot.operation_code IN ('DEPOSIT', 'WITHDRAWAL')  -- Только переводы
),
system_thresholds AS (
    -- Определяем пороговые значения для аномалий
    SELECT 
        operation_name,
        AVG(avg_amount_by_type) as system_avg_amount,
        AVG(stddev_amount_by_type) as system_stddev,
        -- Верхняя граница нормальных значений (среднее + 2*сигма)
        AVG(avg_amount_by_type) + 2 * AVG(stddev_amount_by_type) as anomaly_threshold
    FROM transaction_stats
    GROUP BY operation_name
),
client_unusual_transactions AS (
    -- Находим аномальные операции клиентов
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        a.account_id,
        a.account_number,
        pt.product_name,
        o.operation_id,
        o.operation_date,
        ot.operation_name,
        ABS(o.amount) as transaction_amount,
        st.system_avg_amount,
        st.system_stddev,
        st.anomaly_threshold,
        -- Насколько превышает порог
        ABS(o.amount) - st.anomaly_threshold as exceed_amount,
        -- Во сколько раз превышает среднее
        ROUND(ABS(o.amount) / NULLIF(st.system_avg_amount, 0), 2) as times_above_avg,
        -- Z-скор (сколько сигм от среднего)
        ROUND((ABS(o.amount) - st.system_avg_amount) / NULLIF(st.system_stddev, 0), 2) as z_score
    FROM client c
    JOIN account a ON c.client_id = a.client_id
    JOIN operation o ON a.account_id = o.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    JOIN system_thresholds st ON ot.operation_name = st.operation_name
    WHERE o.operation_date >= CURRENT_DATE - INTERVAL '6 months'  -- Последние 6 месяцев
        AND ot.operation_code IN ('DEPOSIT', 'WITHDRAWAL')
        AND ABS(o.amount) > st.anomaly_threshold  -- Превышает порог аномалий
        AND a.closing_date IS NULL  -- Только активные счета
)
SELECT 
    client_id,
    client_name,
    account_number,
    product_name,
    operation_name,
    transaction_amount,
    system_avg_amount,
    anomaly_threshold,
    exceed_amount,
    times_above_avg,
    z_score,
    -- Уровень аномальности
    CASE 
        WHEN z_score > 3.0 THEN 'Критическая аномалия (>3σ)'
        WHEN z_score > 2.5 THEN 'Высокая аномалия (2.5-3σ)'
        WHEN z_score > 2.0 THEN 'Аномалия (2-2.5σ)'
        ELSE 'Пограничное значение'
    END as anomaly_level,
    -- Количество таких операций у клиента
    COUNT(*) OVER (PARTITION BY client_id, operation_name) as client_anomaly_count,
    -- Сумма всех аномальных операций клиента
    SUM(transaction_amount) OVER (PARTITION BY client_id, operation_name) as client_anomaly_total
FROM client_unusual_transactions
ORDER BY 
    z_score DESC,  -- Самые аномальные операции сначала
    transaction_amount DESC,
    client_name;

-- Пояснение:
-- 1. Первый CTE вычисляет статистику по всем операциям в системе
-- 2. Второй CTE определяет порог аномалий (среднее + 2 стандартных отклонения)
-- 3. Третий CTE находит операции, превышающие порог аномалий
-- 4. Z-скор показывает, насколько операция отклоняется от нормы
-- 5. WHERE ABS(o.amount) > st.anomaly_threshold фильтрует аномальные операции
-- 6. CASE categorizes anomalies by z-score
-- 7. Оконные функции показывают общую картину по клиенту
-- 8. Анализ основан на статистическом подходе (правило 2σ)
-- Ваш SQL код здесь
