-- Рейтинг продуктов по приросту активов за 90 дней


WITH period_boundaries AS (
    -- Определяем границы анализируемого периода
    SELECT 
        CURRENT_DATE - INTERVAL '90 days' as period_start,
        CURRENT_DATE as period_end
),
account_balances_at_start AS (
    -- Балансы счетов на начало периода
    SELECT 
        a.account_id,
        a.product_type_id,
        -- Баланс на начало периода (последняя операция до начала периода)
        COALESCE(
            LAST_VALUE(o.balance_after) OVER (
                PARTITION BY a.account_id 
                ORDER BY o.operation_date 
                RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ),
            0
        ) as balance_at_start
    FROM account a
    LEFT JOIN operation o ON a.account_id = o.account_id
        AND o.operation_date < (SELECT period_start FROM period_boundaries)
    WHERE a.closing_date IS NULL  -- Только активные счета
),
account_balances_at_end AS (
    -- Балансы счетов на конец периода
    SELECT 
        a.account_id,
        a.product_type_id,
        -- Баланс на конец периода (последняя операция в периоде)
        COALESCE(
            LAST_VALUE(o.balance_after) OVER (
                PARTITION BY a.account_id 
                ORDER BY o.operation_date 
                RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ),
            a.current_balance
        ) as balance_at_end
    FROM account a
    LEFT JOIN operation o ON a.account_id = o.account_id
        AND o.operation_date <= (SELECT period_end FROM period_boundaries)
    WHERE a.closing_date IS NULL
),
account_growth AS (
    -- Вычисляем прирост по каждому счету
    SELECT 
        a.account_id,
        a.product_type_id,
        COALESCE(abs.balance_at_start, 0) as start_balance,
        COALESCE(abe.balance_at_end, a.current_balance) as end_balance,
        -- Абсолютный прирост
        COALESCE(abe.balance_at_end, a.current_balance) - COALESCE(abs.balance_at_start, 0) 
            as absolute_growth,
        -- Относительный прирост (%)
        CASE 
            WHEN COALESCE(abs.balance_at_start, 0) > 0 
            THEN ROUND(((COALESCE(abe.balance_at_end, a.current_balance) - COALESCE(abs.balance_at_start, 0)) 
                   / COALESCE(abs.balance_at_start, 0)) * 100, 2)
            ELSE NULL
        END as growth_percentage
    FROM account a
    LEFT JOIN account_balances_at_start abs ON a.account_id = abs.account_id
    LEFT JOIN account_balances_at_end abe ON a.account_id = abe.account_id
    WHERE a.closing_date IS NULL
),
product_growth_summary AS (
    -- Агрегируем прирост по продуктам
    SELECT 
        pt.product_type_id,
        pt.product_name,
        pt.product_code,
        pt.is_term_deposit,
        -- Количество счетов продукта
        COUNT(ag.account_id) as accounts_count,
        -- Общий баланс на начало периода
        SUM(ag.start_balance) as total_start_balance,
        -- Общий баланс на конец периода
        SUM(ag.end_balance) as total_end_balance,
        -- Общий абсолютный прирост
        SUM(ag.absolute_growth) as total_absolute_growth,
        -- Средний относительный прирост (взвешенный)
        ROUND(
            SUM(ag.absolute_growth) * 100.0 / NULLIF(SUM(ag.start_balance), 0), 
            2
        ) as weighted_growth_percentage,
        -- Количество счетов с положительным приростом
        COUNT(CASE WHEN ag.absolute_growth > 0 THEN 1 END) as growing_accounts,
        -- Количество счетов с отрицательным приростом
        COUNT(CASE WHEN ag.absolute_growth < 0 THEN 1 END) as declining_accounts,
        -- Максимальный прирост на счету
        MAX(ag.absolute_growth) as max_account_growth,
        -- Минимальный прирост на счету
        MIN(ag.absolute_growth) as min_account_growth,
        -- Средний прирост на счету
        ROUND(AVG(ag.absolute_growth), 2) as avg_account_growth
    FROM product_growth_summary ag
    JOIN product_type pt ON ag.product_type_id = pt.product_type_id
    GROUP BY pt.product_type_id, pt.product_name, pt.product_code, pt.is_term_deposit
),
ranked_products AS (
    SELECT 
        *,
        -- Рейтинг по абсолютному приросту
        ROW_NUMBER() OVER (ORDER BY total_absolute_growth DESC) as rank_absolute_growth,
        -- Рейтинг по относительному приросту
        ROW_NUMBER() OVER (ORDER BY weighted_growth_percentage DESC NULLS LAST) as rank_relative_growth,
        -- Доля продукта в общем приросте
        ROUND((total_absolute_growth * 100.0 / NULLIF(SUM(total_absolute_growth) OVER(), 0)), 2) 
            as market_share_growth
    FROM product_growth_summary
    WHERE accounts_count > 0  -- Продукты со счетами
)
SELECT 
    rank_absolute_growth as overall_rank,
    product_name,
    product_code,
    CASE 
        WHEN is_term_deposit THEN 'Вклад'
        ELSE 'Накопительный счет'
    END as product_type,
    accounts_count,
    total_start_balance,
    total_end_balance,
    total_absolute_growth,
    weighted_growth_percentage,
    growing_accounts,
    declining_accounts,
    market_share_growth,
    max_account_growth,
    min_account_growth,
    avg_account_growth,
    -- Тренд продукта
    CASE 
        WHEN weighted_growth_percentage > 5 THEN 'Сильный рост'
        WHEN weighted_growth_percentage > 2 THEN 'Умеренный рост'
        WHEN weighted_growth_percentage > 0 THEN 'Стабильный'
        WHEN weighted_growth_percentage < 0 THEN 'Снижение'
        ELSE 'Нет данных'
    END as growth_trend
FROM ranked_products
ORDER BY rank_absolute_growth;

-- Пояснение:
-- 1. Первый CTE определяет границы периода (последние 90 дней)
-- 2. Второй и третий CTE вычисляют балансы на начало и конец периода
-- 3. LAST_VALUE с оконной функцией находит последний баланс в периоде
-- 4. Четвертый CTE вычисляет прирост по каждому счету
-- 5. Пятый CTE агрегирует данные по продуктам
-- 6. Шестой CTE ранжирует продукты по разным метрикам
-- 7. weighted_growth_percentage - взвешенный средний прирост
-- 8. market_share_growth показывает долю продукта в общем приросте
-- 9. CASE определяет тренд роста продукта
-- Ваш SQL код здесь
