-- Для каждого клиента определить наиболее прибыльный продукт


WITH client_product_interest AS (
    -- Все начисления процентов по продуктам клиентов
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        a.account_id,
        a.account_number,
        pt.product_name,
        pt.product_code,
        pt.is_term_deposit,
        o.operation_date,
        o.amount as interest_amount,
        o.balance_after,
        -- Год и месяц начисления для анализа
        EXTRACT(YEAR FROM o.operation_date) as interest_year,
        EXTRACT(MONTH FROM o.operation_date) as interest_month
    FROM client c
    JOIN account a ON c.client_id = a.client_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    JOIN operation o ON a.account_id = o.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    WHERE ot.operation_code = 'INTEREST'
        AND a.closing_date IS NULL  -- Только активные счета
),
product_profit_summary AS (
    -- Суммируем прибыль по продуктам для каждого клиента
    SELECT 
        client_id,
        client_name,
        product_name,
        product_code,
        is_term_deposit,
        -- Общая прибыль по продукту
        SUM(interest_amount) as total_profit,
        -- Количество начислений
        COUNT(*) as interest_payments_count,
        -- Среднее начисление
        ROUND(AVG(interest_amount), 2) as avg_interest_payment,
        -- Минимальное начисление
        MIN(interest_amount) as min_interest_payment,
        -- Максимальное начисление
        MAX(interest_amount) as max_interest_payment,
        -- Первое начисление
        MIN(operation_date) as first_interest_date,
        -- Последнее начисление
        MAX(operation_date) as last_interest_date,
        -- Текущий баланс (последний)
        MAX(balance_after) as current_balance,
        -- Количество месяцев с начислениями
        COUNT(DISTINCT (interest_year * 100 + interest_month)) as months_with_interest
    FROM client_product_interest
    GROUP BY client_id, client_name, product_name, product_code, is_term_deposit
),
ranked_products AS (
    SELECT 
        *,
        -- Ранжируем продукты по прибыли для каждого клиента
        ROW_NUMBER() OVER (PARTITION BY client_id ORDER BY total_profit DESC) as profit_rank,
        -- Также ранжируем по текущему балансу
        ROW_NUMBER() OVER (PARTITION BY client_id ORDER BY current_balance DESC) as balance_rank,
        -- Доля продукта в общей прибыли клиента
        ROUND((total_profit * 100.0 / NULLIF(SUM(total_profit) OVER (PARTITION BY client_id), 0)), 2) 
            as profit_percentage,
        -- Эффективность (прибыль на рубль баланса)
        ROUND((total_profit / NULLIF(current_balance, 0) * 100), 3) as profit_efficiency_percent
    FROM product_profit_summary
    WHERE total_profit > 0  -- Исключаем продукты без начислений
)
SELECT 
    client_id,
    client_name,
    product_name,
    CASE 
        WHEN is_term_deposit THEN 'Вклад'
        ELSE 'Накопительный счет'
    END as product_type,
    total_profit,
    current_balance,
    interest_payments_count,
    avg_interest_payment,
    profit_percentage,
    profit_efficiency_percent,
    months_with_interest,
    first_interest_date,
    last_interest_date,
    -- Разница между максимальным и минимальным начислением
    max_interest_payment - min_interest_payment as interest_variation,
    -- Дней между первым и последним начислением
    EXTRACT(DAY FROM (last_interest_date - first_interest_date)) as interest_period_days,
    -- Прибыль в день
    ROUND(total_profit / NULLIF(EXTRACT(DAY FROM (last_interest_date - first_interest_date)), 0), 2) 
        as profit_per_day
FROM ranked_products
WHERE profit_rank = 1  -- Самый прибыльный продукт для каждого клиента
ORDER BY total_profit DESC, profit_efficiency_percent DESC;

-- Пояснение:
-- 1. Первый CTE собирает все начисления процентов с деталями
-- 2. Второй CTE агрегирует данные по продуктам для каждого клиента
-- 3. Третий CTE ранжирует продукты и вычисляет дополнительные метрики
-- 4. ROW_NUMBER с PARTITION BY client_id находит самый прибыльный продукт
-- 5. profit_efficiency_percent показывает доходность (прибыль/баланс)
-- 6. WHERE profit_rank = 1 выбирает только самый прибыльный продукт
-- 7. NULLIF защищает от деления на ноль
-- Ваш SQL код здесь
