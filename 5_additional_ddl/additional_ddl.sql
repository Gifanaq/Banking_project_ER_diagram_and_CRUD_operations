-- 1. Добавляем поле статуса в account (СОГЛАСОВАННОЕ с account_status_history)
ALTER TABLE account 
ADD COLUMN account_status VARCHAR(20) DEFAULT 'ACTIVE';


ALTER TABLE account 
ADD CONSTRAINT chk_account_status 
CHECK (account_status IN ('OPENED', 'ACTIVE', 'BLOCKED', 'CLOSED', 'FROZEN'));

-- 3. Обновляем существующие записи
UPDATE account SET account_status = 
    CASE 
        WHEN closing_date IS NOT NULL THEN 'CLOSED'
        ELSE 'ACTIVE' 
    END;

-- 4. Индекс (
CREATE INDEX idx_account_status_active ON account(account_status) 
WHERE account_status IN ('OPENED', 'ACTIVE');