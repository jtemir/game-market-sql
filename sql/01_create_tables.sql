-- ============================================================
-- 01_create_tables.sql
-- Создание таблиц для анализа игровой индустрии (Консоли + Steam)
-- ============================================================

-- Очищаем старые таблицы, если скрипт запускается повторно
DROP TABLE IF EXISTS analysis_highlights;
DROP TABLE IF EXISTS steam_user_activity;
DROP TABLE IF EXISTS steam_games;
DROP TABLE IF EXISTS vgsales_classic;
DROP TABLE IF EXISTS vgchartz_sales;

-- 1. Актуальные консольные продажи и оценки критиков (vgchartz-2024.csv)
CREATE TABLE vgchartz_sales (
    id SERIAL PRIMARY KEY,
    img TEXT,
    title TEXT NOT NULL,
    console VARCHAR(50),
    genre VARCHAR(100),
    publisher VARCHAR(255),
    developer VARCHAR(255),
    critic_score NUMERIC(4, 2),
    total_sales NUMERIC(10, 2),
    na_sales NUMERIC(10, 2),
    jp_sales NUMERIC(10, 2),
    pal_sales NUMERIC(10, 2),
    other_sales NUMERIC(10, 2),
    release_date DATE,
    last_update DATE,
    normalized_title TEXT -- Служебная колонка для чистого JOIN со Steam
);

-- 2. Исторический датасет продаж (vgsales.csv)
-- release_year временно TEXT, т.к. в исходном CSV встречаются значения 'N/A'
CREATE TABLE vgsales_classic (
    rank INT,
    name TEXT NOT NULL,
    platform VARCHAR(50),
    release_year TEXT,
    genre VARCHAR(100),
    publisher VARCHAR(255),
    na_sales NUMERIC(10, 2),
    eu_sales NUMERIC(10, 2),
    jp_sales NUMERIC(10, 2),
    other_sales NUMERIC(10, 2),
    global_sales NUMERIC(10, 2),
    normalized_title TEXT
);

-- 3. Каталог Steam: цены, скидки, платформы и отзывы (games1.csv)
CREATE TABLE steam_games (
    app_id INT PRIMARY KEY,
    title TEXT NOT NULL,
    date_release DATE,
    win BOOLEAN,
    mac BOOLEAN,
    linux BOOLEAN,
    rating VARCHAR(50),
    positive_ratio INT,
    user_reviews INT,
    price_final NUMERIC(10, 2),
    price_original NUMERIC(10, 2),
    discount NUMERIC(5, 2),
    steam_deck BOOLEAN,
    normalized_title TEXT
);

-- 4. Поведение пользователей Steam: покупки и часы игры (steam-200k.csv)
CREATE TABLE steam_user_activity (
    activity_id SERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    game_title TEXT NOT NULL,
    behavior_name VARCHAR(20) NOT NULL, -- 'purchase' или 'play'
    value NUMERIC(10, 2) NOT NULL,      -- 1.0 для покупки, часы для игры
    unused INT,                         -- В CSV всегда 0, удалим на этапе очистки
    normalized_title TEXT
);

-- 5. Итоговая витрина для демонстрации INSERT (ключевые рекорды)
CREATE TABLE analysis_highlights (
    highlight_id SERIAL PRIMARY KEY,
    category VARCHAR(100) NOT NULL,
    metric_name VARCHAR(150) NOT NULL,
    metric_value TEXT NOT NULL,
    recorded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);