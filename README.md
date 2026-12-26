# NBA Roster Clustering

This project groups 2025-26 NBA players into types by how they're used, then audits what teams paid each type against what it produced, to recommend how a GM should build a roster under the apron-era salary cap.

- **Live report:** https://cbour13.github.io/nba-roster-clustering/
- **Tableau dashboard:** https://public.tableau.com/views/NBACLUSTERING/Roleandvaluespread (built from the Python version; 6 of 279 players have a different role than in the live report)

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

## Key findings

From the 2025-26 value audit of 166 veteran non-max contracts, plus 67 rookie-scale contracts for comparison. Full results, intervals and robustness checks are in [docs/findings.md](docs/findings.md).

1. **Only Rim bigs came out underpaid, and only narrowly.** The top of their VORP interval (0.993) is just below 1, and the result is sensitive to which players count as Rim bigs. Four of the other five roles show no clear difference, and Lead creators depend on which production metric is used. The results for two roles (Versatile forwards and Floor spacers) change in a robustness check.
2. **Rookie-scale contracts cost 27% to 40% less per unit of production** than veteran non-max contracts. Rookie salaries are set by the CBA, not by the market.
3. **Exploratory: small veteran contracts cost about 70% to 77% less per unit of production than the veteran average**, and large ones cost 34% to 62% more. Low-paid players only reach the 1,000-minute cutoff if they play well, so that group is selected on performance.

## Project structure

```
nba-roster-clustering/
├── data/                       # not in the repository
│   ├── raw/                    # source files as downloaded, never edited
│   ├── interim/                # intermediate data
│   └── processed/              # analysis-ready data
├── docs/
│   ├── data_sources.md         # where each raw file came from, and when
│   ├── decisions.md            # dated log of analytical decisions
│   └── findings.md             # value audit findings (Phase 9)
├── output/
│   ├── figures/                # saved figures (final/ holds the report and slide charts)
│   └── tables/                 # saved tables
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
│   ├── 09_visuals.R
│   └── 10_offseason_2026.R      # exploratory: summer 2026 moves judged with the 2025-26 model
├── renv/                       # package environment
├── report/                     # final presentation: roster_strategy.qmd, a demo app with a sidebar (one view per section)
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
