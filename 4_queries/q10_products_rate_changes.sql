-- Продукты, по которым ставка изменялась хотя бы раз за последний год
-- 4_queries/q10_products_rate_changes.sql
-- Получить список финансовых продуктов, процентная ставка по которым 
-- хотя бы раз изменялась за последний год

WITH rate_changes_analysis AS (
    SELECT 
        pt.product_type_id,
        pt.product_name,
        pt.product_code,
        pt.is_term_deposit,
        -- Все изменения ставок за последний год
        irh.interest_rate,
        irh.effective_from,
        irh.effective_to,
        -- Определяем тип изменения
        LAG(irh.interest_rate) OVER (PARTITION BY pt.product_type_id ORDER BY irh.effective_from) 
            as previous_rate,
        -- Разница с предыдущей ставкой
        irh.interest_rate - LAG(irh.interest_rate) OVER (PARTITION BY pt.product_type_id ORDER BY irh.effective_from) 
            as rate_change,
        -- Направление изменения
        CASE 
            WHEN irh.interest_rate > LAG(irh.interest_rate) OVER (PARTITION BY pt.product_type_id ORDER BY irh.effective_from) 
                THEN 'Повышение'
            WHEN irh.interest_rate < LAG(irh.interest_rate) OVER (PARTITION BY pt.product_type_id ORDER BY irh.effective_from) 
                THEN 'Понижение'
            ELSE 'Первая ставка'
        END as change_direction
    FROM product_type pt
    JOIN interest_rate_history irh ON pt.product_type_id = irh.product_type_id
    WHERE irh.effective_from >= CURRENT_DATE - INTERVAL '1 year'  -- Последний год
),
product_changes_summary AS (
    SELECT 
        product_type_id,
        product_name,
        product_code,
        is_term_deposit,
        -- Количество изменений ставок
        COUNT(*) as total_rate_changes,
        -- Количество повышений
        COUNT(CASE WHEN change_direction = 'Повышение' THEN 1 END) as rate_increases,
        -- Количество понижений
        COUNT(CASE WHEN change_direction = 'Понижение' THEN 1 END) as rate_decreases,
        -- Максимальное изменение
        MAX(ABS(rate_change)) as max_change_amount,
        -- Среднее изменение
        ROUND(AVG(rate_change), 3) as avg_change_amount,
        -- Текущая ставка (последняя)
        FIRST_VALUE(interest_rate) OVER (PARTITION BY product_type_id ORDER BY effective_from DESC) 
            as current_rate,
        -- Предыдущая ставка
        FIRST_VALUE(previous_rate) OVER (PARTITION BY product_type_id ORDER BY effective_from DESC) 
            as previous_rate,
        -- Дата последнего изменения
        MAX(effective_from) as last_change_date,
        -- Первая ставка в периоде
        MIN(interest_rate) as min_rate_in_period,
        -- Последняя ставка в периоде
        MAX(interest_rate) as max_rate_in_period
    FROM rate_changes_analysis
    GROUP BY product_type_id, product_name, product_code, is_term_deposit, interest_rate, 
             effective_from, previous_rate, change_direction
)
SELECT DISTINCT
    product_name,
    product_code,
    CASE 
        WHEN is_term_deposit THEN 'Вклад'
        ELSE 'Накопительный счет'
    END as product_type,
    total_rate_changes,
    rate_increases,
    rate_decreases,
    max_change_amount,
    avg_change_amount,
    current_rate,
    previous_rate,
    last_change_date,
    min_rate_in_period,
    max_rate_in_period,
    -- Диапазон изменения ставок
    max_rate_in_period - min_rate_in_period as rate_range,
    -- Волатильность (частота изменений)
    CASE 
        WHEN total_rate_changes >= 4 THEN 'Высокая волатильность'
        WHEN total_rate_changes >= 2 THEN 'Средняя волатильность'
        ELSE 'Низкая волатильность'
    END as volatility_level
FROM product_changes_summary
WHERE total_rate_changes > 1  -- Продукты с хотя бы одним изменением
ORDER BY total_rate_changes DESC, last_change_date DESC;

-- Пояснение:
-- 1. Первый CTE анализирует каждое изменение ставки с помощью оконных функций
-- 2. LAG() сравнивает текущую ставку с предыдущей
-- 3. Второй CTE агрегирует изменения по продуктам
-- 4. WHERE total_rate_changes > 1 фильтрует продукты с изменениями
-- 5. FIRST_VALUE с ORDER BY DESC находит текущую ставку
-- 6. CASE categorizes volatility based on number of changes
-- 7. CURRENT_DATE - INTERVAL '1 year' динамически определяет период
-- Ваш SQL код здесь
