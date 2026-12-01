# NBA Roster Clustering

This project groups 2025-26 NBA players into types by how they're used, then audits what teams paid each type against what it produced, to recommend how a GM should build a roster under the apron-era salary cap.

## Business question

> How should an NBA general manager structure a roster that fits today's style of play while getting the most value out of a limited salary cap?

## Approach

- Players are clustered on role variables only.
- Value variables (salary, VORP, Win Shares and BPM) are held out of the clustering.
- k-means and HDBSCAN are compared on the same weighted variables.
- Hybrid players are flagged.
- A value audit within each cluster compares 2025-26 salary with 2025-26 production.
- The audit uses veteran non-max contracts only.
- A cluster is called overpaid or underpaid only when VORP and Win Shares agree.

The full plan is in [`docs/NBA Roster Strategy Clustering Build Plan.md`](docs/NBA%20Roster%20Strategy%20Clustering%20Build%20Plan.md).

## Project structure

```
nba-roster-clustering/
├── data/                       # not in the repository
│   ├── raw/                    # source files as downloaded, never edited
│   ├── interim/                # intermediate data
│   └── processed/              # analysis-ready data
├── docs/
│   ├── CLAUDE.md               # rules for Claude Code
│   ├── data_sources.md         # where each raw file came from, and when
│   ├── decisions.md            # dated log of analytical decisions
│   ├── findings.md             # value audit findings (Phase 9)
│   └── NBA Roster Strategy Clustering Build Plan.md
├── output/
│   ├── figures/                # saved figures (final/ holds the report and slide charts)
│   └── tables/                 # saved tables
├── prompts/                    # instructions given to Claude Code, by phase
│   ├── phase2.md
│   ├── phase3.md
│   ├── phase4.md
│   ├── phase5.md
│   ├── phase6.md
│   ├── phase7.md
│   ├── phase8.md
│   ├── phase9.md
│   └── phase10.md
├── r/                          # analysis scripts
│   ├── 01_get_data.R
│   ├── 01b_get_salaries_espn.R
│   ├── 02_clean_merge.R
│   ├── 03_prepare_variables.R
│   ├── 04_kmeans.R
│   ├── 05_hdbscan.R
│   ├── 06_compare.R
│   ├── 07_hybrids.R
│   ├── 08_value.R
│   └── 09_visuals.R
├── renv/                       # package environment
├── report/                     # final report
├── .gitignore
├── .Rprofile
├── LICENSE
├── nba-roster-clustering.Rproj
├── README.md
└── renv.lock
```

## How to rerun

1. Open `nba-roster-clustering.Rproj` in RStudio.
2. Restore the packages with `renv::restore()`.
3. Create the `data/raw/`, `data/interim/` and `data/processed/` folders. They are not in the repository.
4. Get the raw data into `data/raw/`. `docs/data_sources.md` has the link for every file.
   - Download the six Basketball-Reference files and `salary.csv`.
   - Run `r/01b_get_salaries_espn.R` to get the ESPN salaries.
   - Copy the five play-type tables from nba.com/stats by hand. `r/01_get_data.R` pulls them with hoopR, but NBA.com timed out, so the current files were copied by hand.
   - Create `cap_reference.csv` from the values in `docs/data_sources.md`.
5. Run the scripts in `r/` in numeric order. There is one script per phase, except Phase 2, which has one per data source.

   | Phase | Script |
   |---|---|
   | 1. Setup | None (done by hand) |
   | 2. Get the data | `01_get_data.R`, `01b_get_salaries_espn.R` |
   | 3. Clean and merge | `02_clean_merge.R` (needs `data/interim/name_fixes.csv`; a copy is in `output/tables/name_fixes_applied.csv`) |
   | 4. Prepare the clustering variables | `03_prepare_variables.R` |
   | 5. K-means | `04_kmeans.R` |
   | 6. HDBSCAN | `05_hdbscan.R` |
   | 7. Compare the two methods | `06_compare.R` |
   | 8. Hybrid players | `07_hybrids.R` |
   | 9. Value audit | `08_value.R` |
   | 10. Visuals | `09_visuals.R` |
   | 11. Strategy, write-up and final checks | Not written yet |

6. Render the report in `report/`.

## Data

The data is not stored in this repository. `docs/data_sources.md` lists every file, its link, the date it was downloaded and anything unusual about it.

| Source | What it provides |
|---|---|
| [NBA Stats (1947-present)](https://www.kaggle.com/datasets/sumitrodatta/nba-aba-baa-stats) by Sumitro Datta on Kaggle, also mirrored on GitHub at [sumitrodatta/bball-reference-datasets](https://github.com/sumitrodatta/bball-reference-datasets) | Player season stats from Basketball-Reference |
| NBA.com play types, copied by hand from [nba.com/stats](https://www.nba.com/stats/players/isolation) | How often each player used five play types |
| [ESPN NBA salaries](https://www.espn.com/nba/salaries/_/year/2026), set to 2025-26 | 2025-26 player salaries |
| [salary.csv](https://github.com/gabriel1200/site_Data/blob/master/salary.csv) in gabriel1200/site_Data | A cross-check for the salaries. It was last updated before the 2025-26 season. |
| [NBA.com](https://www.nba.com/news/nba-salary-cap-set-2025-26-season) | 2025-26 salary cap and apron levels |

## Limitations

- Defense is only partly measured.
- The analysis covers one season and one salary year.
- Rookie-scale and max contracts are set by the CBA, not by the market.
- The 1,000-minute filter leaves out injured or benched high earners.
- NBA.com and Basketball-Reference data are joined by player name, so differences in how a name is spelled can cause missed matches.
- The spot-up and cut tables may be missing some players. Missing players count as 0% for that play type.

## License

The code is released under the MIT License (see `LICENSE`). The data belongs to its sources.
