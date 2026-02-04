-- 
-- Создание структуры базы данных для системы учёта вкладов и накопительных счетов



-- ==================== СОЗДАНИЕ ТАБЛИЦ ====================

-- Таблица клиентов
CREATE TABLE client (
    client_id BIGSERIAL PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    birth_date DATE NOT NULL,
    passport_series VARCHAR(4) NOT NULL,
    passport_number VARCHAR(6) NOT NULL,
    passport_issued_by VARCHAR(500) NOT NULL,
    passport_issued_date DATE NOT NULL,
    phone VARCHAR(20) NOT NULL,
    email VARCHAR(100),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Проверочные ограничения
    CONSTRAINT chk_client_birth_date CHECK (birth_date <= CURRENT_DATE),
    CONSTRAINT chk_client_passport_date CHECK (passport_issued_date <= CURRENT_DATE),
    CONSTRAINT chk_client_passport_series CHECK (passport_series ~ '^[0-9]{4}$'),
    CONSTRAINT chk_client_passport_number CHECK (passport_number ~ '^[0-9]{6}$'),
    CONSTRAINT chk_client_email CHECK (email IS NULL OR email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

COMMENT ON TABLE client IS 'Клиенты банка - физические лица';
COMMENT ON COLUMN client.client_id IS 'Уникальный идентификатор клиента';
COMMENT ON COLUMN client.passport_series IS 'Серия паспорта (4 цифры)';
COMMENT ON COLUMN client.passport_number IS 'Номер паспорта (6 цифр)';
COMMENT ON COLUMN client.created_at IS 'Дата и время регистрации клиента в системе';

-- Таблица типов продуктов (справочник)
CREATE TABLE product_type (
    product_type_id SERIAL PRIMARY KEY,
    product_name VARCHAR(50) NOT NULL,
    product_code VARCHAR(20) NOT NULL UNIQUE,
    description TEXT,
    is_term_deposit BOOLEAN NOT NULL DEFAULT FALSE,
    can_withdraw BOOLEAN NOT NULL DEFAULT FALSE,
    can_deposit BOOLEAN NOT NULL DEFAULT FALSE
);

COMMENT ON TABLE product_type IS 'Справочник типов банковских продуктов';
COMMENT ON COLUMN product_type.product_code IS 'Внутренний код продукта (например, DEPOSIT_1Y, SAVING_ACC)';
COMMENT ON COLUMN product_type.is_term_deposit IS 'TRUE - срочный вклад, FALSE - накопительный счёт';
COMMENT ON COLUMN product_type.can_withdraw IS 'Разрешает ли продукт снятие средств';
COMMENT ON COLUMN product_type.can_deposit IS 'Разрешает ли продукт пополнение';

-- Таблица счетов
CREATE TABLE account (
    account_id BIGSERIAL PRIMARY KEY,
    account_number VARCHAR(20) NOT NULL UNIQUE,
    client_id BIGINT NOT NULL,
    product_type_id INTEGER NOT NULL,
    currency_code VARCHAR(3) NOT NULL DEFAULT 'RUB',
    interest_rate DECIMAL(5,2) NOT NULL,
    opening_date DATE NOT NULL DEFAULT CURRENT_DATE,
    closing_date DATE,
    current_balance DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    
    -- ВАЖНО: Внешние ключи с RESTRICT или NO ACTION запрещают удаление
    CONSTRAINT fk_account_client 
        FOREIGN KEY (client_id) 
        REFERENCES client(client_id)
        ON DELETE RESTRICT,  -- Запрещаем удаление клиента, у которого есть счета
    
    CONSTRAINT fk_account_product_type 
        FOREIGN KEY (product_type_id) 
        REFERENCES product_type(product_type_id)
        ON DELETE RESTRICT,  -- Запрещаем удаление типа продукта, который используется
    
    CONSTRAINT chk_account_dates CHECK (closing_date IS NULL OR closing_date > opening_date),
    CONSTRAINT chk_account_balance CHECK (current_balance >= 0),
    CONSTRAINT chk_account_interest_rate CHECK (interest_rate >= 0 AND interest_rate <= 100)
);

COMMENT ON TABLE account IS 'Банковские счета клиентов';
COMMENT ON COLUMN account.account_number IS 'Номер счета в банковской системе (20 символов)';
COMMENT ON COLUMN account.closing_date IS 'Дата закрытия счета. NULL если счет открыт';
COMMENT ON COLUMN account.current_balance IS 'Текущий баланс счета (вычисляемое поле для производительности)';

-- Таблица истории процентных ставок
CREATE TABLE interest_rate_history (
    rate_history_id BIGSERIAL PRIMARY KEY,
    product_type_id INTEGER NOT NULL,
    interest_rate DECIMAL(5,2) NOT NULL,
    effective_from DATE NOT NULL,
    effective_to DATE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- ВАЖНО: RESTRICT здесь тоже защищает исторические данные
    CONSTRAINT fk_rate_history_product_type 
        FOREIGN KEY (product_type_id) 
        REFERENCES product_type(product_type_id)
        ON DELETE RESTRICT,  -- Нельзя удалить тип продукта, пока есть его история ставок
    
    CONSTRAINT chk_rate_history_dates CHECK (effective_to IS NULL OR effective_to > effective_from),
    CONSTRAINT chk_rate_history_rate CHECK (interest_rate >= 0 AND interest_rate <= 100),
    CONSTRAINT uniq_rate_history_period 
        UNIQUE (product_type_id, effective_from)  -- Нельзя иметь две ставки на одну дату
);

COMMENT ON TABLE interest_rate_history IS 'История изменений процентных ставок по продуктам';
COMMENT ON COLUMN interest_rate_history.effective_from IS 'Дата начала действия ставки';
COMMENT ON COLUMN interest_rate_history.effective_to IS 'Дата окончания действия ставки. NULL если ставка действует';

-- Таблица типов операций (справочник)
CREATE TABLE operation_type (
    operation_type_id SERIAL PRIMARY KEY,
    operation_name VARCHAR(50) NOT NULL,
    operation_code VARCHAR(20) NOT NULL UNIQUE,
    is_income BOOLEAN NOT NULL
);

COMMENT ON TABLE operation_type IS 'Справочник типов операций по счетам';
COMMENT ON COLUMN operation_type.operation_code IS 'Код операции (DEPOSIT, WITHDRAWAL, INTEREST, FEE)';
COMMENT ON COLUMN operation_type.is_income IS 'TRUE - операция увеличивает баланс, FALSE - уменьшает';

-- Таблица операций - САМАЯ ВАЖНАЯ для защиты историчности!
CREATE TABLE operation (
    operation_id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL,
    operation_type_id INTEGER NOT NULL,
    operation_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    amount DECIMAL(15,2) NOT NULL,
    balance_after DECIMAL(15,2) NOT NULL,
    description VARCHAR(500),
    related_operation_id BIGINT,  -- Связь между операциями (например, отмена)
    
    -- КРИТИЧЕСКИ ВАЖНО: RESTRICT защищает финансовую историю
    CONSTRAINT fk_operation_account 
        FOREIGN KEY (account_id) 
        REFERENCES account(account_id)
        ON DELETE RESTRICT,  -- Запрещаем удаление счета, пока есть его операции
    
    CONSTRAINT fk_operation_type 
        FOREIGN KEY (operation_type_id) 
        REFERENCES operation_type(operation_type_id)
        ON DELETE RESTRICT,  -- Запрещаем удаление типа операции, который используется
    
    CONSTRAINT fk_operation_related 
        FOREIGN KEY (related_operation_id) 
        REFERENCES operation(operation_id)
        ON DELETE RESTRICT,  -- Запрещаем удаление связанной операции
    
    CONSTRAINT chk_operation_amount CHECK (amount != 0),
    CONSTRAINT chk_operation_date CHECK (operation_date <= CURRENT_TIMESTAMP)
);

COMMENT ON TABLE operation IS 'Операции по счетам (пополнения, снятия, начисления процентов)';
COMMENT ON COLUMN operation.amount IS 'Сумма операции. Положительная для доходов, отрицательная для расходов';
COMMENT ON COLUMN operation.balance_after IS 'Баланс счета после выполнения операции';
COMMENT ON COLUMN operation.related_operation_id IS 'Ссылка на связанную операцию (например, отмена или исправление)';

-- Таблица истории статусов счетов (аудит)
CREATE TABLE account_status_history (
    status_history_id BIGSERIAL PRIMARY KEY,
    account_id BIGINT NOT NULL,
    status VARCHAR(20) NOT NULL,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    changed_by VARCHAR(100),
    reason VARCHAR(500),
    
    CONSTRAINT fk_status_history_account 
        FOREIGN KEY (account_id) 
        REFERENCES account(account_id)
        ON DELETE RESTRICT,  -- Запрещаем удаление счета, пока есть его история статусов
    
    CONSTRAINT chk_status_history_status 
        CHECK (status IN ('OPENED', 'ACTIVE', 'BLOCKED', 'CLOSED', 'FROZEN'))
);

COMMENT ON TABLE account_status_history IS 'История изменений статусов счетов (аудит)';
COMMENT ON COLUMN account_status_history.status IS 'Статус счета';
COMMENT ON COLUMN account_status_history.changed_by IS 'Кто изменил статус (пользователь/система)';

-- ==================== СОЗДАНИЕ ИНДЕКСОВ ====================

-- Индексы для таблицы client
CREATE UNIQUE INDEX idx_client_passport 
    ON client (passport_series, passport_number);
    
CREATE UNIQUE INDEX idx_client_phone 
    ON client (phone);
    
CREATE UNIQUE INDEX idx_client_email 
    ON client (email) 
    WHERE email IS NOT NULL;  -- Частичный индекс для уникальности email

-- Индексы для таблицы account
CREATE INDEX idx_account_client 
    ON account (client_id);
    
CREATE INDEX idx_account_status 
    ON account (closing_date) 
    WHERE closing_date IS NULL;  -- Быстрый поиск открытых счетов
    
CREATE INDEX idx_account_product_type 
    ON account (product_type_id);

-- Индексы для таблицы interest_rate_history
CREATE INDEX idx_rate_history_product 
    ON interest_rate_history (product_type_id);
    
CREATE INDEX idx_rate_history_dates 
    ON interest_rate_history (effective_from, effective_to);

-- Индексы для таблицы operation (самые важные для производительности!)
CREATE INDEX idx_operation_account 
    ON operation (account_id);
    
CREATE INDEX idx_operation_date 
    ON operation (operation_date DESC);  -- Чаще ищем свежие операции
    
CREATE INDEX idx_operation_account_date 
    ON operation (account_id, operation_date DESC);  -- Для истории по счету
    
CREATE INDEX idx_operation_type 
    ON operation (operation_type_id);
    
CREATE INDEX idx_operation_amount 
    ON operation (amount);

-- Индексы для таблицы account_status_history
CREATE INDEX idx_status_history_account 
    ON account_status_history (account_id);
    
CREATE INDEX idx_status_history_date 
    ON account_status_history (changed_at DESC);
-- Ваш SQL код здесь
