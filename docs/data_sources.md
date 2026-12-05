# Data Sources

Where each raw file in `data/raw/` comes from. The `data/` folder is not in the repository, so use this file to download the data again.

All files below were downloaded or created on **2026-11-27** and saved unchanged.

## Basketball-Reference player stats

Source: GitHub repo [sumitrodatta/bball-reference-datasets](https://github.com/sumitrodatta/bball-reference-datasets), `Data/` folder. These are the same files as the Kaggle dataset [NBA Stats (1947-present)](https://www.kaggle.com/datasets/sumitrodatta/nba-aba-baa-stats) by Sumitro Datta.

Downloaded from commit [`3981e43`](https://github.com/sumitrodatta/bball-reference-datasets/commit/3981e43c07e963db539c527beb8a7b4b99ec8716) (2026-11-01, "2027 season first update").

| File | Link | Rows | Columns |
|---|---|---|---|
| `Advanced.csv` | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Advanced.csv) | 33,780 | 30 |
| `Player Shooting.csv` | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Player%20Shooting.csv) | 18,695 | 32 |
| `Player Totals.csv` | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Player%20Totals.csv) | 33,780 | 33 |
| `Player Season Info.csv` | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Player%20Season%20Info.csv) | 33,780 | 8 |
| `All-Star Selections.csv` | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/All-Star%20Selections.csv) | 2,058 | 6 |
| `Player Play By Play.csv` | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Player%20Play%20By%20Play.csv) | 18,695 | 26 |
| `Draft Pick History.csv` (downloaded 2026-11-28, for Phase 3) | [link](https://github.com/sumitrodatta/bball-reference-datasets/blob/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Draft%20Pick%20History.csv) | 8,443 | 8 |

To download a file again: `https://raw.githubusercontent.com/sumitrodatta/bball-reference-datasets/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/<file name, with spaces as %20>`

Notes:

- **Seasons are labeled by the year they end.** `season = 2026` means 2025-26.
- **The files include the season in progress.** Besides 2025-26, the season-level files have 441 partial rows for `season = 2027` (2026-27).
- **Traded players have more than one row per season.** In 2025-26 there are 733 rows for 582 players. 72 players have several rows: one combined row with `team` set to `2TM`, `3TM` or `4TM` (66, 5 and 1 players), plus one row per team they played for.
- **`Player Shooting.csv` and `Player Play By Play.csv` start in 1997**, so they have fewer rows than the other files.
- **Missing values are written as the text `NA`**, not left blank. Percentages are `NA` when there were no attempts (for example, `x3p_percent` for players with no 3-point attempts).
- **One 2025-26 row has a blank `pos`** (written as `NA`).
- **Player names keep accented characters** (for example, letters like "ć"). `salary.csv` has none, which matters when joining by name.
- **One name uses a Cyrillic letter:** Egor Dёmin is written with the Cyrillic "ё", not the Latin "ë".
- **In `Draft Pick History.csv`, `season` is the draft year** (Cooper Flagg is listed under 2025). It covers BAA and NBA drafts through 2026, has columns `season, lg, overall_pick, round, tm, player, player_id, college`, and every 2022-25 pick has a Basketball-Reference `player_id`.

## Salaries: ESPN (main source)

Source: ESPN's [NBA player salaries](https://www.espn.com/nba/salaries/_/year/2026) set to 2025-26 (all 12 pages, `.../year/2026/page/2` to `.../page/12`). Scraped by `r/01b_get_salaries_espn.R`. See `docs/decisions.md` for why ESPN replaced `salary.csv`.

| File | Link | Rows | Columns |
|---|---|---|---|
| `salaries_2025_26_espn.csv` | [link](https://www.espn.com/nba/salaries/_/year/2026) | 523 lines: 475 players + 48 header rows | 4 |

To download it again: run `r/01b_get_salaries_espn.R`.

Notes:

- **The file has no separate header line.** It is saved as scraped, so its first line is ESPN's own header row (`RK, NAME, TEAM, SALARY`).
- **ESPN's header row repeats inside the table.** It shows up 4 times on each of the 12 pages, 48 times in all, including the first line. Every other line is a player.
- **Every value is text, exactly as ESPN shows it.** `NAME` combines name and position (`"Stephen Curry, G"`), `TEAM` is the full team name, and `SALARY` has a dollar sign and commas (`"$59,606,817"`).
- **Each player appears once.** All 475 names are distinct, so traded players are listed under a single team.
- **One player is listed under a non-NBA team.** Maxwell Lewis is listed with the London Lions, which makes 31 distinct `TEAM` values.
- **Most positions are G, F or C.** Four players have a more specific one: Cody Martin (SF), Shake Milton (SG), Spencer Dinwiddie (PG) and Cameron Payne (PG).
- **No salaries are blank or zero.** The lowest are well under a minimum contract (for example, Ryan Nembhard at $321,875), so some amounts may be partial-season figures.
- **ESPN's figure is the player's latest contract only.** A player who was released and re-signed shows only the new deal, not what he was paid for 2025-26 in all. For example, Bradley Beal shows $5,354,000 with the Clippers, against $53,666,270 for 2025-26 in `salary.csv`. Phase 3 flags these players as `released_and_resigned` (see `docs/decisions.md`). ESPN's values are kept as they are.
- **ESPN's figure is wrong for Luka Doncic.** It shows $54,126,450, but his 2025-26 contract pays $45,999,660 (the amount in `salary.csv`). The ESPN value is kept as it is.
- **Names have no accented characters**, unlike the Basketball-Reference files.

## Salaries: salary.csv (cross-check only)

Source: [`salary.csv`](https://github.com/gabriel1200/site_Data/blob/master/salary.csv) in the GitHub repo [gabriel1200/site_Data](https://github.com/gabriel1200/site_Data).

**This file is stale and is used only as a cross-check.** It was last updated on 2025-06-17, before the 2025-26 season. It also writes missing salaries as `0.0` instead of leaving them blank, so a zero can mean "no salary recorded" rather than a real amount.

Downloaded from commit [`4303664`](https://github.com/gabriel1200/site_Data/commit/4303664f967bf823bfcda37eb41bf4488e35c132), the last commit that changed this file.

| File | Link | Rows | Columns |
|---|---|---|---|
| `salary.csv` | [link](https://github.com/gabriel1200/site_Data/blob/4303664f967bf823bfcda37eb41bf4488e35c132/salary.csv) | 387 | 11 |

To download it again: `https://raw.githubusercontent.com/gabriel1200/site_Data/4303664f967bf823bfcda37eb41bf4488e35c132/salary.csv`

Notes:

- **The file was last updated on 2025-06-17**, before 2025 free agency opened. Contracts signed, and trades made, after that date are not in it. `Team` is each player's team as of that date.
- **It has a `2025-26` column.** All 387 rows have a value there, but 27 player rows hold `0.0` rather than a salary (for example, Daeqwon Plowden, ATL).
- **Five rows are not players.** They are named `Dead Cap` (CLE, DAL, MEM, PHX, POR) and hold dead money. The `index` column is filled only on these five rows.
- **"No salary" is written two ways:** as `0.0` in some cells and as a blank in others (789 blank cells, mostly in later contract years).
- **Numbers are stored with decimals**, for example `45999660.0` for salaries and `27.0` for age.
- **Names have no accented characters**, unlike the Basketball-Reference files.

## Salary cap reference

| File | Link | Rows | Columns |
|---|---|---|---|
| `cap_reference.csv` | [NBA.com announcement](https://www.nba.com/news/nba-salary-cap-set-2025-26-season) | 6 | 4 |

Created by hand from the values given in the Phase 2 instructions, which match NBA.com's announcement of the 2025-26 cap:

- Salary cap $154,647,000, first apron $195,945,000, second apron $207,824,000, stored in full dollars (`unit = usd`).
- Max-contract tiers of 25%, 30% and 35% of the cap, stored as shares (`unit = share_of_cap`).

## NBA.com play types (copied by hand)

Source: the player play-type tables on [nba.com/stats](https://www.nba.com/stats), set to 2025-26, regular season, totals, offensive. **These files were copied by hand from the website on 2026-11-27. They were not pulled by `r/01_get_data.R`**, because hoopR timed out twice in Claude's session and failed again when the user ran the script (see `docs/decisions.md`).

| File | Page | Rows | Columns | Players | Players listed more than once |
|---|---|---|---|---|---|
| `playtype_pnr_handler.csv` | [P&R ball handler](https://www.nba.com/stats/players/ball-handler?TypeGrouping=offensive&SeasonYear=2025-26&SeasonType=Regular%20Season&PerMode=Totals) | 347 | 17 | 319 | 27 |
| `playtype_isolation.csv` | [Isolation](https://www.nba.com/stats/players/isolation?TypeGrouping=offensive&SeasonYear=2025-26&SeasonType=Regular%20Season&PerMode=Totals) | 284 | 17 | 267 | 17 |
| `playtype_spot_up.csv` | [Spot up](https://www.nba.com/stats/players/spot-up?TypeGrouping=offensive&SeasonYear=2025-26&SeasonType=Regular%20Season&PerMode=Totals) | 400 | 17 | 400 | 0 |
| `playtype_roll_man.csv` | [P&R roll man](https://www.nba.com/stats/players/roll-man?TypeGrouping=offensive&SeasonYear=2025-26&SeasonType=Regular%20Season&PerMode=Totals) | 269 | 17 | 266 | 3 |
| `playtype_cut.csv` | [Cut](https://www.nba.com/stats/players/cut?TypeGrouping=offensive&SeasonYear=2025-26&SeasonType=Regular%20Season&PerMode=Totals) | 339 | 17 | 339 | 0 |

To get them again: open each link and copy the full table (all pages).

Notes:

- **The spot-up and cut files may be missing rows.** In `pnr_handler`, `isolation` and `roll_man`, a traded player has one row per team. In `spot_up` and `cut`, no player appears more than once, and traded players show only one of their teams. For example, CJ McCollum has ATL and WAS rows in `pnr_handler` and `isolation`, but only WAS in `spot_up` and only ATL in `cut`. `spot_up` also has exactly 400 rows, a round number that may be a page or copy limit. **The user has decided to use both files as they are** (see `docs/decisions.md`).
- **There is no player ID column.** The website doesn't show one, so these files can only be matched to other data by name and team.
- **The file names differ from the script's.** `r/01_get_data.R` would write `playtype_pr_ball_handler.csv` and `playtype_pr_roll_man.csv`; the copied files are `playtype_pnr_handler.csv` and `playtype_roll_man.csv`. If the script ever runs successfully, it will write a second set of files under its own names.
- **All 17 columns of the website's table are kept**, not just the seven the script would keep: `PLAYER, TEAM, GP, Poss, Freq%, PPP, PTS, FGM, FGA, FG%, eFG%, FT Freq%, TOV Freq%, SF Freq%, And One Freq%, Score Freq%, Percentile`.
- **`Poss` holds whole-number season totals.** Every value is a whole number, `PTS / Poss` equals `PPP` in every row, and values go up to 648 (P&R ball handler).
- **No player has fewer than 10 possessions in any file.** The website seems to leave out players under 10 possessions, or a filter was set while copying.
- **Some column names contain a line break**, for example `"FT` / `Freq%"` across two lines, inside quotes. The files use Windows line endings (CRLF) and have no newline at the end.
- **The sort order differs.** `pnr_handler` is sorted by player name; the other four are sorted by `PTS`, highest first.
- **Names keep accented characters** (for example, Nikola Jokić), like the Basketball-Reference files and unlike the ESPN salary file.

## Salaries 2026-27: ESPN (exploratory offseason check only)

Source: ESPN's [NBA player salaries](https://www.espn.com/nba/salaries/_/year/2027) set to 2026-27 (all 13 pages). Scraped on 2026-12-04 by `r/10_offseason_2026.R`, which copies the Phase 2 scraper (`r/01b_get_salaries_espn.R`) with the season changed. It scrapes only if the file is missing, so the saved file is never overwritten. Used only by `r/10_offseason_2026.R`.

| File | Link | Rows | Columns |
|---|---|---|---|
| `salaries_2026_27_espn.csv` | [link](https://www.espn.com/nba/salaries/_/year/2027) | 565 lines: 513 player rows + 52 header rows | 4 |

Notes:

- **Same layout as the 2025-26 file:** saved as scraped, no separate header line, ESPN's header row repeated 4 times per page, every value text as shown.
- **Unlike 2025-26, some players appear more than once.** 43 rows are exact copies of another row (same name, team and salary). 12 players are listed twice for the same team with different salaries. For DeRozan, Caldwell-Pope and Klay Thompson the larger figure equals the 2026-27 amount of their old contract in `salary.csv`, apparently still being paid after release. The other 9 pairs differ by 10% or less. The user's rule: drop exact copies, and use the lower figure (see `docs/decisions.md`).
- **All 30 teams are NBA teams;** no player is listed under a non-NBA team.
- **The team is ESPN's team on the scrape date (2026-12-04),** so it reflects any trade made during the 2026-27 season so far.

## Salary cap reference 2026-27

| File | Link | Rows | Columns |
|---|---|---|---|
| `cap_reference_2026_27.csv` | [NBA Communications release](https://pr.nba.com/2026-27-salary-cap/) | 3 | 4 |

Created by hand on 2026-12-04 from NBA Communications' official release of June 30, 2026 ("NBA sets Salary Cap for 2026-27 season at $164.961 million"), in the same format as `cap_reference.csv`, which is not edited (CLAUDE.md rule 2):

- Salary cap $164,961,000, first apron $209,015,000, second apron $221,686,000 (`unit = usd`).
- The release also gives a tax level of $200,428,000 and mid-level exceptions of $15,044,000 (non-taxpayer), $6,064,000 (taxpayer) and $9,366,000 (room); these are not stored.
