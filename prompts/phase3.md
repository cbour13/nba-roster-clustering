Context
Phase 2 is done: all raw files are in data/raw (see docs/data_sources.md). Phase 3 turns them into one table with one row per player for 2025-26. The play-type files were copied by hand and have no player ID. ESPN is the salary source; salary.csv is a cross-check only.

Ask
Write and run r/02_clean_merge.R to do the following:
1. Basketball-Reference: keep season 2026, NBA only. For traded players keep the combined row (2TM, 3TM, 4TM), and keep a list of each player's teams. Join the five stat files on player_id and add an All-Star flag. Keep these columns:
   - Role: usg_percent, ast_percent, x3p_ar, f_tr, orb_percent, drb_percent, blk_percent, stl_percent, percent_fga_from_x0_3_range, percent_fga_from_x3_10_range, percent_fga_from_x16_3p_range, percent_dunks_of_fga
   - Value and profile: mp, age, experience, vorp, ws, bpm, ts_percent, x3p, x3pa, the five position percentages
2. Draft round: download Draft Pick History.csv from the same repo and commit into data/raw, and add it to docs/data_sources.md.
3. Name key for every source: lowercase, no accents, no punctuation, no suffixes (Jr., Sr., II, III, IV).
4. Play types: clean the column names. Combine each traded player's rows into one: sum possessions, and recompute frequency as play-type possessions ÷ total possessions, where a team's total possessions = Poss ÷ Freq. Join on the name key. A player missing from a play-type file gets frequency 0. Store the five frequencies as shares from 0 to 1.
5. ESPN salaries: drop the repeated header rows and the non-NBA team row, split name from position, turn salaries into numbers, and join on the name key.
6. Names that still don't match: propose fixes in data/interim/name_fixes.csv, apply them, and show me every pair.
7. Cross-check: for players in both ESPN and salary.csv (ignore 0.0 and Dead Cap rows), list every player whose two 2025-26 salaries differ by more than 1%.
8. contract_group, checked in this order:
   - two_way_or_partial: salary below $1,272,870
   - rookie_scale: first-round pick in the 2022 to 2025 drafts
   - max_level: salary at or above 24% of the cap in cap_reference.csv
   - veteran_non_max: everyone else with a salary
   - unknown: no salary
9. Save data/interim/players_all_2025_26.csv (every player). Then apply the 1,000-minute filter and save data/processed/players_2025_26.csv. Save to output/tables: the unmatched names, the salary cross-check, and the 25 highest-paid players under 1,000 minutes.
10. Log each rule above in docs/decisions.md.

Constraints
- Don't change anything in data/raw except adding the draft file.
- No scaling, transforms, PCA or clustering. That's Phase 4.
- Never drop a player silently: count and report every row removed, and why.
- When the two salary sources disagree, use ESPN's number. Don't fix salaries by hand.
- If two players share a name key, use team to tell them apart and tell me.
- Don't commit.

Verify
- Player counts after each step: season filter, combined rows, 1,000-minute filter
- In the final table: no duplicate players, no missing values in the 17 role variables, and play-type and shot-location shares between 0 and 1
- Zeros per play type
- Salary coverage in the final table, and the names with no salary
- The name-fix pairs and the cross-check disagreements
- Players per contract_group
- For two traded players: the per-team play-type rows next to the combined result






Context
Phase 3 ran. The salary cross-check shows ESPN lists only the latest deal for players who were released and re-signed, so they'd look like bargains in the audit.

Ask
Update r/02_clean_merge.R and rerun it:
1. Add a contract_group value, released_and_resigned, checked before the others: the ESPN salary is less than half of the salary.csv 2025-26 salary.
2. Add games played to both player tables.
3. Save output/tables/released_and_resigned.csv with both salaries for each flagged player.
4. In docs/data_sources.md, note that ESPN's figure is the latest contract only, and that it's wrong for Luka Doncic ($54,126,450 against a $45,999,660 contract). Log the new rule in docs/decisions.md.

Constraints
Change nothing else in the script. Keep ESPN's salary values as they are. Don't touch data/raw. Don't commit.

Verify
- Players per contract_group, before and after, for all 582 and for the final 279
- The flagged players with both salaries
- The final table still has 279 players and passes the same checks
\


Context
Phase 3 is reviewed. One note needs logging, then commit.

Ask
1. In docs/decisions.md, add: the released_and_resigned rule also catches players whose option was declined and who re-signed for less (Moritz Wagner: $11M option declined, re-signed at $5M). I'm keeping the rule as is. Mike Conley's flag is correct: he was traded twice, waived, and re-signed with Minnesota in February 2026.
2. Commit everything as "Phase 3: clean and merge" and push.

Constraints
No changes to scripts or data.

Verify
Show git log and git status after the push.