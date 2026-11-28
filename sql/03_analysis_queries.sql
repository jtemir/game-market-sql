-- ============================================================
-- 03_analysis_queries.sql
-- 8 аналитических запросов по игровой индустрии
-- ============================================================

-- ------------------------------------------------------------
-- ВОПРОС 1: Топ-3 бестселлеров в каждом жанре и их доля рынка
-- Концепции: CTE, GROUP BY, оконные функции (ROW_NUMBER, RANK, SUM OVER PARTITION BY)
-- Примечание: сначала суммируем продажи по всем консолям для каждой игры,
-- чтобы мультиплатформенные хиты (например, GTA V) не занимали сразу 3 места.
-- ------------------------------------------------------------
WITH game_totals AS (
    SELECT
        genre,
        title,
        SUM(total_sales) AS game_global_sales,
        ROUND(AVG(critic_score), 2) AS avg_critic_score
    FROM vgchartz_sales
    WHERE total_sales IS NOT NULL
      AND total_sales > 0
      AND genre IS NOT NULL
    GROUP BY genre, title
),
ranked_games AS (
    SELECT
        genre,
        title,
        game_global_sales,
        avg_critic_score,
        ROW_NUMBER() OVER (PARTITION BY genre ORDER BY game_global_sales DESC) AS rn,
        RANK() OVER (PARTITION BY genre ORDER BY game_global_sales DESC) AS sales_rank,
        SUM(game_global_sales) OVER (PARTITION BY genre) AS genre_total_sales
    FROM game_totals
)
SELECT
    genre,
    sales_rank,
    title,
    game_global_sales AS sales_millions,
    avg_critic_score,
    ROUND(100.0 * game_global_sales / NULLIF(genre_total_sales, 0), 2) AS genre_share_pct
FROM ranked_games
WHERE rn <= 3
ORDER BY genre, rn;


-- ------------------------------------------------------------
-- ВОПРОС 2: Региональное доминирование издателей (NA vs PAL vs JP)
-- Концепции: SUM, COUNT, GROUP BY, HAVING, CASE
-- ------------------------------------------------------------
SELECT
    publisher,
    COUNT(*) AS releases_count,
    ROUND(SUM(total_sales), 2) AS total_sales_m,
    ROUND(SUM(COALESCE(na_sales, 0)), 2) AS na_sales_m,
    ROUND(SUM(COALESCE(pal_sales, 0)), 2) AS pal_sales_m,
    ROUND(SUM(COALESCE(jp_sales, 0)), 2) AS jp_sales_m,
    ROUND(100.0 * SUM(COALESCE(jp_sales, 0)) / NULLIF(SUM(total_sales), 0), 1) AS jp_share_pct,
    CASE
        WHEN SUM(COALESCE(na_sales, 0)) >= SUM(COALESCE(pal_sales, 0))
         AND SUM(COALESCE(na_sales, 0)) >= SUM(COALESCE(jp_sales, 0)) THEN 'North America'
        WHEN SUM(COALESCE(pal_sales, 0)) >= SUM(COALESCE(na_sales, 0))
         AND SUM(COALESCE(pal_sales, 0)) >= SUM(COALESCE(jp_sales, 0)) THEN 'Europe / PAL'
        ELSE 'Japan'
    END AS dominant_region
FROM vgchartz_sales
WHERE publisher IS NOT NULL
  AND total_sales IS NOT NULL
GROUP BY publisher
HAVING SUM(total_sales) >= 10
ORDER BY total_sales_m DESC
LIMIT 20;


-- ------------------------------------------------------------
-- ВОПРОС 3: Критики против игроков Steam (пересечение двух датасетов)
-- Концепции: INNER JOIN, CTE, агрегация до JOIN, CASE, ORDER BY
-- ------------------------------------------------------------
WITH console_agg AS (
    SELECT
        normalized_title,
        MIN(title) AS game_title,
        ROUND(AVG(critic_score) * 10, 1) AS critic_score_100, -- Переводим из 10-балльной в 100-балльную шкалу
        ROUND(SUM(COALESCE(total_sales, 0)), 2) AS console_sales_m
    FROM vgchartz_sales
    WHERE critic_score IS NOT NULL
    GROUP BY normalized_title
),
steam_dedup AS (
    SELECT DISTINCT ON (normalized_title)
        normalized_title,
        positive_ratio,
        user_reviews,
        price_final
    FROM steam_games
    WHERE user_reviews >= 500
    ORDER BY normalized_title, user_reviews DESC
)
SELECT
    c.game_title,
    c.critic_score_100,
    s.positive_ratio AS steam_player_score,
    ROUND(s.positive_ratio - c.critic_score_100, 1) AS player_minus_critic_diff,
    s.user_reviews,
    c.console_sales_m,
    CASE
        WHEN c.critic_score_100 >= 80 AND s.positive_ratio >= 80 THEN 'Universal Hit'
        WHEN s.positive_ratio - c.critic_score_100 >= 15 THEN 'Players Favorite (Underrated by Critics)'
        WHEN c.critic_score_100 - s.positive_ratio >= 15 THEN 'Critics Favorite (Overrated for Players)'
        ELSE 'Mixed / Aligned'
    END AS reception_segment
FROM console_agg c
INNER JOIN steam_dedup s
    ON c.normalized_title = s.normalized_title
ORDER BY ABS(s.positive_ratio - c.critic_score_100) DESC
LIMIT 25;


-- ------------------------------------------------------------
-- ВОПРОС 4: Эффект «пылящейся библиотеки» (Backlog) в Steam
-- Какие популярные игры чаще всего покупают, но никогда не запускают?
-- Концепции: LEFT JOIN, COUNT(DISTINCT ...), условная агрегация (CASE), HAVING
-- ------------------------------------------------------------
WITH game_behavior AS (
    SELECT
        normalized_title,
        MIN(game_title) AS game_title,
        COUNT(DISTINCT CASE WHEN behavior_name = 'purchase' THEN user_id END) AS purchasers,
        COUNT(DISTINCT CASE WHEN behavior_name = 'play' THEN user_id END) AS active_players,
        ROUND(SUM(CASE WHEN behavior_name = 'play' THEN value ELSE 0 END), 1) AS total_hours_played
    FROM steam_user_activity
    GROUP BY normalized_title
    HAVING COUNT(DISTINCT CASE WHEN behavior_name = 'purchase' THEN user_id END) >= 100
),
steam_prices AS (
    SELECT DISTINCT ON (normalized_title)
        normalized_title,
        price_final,
        rating
    FROM steam_games
    ORDER BY normalized_title, user_reviews DESC
)
SELECT
    gb.game_title,
    gb.purchasers,
    gb.active_players,
    (gb.purchasers - gb.active_players) AS never_played_users,
    ROUND(100.0 * (gb.purchasers - gb.active_players) / NULLIF(gb.purchasers, 0), 2) AS backlog_rate_pct,
    ROUND(gb.total_hours_played / NULLIF(gb.active_players, 0), 1) AS avg_hours_per_player,
    sp.price_final AS current_steam_price,
    sp.rating AS steam_rating
FROM game_behavior gb
LEFT JOIN steam_prices sp
    ON gb.normalized_title = sp.normalized_title
ORDER BY backlog_rate_pct DESC
LIMIT 20;


-- ------------------------------------------------------------
-- ВОПРОС 5: Ценовые сегменты Steam vs средний рейтинг по всему каталогу
-- Концепции: CASE, GROUP BY, скалярный подзапрос в SELECT и HAVING
-- ------------------------------------------------------------
SELECT
    CASE
        WHEN price_final = 0 THEN '1. Free-to-Play ($0)'
        WHEN price_final < 10 THEN '2. Budget (< $10)'
        WHEN price_final < 30 THEN '3. Mid-tier ($10 - $29.99)'
        ELSE '4. Premium / AAA ($30+)'
    END AS price_tier,
    COUNT(*) AS games_count,
    ROUND(AVG(positive_ratio), 2) AS avg_positive_ratio,
    ROUND((SELECT AVG(positive_ratio) FROM steam_games WHERE user_reviews >= 50), 2) AS catalog_avg_ratio,
    ROUND(AVG(user_reviews), 0) AS avg_reviews,
    ROUND(AVG(discount), 2) AS avg_discount_pct
FROM steam_games
WHERE user_reviews >= 50
GROUP BY 1
HAVING AVG(positive_ratio) >= (
    SELECT AVG(positive_ratio) - 5
    FROM steam_games
    WHERE user_reviews >= 50
)
ORDER BY price_tier;


-- ------------------------------------------------------------
-- ВОПРОС 6: Кроссплатформенность в Steam (Windows only vs Multi-OS vs Steam Deck)
-- Концепции: CASE, GROUP BY, оконная функция SUM() OVER () для расчёта долей %
-- ------------------------------------------------------------
SELECT
    CASE
        WHEN win AND mac AND linux THEN 'Full Cross-Platform (Win + Mac + Linux)'
        WHEN win AND (mac OR linux) THEN 'Partial Cross-Platform (Win + Mac/Linux)'
        WHEN win AND NOT mac AND NOT linux THEN 'Windows Only'
        ELSE 'Other OS Combinations'
    END AS os_support_group,
    COUNT(*) AS games_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS catalog_share_pct,
    ROUND(100.0 * SUM(CASE WHEN steam_deck THEN 1 ELSE 0 END) / COUNT(*), 2) AS steam_deck_ready_pct,
    ROUND(AVG(positive_ratio), 2) AS avg_positive_ratio,
    ROUND(AVG(price_final), 2) AS avg_price_usd
FROM steam_games
WHERE user_reviews >= 20
GROUP BY 1
ORDER BY games_count DESC;


-- ------------------------------------------------------------
-- ВОПРОС 7: Операции над множествами (INTERSECT, EXCEPT, UNION)
-- ------------------------------------------------------------

-- 7a. INTERSECT: Игры, которые есть одновременно и в исторической vgsales, и в свежей vgchartz-2024
SELECT COUNT(*) AS common_games_between_vgsales_and_vgchartz
FROM (
    SELECT DISTINCT normalized_title FROM vgsales_classic
    INTERSECT
    SELECT DISTINCT normalized_title FROM vgchartz_sales
) AS common_titles;

-- 7b. EXCEPT: Легендарные бестселлеры (продажи > 10 млн в vgsales), которых НЕТ в каталоге Steam
SELECT
    v.name AS console_exclusive_hit,
    v.platform,
    v.release_year,
    v.publisher,
    v.global_sales
FROM vgsales_classic v
WHERE v.normalized_title IN (
    SELECT normalized_title FROM vgsales_classic WHERE global_sales >= 10
    EXCEPT
    SELECT normalized_title FROM steam_games
)
ORDER BY v.global_sales DESC
LIMIT 20;

-- 7c. UNION: Единый справочник уникальных издателей из обеих консольных баз
SELECT COUNT(*) AS total_unique_publishers
FROM (
    SELECT DISTINCT publisher FROM vgchartz_sales WHERE publisher IS NOT NULL
    UNION
    SELECT DISTINCT publisher FROM vgsales_classic WHERE publisher IS NOT NULL
) AS all_publishers;


-- ------------------------------------------------------------
-- ВОПРОС 8: Сегментация игроков Steam по вовлечённости и Топ-10 хардкорных геймеров
-- Концепции: CTE, GROUP BY, CASE, оконная функция RANK()
-- ------------------------------------------------------------

-- 8a. Распределение всех игроков по уровням активности
WITH user_stats AS (
    SELECT
        user_id,
        COUNT(DISTINCT CASE WHEN behavior_name = 'purchase' THEN normalized_title END) AS games_owned,
        COUNT(DISTINCT CASE WHEN behavior_name = 'play' THEN normalized_title END) AS games_played,
        SUM(CASE WHEN behavior_name = 'play' THEN value ELSE 0 END) AS total_hours
    FROM steam_user_activity
    GROUP BY user_id
)
SELECT
    CASE
        WHEN total_hours = 0 THEN '0. Collector Only (0 hrs)'
        WHEN total_hours < 10 THEN '1. Casual (< 10 hrs)'
        WHEN total_hours < 100 THEN '2. Regular (10 - 100 hrs)'
        WHEN total_hours < 500 THEN '3. Dedicated (100 - 500 hrs)'
        ELSE '4. Hardcore (500+ hrs)'
    END AS player_segment,
    COUNT(*) AS users_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS users_share_pct,
    ROUND(AVG(games_owned), 1) AS avg_games_owned,
    ROUND(AVG(total_hours), 1) AS avg_total_hours
FROM user_stats
GROUP BY 1
ORDER BY player_segment;

-- 8b. Топ-10 самых активных пользователей Steam по наигранным часам
WITH user_hours AS (
    SELECT
        user_id,
        COUNT(DISTINCT normalized_title) AS games_played,
        ROUND(SUM(value), 1) AS total_hours
    FROM steam_user_activity
    WHERE behavior_name = 'play'
    GROUP BY user_id
)
SELECT
    RANK() OVER (ORDER BY total_hours DESC) AS player_rank,
    user_id,
    games_played,
    total_hours,
    ROUND(total_hours / NULLIF(games_played, 0), 1) AS avg_hours_per_game
FROM user_hours
ORDER BY player_rank
LIMIT 10;