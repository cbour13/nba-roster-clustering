# CLAUDE.md

Project rules for working in this repository. Follow them exactly.

## Rules

1. **The user makes every analytical decision.** Do not choose methods, features, transformations, filters, thresholds, cluster counts, distance metrics, imputation strategies, or interpretations on your own. When a decision is needed, present the options and wait for the user to choose.

2. **Never edit files in `data/raw/`.** Raw data is read-only: do not modify, overwrite, rename, move, or delete anything there. Write derived data to `data/interim/` or `data/processed/`.

3. **One script per phase, run in order.** Each phase of the analysis lives in its own script, and the scripts are run in sequence. Do not combine phases into one script or split one phase across several scripts. The one exception is Phase 2 (getting the data), which may have one script per data source.

4. **One fixed random seed, used everywhere.** Every script that involves randomness sets the same seed. Do not introduce a different seed or leave randomness unseeded.

5. **Every table and figure is saved to `output/`.** Do not leave tables or figures only printed to the console or shown in the viewer; write each one to a file in `output/`.

6. **Log every decision in `docs/decisions.md`.** When the user makes an analytical choice (e.g. k, minPts, cutoffs, weights), add a dated entry using the template in that file, with the exact value and the user's reasoning. Never edit or delete past entries; record a revision as a new entry that references the one it supersedes.

7. **Commit at the end of every phase, then push.** The commit message names the phase, e.g. `Phase 3: clean and merge`. Push right after the commit.

8. **Claude Code commits only when the user says so.** Never commit or push on your own initiative, even at the end of a phase. When a phase is finished, say so and wait for the user to ask for the commit.
