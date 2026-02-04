-- Клиенты с суммой снятий свыше 1000000 руб. за месяц


WITH last_month_withdrawals AS (
    -- Все снятия с накопительных счетов за последний месяц
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        c.passport_series || ' ' || c.passport_number as passport_info,
        a.account_id,
        a.account_number,
        pt.product_name,
        o.operation_id,
        o.operation_date,
        ABS(o.amount) as withdrawal_amount,  -- Сумма снятия (положительная)
        o.description,
        -- Категория операции по сумме
        CASE 
            WHEN ABS(o.amount) > 100000 THEN 'Крупная (>100 тыс.)'
            WHEN ABS(o.amount) > 50000 THEN 'Средняя (50-100 тыс.)'
            ELSE 'Малая'
        END as operation_category
    FROM client c
    JOIN account a ON c.client_id = a.client_id
    JOIN product_type pt ON a.product_type_id = pt.product_type_id
    JOIN operation o ON a.account_id = o.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    WHERE ot.operation_code = 'WITHDRAWAL'  -- Только операции снятия
        AND pt.is_term_deposit = false  -- Только накопительные счета
        AND o.operation_date >= CURRENT_DATE - INTERVAL '1 month'  -- Последний месяц
        AND a.closing_date IS NULL  -- Только активные счета
),
client_withdrawal_summary AS (
    -- Суммируем снятия по клиентам
    SELECT 
        client_id,
        client_name,
        passport_info,
        -- Общая сумма снятий
        SUM(withdrawal_amount) as total_withdrawals,
        -- Количество всех операций снятия
        COUNT(operation_id) as total_withdrawal_count,
        -- Количество крупных операций (>100 тыс.)
        COUNT(CASE WHEN operation_category = 'Крупная (>100 тыс.)' THEN 1 END) 
            as large_withdrawals_count,
        -- Сумма крупных операций
        SUM(CASE WHEN operation_category = 'Крупная (>100 тыс.)' THEN withdrawal_amount ELSE 0 END) 
            as large_withdrawals_amount,
        -- Средняя сумма снятия
        ROUND(AVG(withdrawal_amount), 2) as avg_withdrawal_amount,
        -- Максимальное снятие
        MAX(withdrawal_amount) as max_withdrawal_amount,
        -- Количество уникальных счетов
        COUNT(DISTINCT account_id) as accounts_with_withdrawals,
        -- Список счетов
        STRING_AGG(DISTINCT account_number, ', ') as account_numbers,
        -- Первая дата снятия в периоде
        MIN(operation_date) as first_withdrawal_date,
        -- Последняя дата снятия в периоде
        MAX(operation_date) as last_withdrawal_date
    FROM last_month_withdrawals
    GROUP BY client_id, client_name, passport_info
    HAVING SUM(withdrawal_amount) > 1000000  -- Превышение лимита 1 млн руб.
),
compliance_analysis AS (
    SELECT 
        *,
        -- Интенсивность снятий (в день)
        total_withdrawal_count / NULLIF(EXTRACT(DAY FROM (last_withdrawal_date - first_withdrawal_date)), 0) 
            as withdrawals_per_day,
        -- Доля крупных операций в общей сумме
        ROUND((large_withdrawals_amount * 100.0 / NULLIF(total_withdrawals, 0)), 2) 
            as large_withdrawals_percentage,
        -- Уровень риска по ФЗ-115
        CASE 
            WHEN total_withdrawals > 5000000 THEN 'Высокий риск (>5 млн)'
            WHEN total_withdrawals > 2000000 THEN 'Средний риск (2-5 млн)'
            WHEN total_withdrawals > 1000000 THEN 'Повышенное внимание (1-2 млн)'
            ELSE 'Низкий риск'
        END as compliance_risk_level,
        -- Рекомендуемые действия
        CASE 
            WHEN total_withdrawals > 5000000 OR large_withdrawals_count >= 10 
            THEN 'Требуется срочная проверка, возможна блокировка'
            WHEN total_withdrawals > 2000000 OR large_withdrawals_count >= 5
            THEN 'Запросить документы по ФЗ-115, усиленный мониторинг'
            WHEN total_withdrawals > 1000000
            THEN 'Включить в план проверок, стандартный мониторинг'
            ELSE 'Рутинный мониторинг'
        END as recommended_action
    FROM client_withdrawal_summary
)
SELECT 
    client_id,
    client_name,
    passport_info,
    total_withdrawals,
    total_withdrawal_count,
    large_withdrawals_count,
    large_withdrawals_amount,
    large_withdrawals_percentage,
    avg_withdrawal_amount,
    max_withdrawal_amount,
    accounts_with_withdrawals,
    account_numbers,
    first_withdrawal_date,
    last_withdrawal_date,
    ROUND(withdrawals_per_day, 2) as withdrawals_per_day,
    compliance_risk_level,
    recommended_action,
    -- Превышение лимита
    total_withdrawals - 1000000 as limit_exceed_amount,
    -- Процент превышения
    ROUND(((total_withdrawals - 1000000) * 100.0 / 1000000), 2) as limit_exceed_percentage
FROM compliance_analysis
ORDER BY 
    total_withdrawals DESC,
    large_withdrawals_count DESC,
    compliance_risk_level;

-- Пояснение:
-- 1. Первый CTE выбирает все снятия с накопительных счетов за последний месяц
-- 2. WHERE pt.is_term_deposit = false фильтрует только накопительные счета
-- 3. Второй CTE суммирует снятия по клиентам
-- 4. HAVING SUM(withdrawal_amount) > 1000000 фильтрует клиентов с превышением лимита
-- 5. Третий CTE анализирует риск и рекомендует действия
-- 6. CASE определяет уровень риска по ФЗ-115 РФ
-- 7. withdrawals_per_day показывает интенсивность операций
-- 8. large_withdrawals_percentage показывает долю крупных операций
-- 9. limit_exceed_amount показывает насколько превышен лимит
-- 10. Рекомендации соответствуют требованиям комплаенса
-- Ваш SQL код здесь
