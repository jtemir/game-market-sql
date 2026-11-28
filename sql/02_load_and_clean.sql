-- ============================================================
-- 02_load_and_clean.sql
-- Загрузка данных из CSV и приведение базы в чистый вид
-- ============================================================

-- 1. Загрузка CSV через \copy (выполняется на стороне клиента psql)
\copy vgchartz_sales (img, title, console, genre, publisher, developer, critic_score, total_sales, na_sales, jp_sales, pal_sales, other_sales, release_date, last_update) FROM 'data/vgchartz-2024.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

\copy vgsales_classic (rank, name, platform, release_year, genre, publisher, na_sales, eu_sales, jp_sales, other_sales, global_sales) FROM 'data/vgsales.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

\copy steam_games (app_id, title, date_release, win, mac, linux, rating, positive_ratio, user_reviews, price_final, price_original, discount, steam_deck) FROM 'data/games1.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- В steam-200k.csv НЕТ заголовков, поэтому HEADER false!
\copy steam_user_activity (user_id, game_title, behavior_name, value, unused) FROM 'data/steam-200k.csv' WITH (FORMAT csv, HEADER false, ENCODING 'UTF8');


-- 2. UPDATE: Очистка значений и нормализация названий для JOIN
-- Заменяем текстовые 'N/A' на NULL в vgsales_classic и переводим год в INT
UPDATE vgsales_classic
SET release_year = NULL
WHERE release_year = 'N/A' OR TRIM(release_year) = '';

UPDATE vgsales_classic
SET publisher = NULL
WHERE publisher = 'N/A' OR TRIM(publisher) = '';

ALTER TABLE vgsales_classic
ALTER COLUMN release_year TYPE INT USING release_year::INT;

-- Исправляем аномалию в games1.csv: если игра платная (price_final > 0), но price_original = 0
UPDATE steam_games
SET price_original = price_final
WHERE price_final > 0 AND price_original = 0;

-- Заполняем normalized_title (нижний регистр, без знаков ™/® и лишних спецсимволов)
-- Это повышает точность объединения (JOIN) игр между консолями и Steam
UPDATE vgchartz_sales
SET normalized_title = TRIM(REGEXP_REPLACE(LOWER(title), '[^a-z0-9 ]', '', 'g'));

UPDATE vgsales_classic
SET normalized_title = TRIM(REGEXP_REPLACE(LOWER(name), '[^a-z0-9 ]', '', 'g'));

UPDATE steam_games
SET normalized_title = TRIM(REGEXP_REPLACE(LOWER(title), '[^a-z0-9 ]', '', 'g'));

UPDATE steam_user_activity
SET normalized_title = TRIM(REGEXP_REPLACE(LOWER(game_title), '[^a-z0-9 ]', '', 'g'));


-- 3. DELETE: Удаление мусорных записей и нерелевантного контента
-- Убираем саундтреки и артбуки из каталога Steam, чтобы не искажать анализ игр
DELETE FROM steam_games
WHERE LOWER(title) LIKE '%soundtrack%'
   OR LOWER(title) LIKE '%artbook%'
   OR LOWER(title) LIKE '%art collection%';

-- Убираем записи с пустыми названиями (если есть)
DELETE FROM vgchartz_sales
WHERE title IS NULL OR TRIM(title) = '';

-- Удаляем бесполезную колонку unused (везде нули)
ALTER TABLE steam_user_activity DROP COLUMN unused;


-- 4. Индексы для быстрого выполнения JOIN и группировок
CREATE INDEX idx_vgchartz_norm_title ON vgchartz_sales (normalized_title);
CREATE INDEX idx_vgsales_norm_title ON vgsales_classic (normalized_title);
CREATE INDEX idx_steam_games_norm_title ON steam_games (normalized_title);
CREATE INDEX idx_steam_activity_norm_title ON steam_user_activity (normalized_title);
CREATE INDEX idx_steam_activity_user ON steam_user_activity (user_id);


-- 5. INSERT: Сохраняем базовую сводку загруженных данных в витрину
INSERT INTO analysis_highlights (category, metric_name, metric_value)
VALUES
    ('Dataset Size', 'VGChartz Console Records', (SELECT COUNT(*)::TEXT FROM vgchartz_sales)),
    ('Dataset Size', 'Classic VGSales Records',  (SELECT COUNT(*)::TEXT FROM vgsales_classic)),
    ('Dataset Size', 'Steam Catalog Games',      (SELECT COUNT(*)::TEXT FROM steam_games)),
    ('Dataset Size', 'Steam User Events',        (SELECT COUNT(*)::TEXT FROM steam_user_activity));

SELECT * FROM analysis_highlights;