-- Клиенты с прибылью выше 250000 руб. и сумма налога 13%

WITH client_profit_period AS (
    -- Прибыль клиентов за указанный период
    SELECT 
        c.client_id,
        c.first_name || ' ' || c.last_name as client_name,
        c.passport_series || ' ' || c.passport_number as passport_info,
        -- Сумма всех начисленных процентов (прибыль) за период
        SUM(CASE 
            WHEN ot.operation_code = 'INTEREST' 
                 AND o.operation_date BETWEEN '2023-01-01' AND '2023-12-31'
            THEN o.amount 
            ELSE 0 
        END) as total_profit_period,
        -- Общая прибыль за все время
        SUM(CASE WHEN ot.operation_code = 'INTEREST' THEN o.amount ELSE 0 END) as total_profit_all_time,
        -- Количество счетов с прибылью
        COUNT(DISTINCT a.account_id) as profitable_accounts_count,
        -- Максимальная прибыль по одному счету
        MAX(CASE WHEN ot.operation_code = 'INTEREST' THEN o.amount ELSE 0 END) as max_single_profit
    FROM client c
    JOIN account a ON c.client_id = a.client_id
    JOIN operation o ON a.account_id = o.account_id
    JOIN operation_type ot ON o.operation_type_id = ot.operation_type_id
    WHERE a.closing_date IS NULL  -- Только активные счета
    GROUP BY c.client_id, c.first_name, c.last_name, c.passport_series, c.passport_number
),
tax_calculation AS (
    SELECT 
        client_id,
        client_name,
        passport_info,
        total_profit_period,
        total_profit_all_time,
        profitable_accounts_count,
        max_single_profit,
        -- Налогооблагаемая база (прибыль свыше 250 000 руб)
        CASE 
            WHEN total_profit_period > 250000 THEN total_profit_period - 250000
            ELSE 0
        END as taxable_base,
        -- Сумма налога (13% от налогооблагаемой базы)
        CASE 
            WHEN total_profit_period > 250000 
            THEN ROUND((total_profit_period - 250000) * 0.13, 2)
            ELSE 0
        END as tax_amount,
        -- Эффективная налоговая ставка (%)
        CASE 
            WHEN total_profit_period > 0 
            THEN ROUND(
                (CASE WHEN total_profit_period > 250000 THEN (total_profit_period - 250000) * 0.13 ELSE 0 END)
                / total_profit_period * 100, 
                2
            )
            ELSE 0
        END as effective_tax_rate
    FROM client_profit_period
    WHERE total_profit_period > 250000  -- Только клиенты с прибылью выше порога
)
SELECT 
    client_id,
    client_name,
    passport_info,
    total_profit_period,
    taxable_base,
    tax_amount,
    effective_tax_rate,
    total_profit_all_time,
    profitable_accounts_count,
    max_single_profit,
    -- Категория по сумме налога
    CASE 
        WHEN tax_amount > 100000 THEN 'Крупный налогоплательщик (>100 тыс.)'
        WHEN tax_amount > 50000 THEN 'Значительный налог (>50 тыс.)'
        WHEN tax_amount > 10000 THEN 'Средний налог (10-50 тыс.)'
        ELSE 'Малый налог'
    END as tax_category,
    -- Рекомендация
    CASE 
        WHEN tax_amount > 100000 THEN 'Требуется личная консультация по налогам'
        WHEN tax_amount > 50000 THEN 'Рекомендовать налоговое планирование'
        ELSE 'Стандартное информирование'
    END as recommendation
FROM tax_calculation
ORDER BY tax_amount DESC, total_profit_period DESC;

-- Пояснение:
-- 1. Первый CTE вычисляет прибыль клиентов за указанный период
-- 2. WHERE total_profit_period > 250000 фильтрует клиентов с прибылью выше порога
-- 3. taxable_base = прибыль - 250 000 (необлагаемый минимум)
-- 4. tax_amount = taxable_base * 13% (ставка НДФЛ)
-- 5. effective_tax_rate показывает реальную налоговую нагрузку
-- 6. CASE categorizes clients by tax amount
-- 7. В рекомендациях предложены действия банка
-- 8. Порог 250 000 руб. соответствует российскому законодательству
-- Ваш SQL код здесь
