-- Счета без операций дольше указанного количества дней


WITH account_last_activity AS (
    SELECT 
        a.account_id,
        a.account_number,
        a.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        c.phone,
        pt.product_name,
        a.opening_date,
        a.current_balance,
        a.interest_rate,
        -- Дата последней операции по счету
        MAX(o.operation_date) as last_operation_date,
        -- Баланс на момент последней операции
        MAX(CASE WHEN o.operation_date = MAX(o.operation_date) OVER (PARTITION BY a.account_id) 
                THEN o.balance_after END) as last_operation_balance,
        -- Количество операций за все время
        COUNT(o.operation_id) as total_operations,
        -- Количество дней с открытия счета
        EXTRACT(DAY FROM (CURRENT_DATE - a.opening_date)) as days_since_opening,
        -- Количество дней с последней операции
        EXTRACT(DAY FROM (CURRENT_DATE - COALESCE(MAX(o.operation_date), a.opening_date))) as days_inactive
    FROM account a
    JOIN client c ON a.client_id = c.client_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    LEFT JOIN operation o ON a.account_id = o.account_id
    WHERE a.closing_date IS NULL  -- Только открытые счета
    GROUP BY a.account_id, a.account_number, a.client_id, c.first_name, 
             c.last_name, c.phone, pt.product_name, a.opening_date, 
             a.current_balance, a.interest_rate
),
inactive_accounts AS (
    SELECT 
        account_id,
        account_number,
        client_id,
        client_name,
        phone,
        product_name,
        opening_date,
        current_balance,
        interest_rate,
        last_operation_date,
        last_operation_balance,
        total_operations,
        days_since_opening,
        days_inactive,
        -- Проверяем баланс на момент последней операции
        CASE 
            WHEN last_operation_balance IS NOT NULL AND last_operation_balance != current_balance 
            THEN 'Баланс изменился'
            ELSE 'Баланс актуален'
        END as balance_status,
        -- Категория неактивности
        CASE 
            WHEN days_inactive > 180 THEN 'Критически неактивен (180+ дней)'
            WHEN days_inactive > 90 THEN 'Очень неактивен (90-180 дней)'
            WHEN days_inactive > 60 THEN 'Неактивен (60-90 дней)'
            WHEN days_inactive > 30 THEN 'Малоактивен (30-60 дней)'
            ELSE 'Активен'
        END as inactivity_level
    FROM account_last_activity
)
SELECT 
    account_id,
    account_number,
    client_name,
    phone,
    product_name,
    opening_date,
    current_balance,
    interest_rate,
    last_operation_date,
    total_operations,
    days_since_opening,
    days_inactive,
    balance_status,
    inactivity_level,
    -- Расчетный годовой доход (если не снимать)
    ROUND((current_balance * interest_rate / 100 / 365 * days_inactive), 2) 
        as lost_interest_during_inactivity
FROM inactive_accounts
WHERE days_inactive > 60  -- Параметр: количество дней без операций (можно изменить)
    OR last_operation_date IS NULL  -- Счета без операций вообще
ORDER BY 
    days_inactive DESC NULLS FIRST,  -- Сначала самые неактивные
    current_balance DESC;  -- Затем по убыванию баланса

-- Пояснение:
-- 1. Первый CTE находит последнюю активность по каждому счету
-- 2. LEFT JOIN гарантирует, что покажутся счета без операций
-- 3. EXTRACT(DAY FROM ...) вычисляет дни неактивности
-- 4. Второй CTE классифицирует счета по уровню неактивности
-- 5. WHERE days_inactive > X фильтрует счета по порогу неактивности
-- 6. lost_interest_during_inactivity оценивает упущенную прибыль
-- 7. ORDER BY показывает сначала самые проблемные счета
-- Ваш SQL код здесь
