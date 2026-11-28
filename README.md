# Video Game Market & Steam Player Behavior Analysis (PostgreSQL)

Final SQL project analyzing global console video game sales, Steam store pricing/reviews, and player engagement across 4 relational tables in PostgreSQL.

## Database Schema

1. **`vgchartz_sales`** (`vgchartz-2024.csv`) — Modern console sales (in millions), regional breakdown (NA, PAL, Japan, Other), developers, publishers, and critic scores.
2. **`vgsales_classic`** (`vgsales.csv`) — Historical console sales benchmark used for cross-dataset set operations (`INTERSECT`, `EXCEPT`, `UNION`).
3. **`steam_games`** (`games1.csv`) — Steam catalog metadata: release dates, OS support (Windows, macOS, Linux, Steam Deck), positive review ratios, and pricing/discounts.
4. **`steam_user_activity`** (`steam-200k.csv`) — User-level interaction logs (`purchase` events and `play` hours).
5. **`analysis_highlights`** — Summary table storing key dataset metrics populated via `INSERT`.

*Note:* All title-based tables include a `normalized_title` column (lowercased, stripped of `™`/`®`/punctuation via `REGEXP_REPLACE`) to enable accurate `JOIN` and set operations across ecosystems.

## How to Run

1. Place `vgchartz-2024.csv`, `vgsales.csv`, `games1.csv`, and `steam-200k.csv` inside the `data/` directory.
2. Create the database and execute the scripts in order:

```bash
psql -U postgres -c "CREATE DATABASE video_games_db;"
psql -U postgres -d video_games_db -f sql/01_create_tables.sql
psql -U postgres -d video_games_db -f sql/02_load_and_clean.sql
psql -U postgres -d video_games_db -f sql/03_analysis_queries.sql