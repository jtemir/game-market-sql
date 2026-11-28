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
```

## Key Findings

Based on **64,016** VGChartz console records, **16,598** classic VGSales records, **50,011** cleaned Steam games (861 soundtracks/artbooks removed), and **200,000** Steam user events:

1. **Genre Bestsellers & Market Share:** *Grand Theft Auto V* leads Action with **64.29M** console copies (**5.71%** of the genre, **9.37** avg critic score). *Call of Duty* sweeps the Shooter top 3 (*Black Ops* **30.99M**, *MW3* **30.71M**, *Black Ops II* **29.59M**), while *Red Dead Redemption 2* leads Action-Adventure (**19.71M**, **13.27%** share, **9.80** score) and *Skyrim* leads Role-Playing (**20.51M**).
2. **Regional Publisher Dominance:** *Activision* (**722.77M**), *Electronic Arts* (**644.13M**), and *EA Sports* (**485.66M**) top global sales. **18 of the top 20** publishers are North America-dominant; only *Nintendo* (**42.2%** JP share, **59.39M**) and *Konami* (**34.2%** JP share, **71.97M**) are Japan-dominant.
3. **Critics vs. Steam Players:** The widest player-favored gaps belong to *Terminator: Resistance* (**40.0** critic vs. **92%** Steam, **+52.0 pts**) and *ARK: Survival Evolved* (**40.0** vs. **83%**, **+43.0 pts** across **495k** reviews), while *Forza Motorsport* (**92.0** vs. **41%**, **-51.0 pts**) and *Battlefield 2042* (**75.0** vs. **40%**, **-35.0 pts**) show the sharpest negative gaps.
4. **Steam Backlog ("Unplayed Library") Effect:** DLC entries (e.g., *Skyrim: Dawnguard*, *Hearthfire*, *Dragonborn* — 365–378 buyers) show **100%** unplayed rates because playtime is logged under the base game. Among standalone games, bundle classics top the backlog list: *Ricochet* (**95.99%** never played — 503 of 524 buyers) and *Half-Life Deathmatch: Source* (**94.78%**).
5. **Steam Price Tiers vs. Catalog Average (78.34%):** **Mid-tier ($10–$29.99)** earns the highest average rating (**79.13%** across 7,383 games). **Premium / AAA ($30+)** generates the most engagement (**14,508** avg reviews vs. **1,130** in Budget `< $10`), whereas **Budget** dominates volume (**11,635** games) and average discounts (**9.37%**).
6. **Cross-Platform OS Support & Steam Deck:** **69.16%** of reviewed Steam games (**25,776** titles) are Windows-only (**75.97%** avg positive ratio). Full and partial cross-platform releases (**30.55%** combined) achieve higher player ratings (**79.71%–80.09%**), with **~100%** Steam Deck compatibility across groups.
7. **Cross-Dataset Set Operations (`INTERSECT`, `EXCEPT`, `UNION`):**
   - `INTERSECT`: **11,139** unique titles overlap between `vgsales_classic` and `vgchartz_sales`.
   - `EXCEPT`: Console mega-hits (10M+ copies) missing from Steam are overwhelmingly Nintendo exclusives, led by *Wii Sports* (**82.74M**), *Super Mario Bros.* (**40.24M**), and *Mario Kart Wii* (**35.82M**).
   - `UNION`: **3,409** unique publishers exist across both console datasets combined.
8. **Steam Player Engagement & Top Hardcore Users:** Out of **12,393** users, **46.84%** are Collector-only (**8.42%**, 0 hrs) or Casual (**38.42%**, `< 10` hrs), while **Hardcore (500+ hrs)** users represent **14.18%** (**1,757** players) yet average **46.3** games owned and **1,624.9** hours played. The #1 player (`user_id = 73017395`) logged **11,754.0** hours in a single title, closely followed by #2 (`10599862`) with **11,651.7** hours across **178** games.
