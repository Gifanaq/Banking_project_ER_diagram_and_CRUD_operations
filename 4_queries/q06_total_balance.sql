-- Общий объём средств на счетах определённого типа


WITH product_stats AS (
    SELECT 
        pt.product_type_id,
        pt.product_name,
        pt.product_code,
        pt.is_term_deposit,
        -- Классификация типа продукта
        CASE 
            WHEN pt.is_term_deposit THEN 'Вклад'
            ELSE 'Накопительный счет'
        END as product_category,
        -- Количество активных счетов
        COUNT(a.account_id) as active_accounts_count,
        -- Общий баланс
        SUM(a.current_balance) as total_balance,
        -- Средний баланс на счет
        ROUND(AVG(a.current_balance), 2) as avg_balance_per_account,
        -- Средняя ставка
        ROUND(AVG(a.interest_rate), 2) as avg_interest_rate,
        -- Минимальный баланс
        MIN(a.current_balance) as min_balance,
        -- Максимальный баланс
        MAX(a.current_balance) as max_balance,
        -- Сумма потенциального годового дохода
        ROUND(SUM(a.current_balance * a.interest_rate / 100), 2) as total_annual_income
    FROM product_type pt
    LEFT JOIN account a ON pt.product_type_id = a.product_type_id
        AND a.closing_date IS NULL  -- Только активные счета
    GROUP BY pt.product_type_id, pt.product_name, pt.product_code, pt.is_term_deposit
)
SELECT 
    product_name,
    product_code,
    product_category,
    active_accounts_count,
    total_balance,
    avg_balance_per_account,
    avg_interest_rate,
    min_balance,
    max_balance,
    total_annual_income,
    -- Доля от общей суммы всех активных счетов
    ROUND((total_balance * 100.0 / NULLIF(SUM(total_balance) OVER(), 0)), 2) as percentage_of_total
FROM product_stats
-- Фильтр по типу продукта (например, только накопительные счета)
WHERE product_code LIKE 'SAVING%'  -- Параметр: можно изменить на 'DEPOSIT%' для вкладов
    OR 1 = 1  -- Убрать для выбора всех продуктов
ORDER BY total_balance DESC;

-- Пояснение:
-- 1. CTE product_stats вычисляет все статистики по типам продуктов
-- 2. LEFT JOIN гарантирует, что показываются все типы продуктов, даже без активных счетов
-- 3. closing_date IS NULL фильтрует только активные счета
-- 4. Оконная функция SUM() OVER() вычисляет общую сумму для расчета процентов
-- 5. WHERE product_code LIKE 'SAVING%' фильтрует накопительные счета
-- 6. NULLIF защищает от деления на ноль
-- Ваш SQL код здесь