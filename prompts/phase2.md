Context
This is an R project in RStudio (renv on) for clustering 2025-26 NBA players. The raw data goes in data/raw. The data sources are:
- The Basketball-Reference CSVs from the GitHub repo sumitrodatta/bball-reference-datasets (Data folder), the same files as the Kaggle "NBA Stats (1947-present)" dataset.
- NBA.com Synergy play types, pulled with the hoopR package.
- 2025-26 salaries in salary.csv from the GitHub repo gabriel1200/site_Data.

Ask
1. Check that data/ is listed in .gitignore. If it isn't, stop and tell me.
2. Download these six files from the sumitrodatta repo into data/raw, unchanged: Advanced.csv, Player Shooting.csv, Player Totals.csv, Player Season Info.csv, All-Star Selections.csv, Player Play By Play.csv.
3. Write R/01_get_data.R. It pulls 2025-26 regular-season, player-level, offensive play-type data with hoopR for five play types: pick-and-roll ball handler, isolation, spot-up, pick-and-roll roll man, cut. Save one CSV per play type to data/raw, keeping player ID, name, team, games, possessions, frequency and points per possession. Run it.
4. Download salary.csv from gabriel1200/site_Data into data/raw, unchanged.
5. Create data/raw/cap_reference.csv with these values:
   - 2025-26 salary cap $154.647M, first apron $195.945M, second apron $207.824M
   - Max-contract tiers: 25%, 30% and 35% of the cap
6. Write docs/data_sources.md: each file, its link, today's date, and anything unusual you noticed.

Constraints
- Don't edit, clean, filter or merge any data. That's Phase 3.
- Only create or change files in data/raw, R/ and docs/.
- If hoopR fails or times out twice, stop and tell me. Don't try other ways to scrape NBA.com.
- Use the project's renv for any package you install, and tell me what you installed.
- Don't commit anything.

Verify
Report back with:
- Every file in data/raw with its row and column counts
- Confirmation that the Kaggle files contain season 2026 (= 2025-26)
- For each play-type file: how many players it has, and whether any player appears more than once (traded players)
- Confirmation that salary.csv has a "2025-26" column, and how many non-empty values it holds
- Confirmation that cap_reference.csv matches the numbers above
- The output of git status, showing that no data files would be committed





Context
Phase 2 stopped after hoopR timed out twice. I'll rerun the play-type pull myself, so leave it alone. salary.csv is stale (June 2025), so it becomes a cross-check only.

Ask

2. Get every player's 2025-26 salary from one source that covers the finished season: ESPN's NBA salary pages set to 2025-26. Save the table as scraped to data/raw/salaries_2025_26_espn.csv, and add the script to r/.
3. In docs/data_sources.md, note that salary.csv is stale and treats missing salaries as 0.0. Log the source change in docs/decisions.md.
4. Run renv::snapshot() so renv.lock records the new packages.

Constraints
- No cleaning, filtering or merging. That's Phase 3.
- If ESPN can't be reached or has no 2025-26 view, stop and tell me. Don't switch sources on your own.
- Don't retry hoopR. Don't commit.

Verify
- Row and column counts for every file in data/raw
- The ESPN file: number of players, number of teams, and any blank or zero salaries
- cap_reference.csv matches the numbers in prompts/phase2.md
- git status shows no data files




Context
hoopR failed again, so I copied the five play-type tables by hand from nba.com/stats (2025-26, regular season, totals, offensive). They're in data/raw as playtype_*.csv.

Ask
Check the five files, and record in docs/data_sources.md and docs/decisions.md that they were copied by hand, not pulled by r/01_get_data.R.

Constraints
Don't edit the files, rerun hoopR or commit.

Verify
For each file: rows, columns, number of players, any player listed more than once, and whether POSS holds whole-number season totals.


Context
Phase 2 data is all in data/raw. The plan is in docs/plan.md. Before I commit, a few loose ends need closing.

Ask
1. In docs/data_sources.md and docs/decisions.md, note that spot-up and cut may be incomplete (exactly 400 rows; traded players listed once) and that I'm using them as they are.
2. Finish README.md using the phases in docs/plan.md.
3. Update rule 3 in CLAUDE.md to allow one script per data source in Phase 2.
4. Check whether this project is connected to my GitHub repo. If the repo has commits I don't have locally, pull them and merge the two .gitignore files, keeping the data/ line.

Constraints
Don't touch data/raw. Don't commit or push. If step 4 hits anything beyond a .gitignore conflict, stop and tell me.

Verify
Show me the README, the new rule 3, and git status with the remote it's connected to.
