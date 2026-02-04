-- Клиенты с более чем одним вкладом или счётом

WITH client_accounts AS (
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        c.phone,
        c.email,
        -- Количество всех счетов клиента
        COUNT(a.account_id) as total_accounts,
        -- Количество активных счетов
        COUNT(CASE WHEN a.closing_date IS NULL THEN a.account_id END) as active_accounts,
        -- Количество вкладов
        COUNT(CASE WHEN pt.is_term_deposit THEN a.account_id END) as deposit_count,
        -- Количество накопительных счетов
        COUNT(CASE WHEN NOT pt.is_term_deposit THEN a.account_id END) as saving_count,
        -- Общий баланс по всем счетам
        SUM(CASE WHEN a.closing_date IS NULL THEN a.current_balance ELSE 0 END) as total_balance,
        -- Список продуктов клиента
        STRING_AGG(DISTINCT pt.product_name, ', ' ORDER BY pt.product_name) as product_list,
        -- Список номеров счетов
        STRING_AGG(a.account_number, ', ' ORDER BY a.opening_date) as account_numbers
    FROM client c
    LEFT JOIN account a ON c.client_id = a.client_id
    LEFT JOIN product_type pt ON a.product_type_id = pt.product_type_id
    GROUP BY c.client_id, c.first_name, c.last_name, c.phone, c.email
)
SELECT 
    client_id,
    client_name,
    phone,
    email,
    total_accounts,
    active_accounts,
    deposit_count,
    saving_count,
    total_balance,
    product_list,
    account_numbers,
    -- Категоризация клиентов по количеству счетов
    CASE 
        WHEN total_accounts >= 5 THEN 'VIP (5+ счетов)'
        WHEN total_accounts >= 3 THEN 'Лояльный (3-4 счета)'
        WHEN total_accounts >= 2 THEN 'Активный (2 счета)'
        ELSE 'С одним счетом'
    END as client_category
FROM client_accounts
WHERE total_accounts > 1  -- Клиенты с более чем одним счетом
ORDER BY 
    total_accounts DESC,
    total_balance DESC,
    client_name;

-- Пояснение:
-- 1. CTE client_accounts агрегирует все данные по клиентам
-- 2. COUNT с CASE подсчитывает разные типы счетов отдельно
-- 3. STRING_AGG создает читаемые списки продуктов и номеров счетов
-- 4. WHERE total_accounts > 1 фильтрует клиентов с несколькими счетами
-- 5. CASE categorizes clients based on number of accounts
-- 6. Показывает самых ценных клиентов вверху (много счетов + большой баланс)
-- Ваш SQL код здесь
