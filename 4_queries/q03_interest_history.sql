-- Хронологическая история изменений процентной ставки для продуктов с активными счетами


WITH active_products AS (
    -- Находим продукты, которые есть хотя бы у одного активного счета
    SELECT DISTINCT a.product_type_id
    FROM account a
    WHERE a.closing_date IS NULL  -- Активные счета (не закрытые)
)
SELECT 
    pt.product_name,
    pt.product_code,
    irh.interest_rate,
    irh.effective_from as rate_start_date,
    irh.effective_to as rate_end_date,
    -- Вычисляем длительность действия ставки в днях
    CASE 
        WHEN irh.effective_to IS NOT NULL 
        THEN (irh.effective_to - irh.effective_from)::VARCHAR || ' дней'
        ELSE 'Действует'
    END as duration,
    -- Статус ставки
    CASE 
        WHEN irh.effective_to IS NULL THEN 'Текущая'
        WHEN irh.effective_to < CURRENT_DATE THEN 'Историческая'
        ELSE 'Будущая'
    END as rate_status
FROM interest_rate_history irh
JOIN product_type pt ON irh.product_type_id = pt.product_type_id
-- Фильтруем только продукты, используемые активными счетами
WHERE pt.product_type_id IN (SELECT product_type_id FROM active_products)
ORDER BY pt.product_name, irh.effective_from DESC;

-- Пояснение:
-- 1. CTE active_products находит ID продуктов, которые используются активными счетами
-- 2. Основной запрос выбирает историю ставок только для этих продуктов
-- 3. CASE вычисляет длительность действия ставки и ее статус
-- 4. ORDER BY сортирует сначала по названию продукта, затем по дате (сначала новые)
-- 5. Фильтр closing_date IS NULL гарантирует, что рассматриваются только активные счета
-- Ваш SQL код здесь
