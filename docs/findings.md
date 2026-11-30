# Findings: 2025-26 value audit

Scope: 279 players with 1,000+ minutes in the 2025-26 regular season. The main population is the 166 players on veteran non-max contracts.

**Price index.** A group's salary per unit of production, divided by the same ratio for all 166 players. It is computed with VORP and with Win Shares, each with a 95% bootstrap interval (2,000 resamples). Above 1 means more salary per unit of production.

**Result rule.**
- **Overpaid or underpaid:** both indexes are on the same side of 1, and neither interval includes 1.
- **Metric-dependent:** the two indexes are on opposite sides of 1, and at least one interval excludes 1.
- **No clear difference:** everything else.

Source tables are in `output/tables/value_*.csv`. Each entry below gives the numbers and the result under the rule.

## 1. No role is clearly over- or underpaid

None of the six roles meets the overpaid or underpaid rule.

| Role | Players | VORP index | Win Shares index | Result |
|---|---|---|---|---|
| Secondary guards | 35 | 1.083 [0.824, 1.498] | 1.292 [1.017, 1.649] | no clear difference |
| Versatile forwards | 32 | 1.265 [0.973, 1.709] | 1.264 [1.033, 1.556] | no clear difference |
| Lead creators | 11 | 0.621 [0.434, 0.813] | 1.056 [0.806, 1.316] | metric-dependent |
| Rim bigs | 26 | 0.724 [0.501, 1.003] | 0.622 [0.425, 0.831] | no clear difference |
| Floor spacers | 29 | 1.228 [0.819, 2.272] | 0.880 [0.673, 1.130] | no clear difference |
| Low-usage wings | 33 | 1.079 [0.687, 2.086] | 0.835 [0.593, 1.153] | no clear difference |

## 2. Two leanings (tentative)

**Rim bigs: lower cost per unit of production.**
- **Main population:** both indexes are below 1, at 0.724 [0.501, 1.003] and 0.622 [0.425, 0.831]. The VORP interval reaches 1.003, so the result is no clear difference.
- **Robustness:** with the 51 veteran non-max players at 500-999 minutes added (35 Rim bigs), the indexes are 0.704 [0.513, 0.965] and 0.612 [0.447, 0.784]. That result is underpaid.

**Versatile forwards: higher cost per unit of production.**
- **Main population:** both indexes are above 1, at 1.265 [0.973, 1.709] and 1.264 [1.033, 1.556]. The VORP interval includes 1, so the result is no clear difference.
- **Robustness:** with the steal % 1.0 role labels (25 Versatile forwards), the indexes are 1.440 [1.111, 2.000] and 1.386 [1.097, 1.777]. That result is overpaid.

**Other roles whose result changes in a robustness check** (steal % 1.0 role labels):
- **Low-usage wings:** the main-population result is no clear difference, at 1.079 [0.687, 2.086] and 0.835 [0.593, 1.153]. With the steal % 1.0 labels (26 players), the indexes are 0.643 [0.430, 0.973] and 0.643 [0.441, 0.870]. That result is underpaid.
- **Floor spacers:** the main-population result is no clear difference, at 1.228 [0.819, 2.272] and 0.880 [0.673, 1.130]. With the steal % 1.0 labels (40 players), the indexes are 1.544 [1.040, 2.889] and 0.957 [0.755, 1.205]. That result is metric-dependent.

## 3. Lead creators are metric-dependent (11 players)

- **VORP:** the index is 0.621 [0.434, 0.813], below 1, and the interval excludes 1.
- **Win Shares:** the index is 1.056 [0.806, 1.316], above 1.
- **Result:** metric-dependent. The result is the same in both robustness checks, with 12 and 17 players.

## 4. Contract type

Salary per unit of production by contract group, all 279 players. These are point values with no intervals.

| Contract group | Players | Salary per VORP | vs veteran non-max | Salary per Win Share | vs veteran non-max |
|---|---|---|---|---|---|
| Veteran non-max | 166 | $14.06M | 1.00 | $3.50M | 1.00 |
| Rookie scale | 67 | $10.29M | 0.73 | $2.09M | 0.60 |
| Max level | 32 | $14.32M | 1.02 | $7.10M | 2.03 |

## 5. Hybrids are not undervalued, at all three cutoffs

Hybrid only means a ratio above the cutoff and not extreme. The figures are from the main population.

| Cutoff | Hybrid-only players | VORP index | Win Shares index | Result | Median residual (VORP / WS) |
|---|---|---|---|---|---|
| 0.70 | 92 | 1.024 [0.884, 1.205] | 1.006 [0.886, 1.135] | no clear difference | −0.050 / −0.222 |
| 0.75 | 71 | 0.937 [0.775, 1.136] | 0.957 [0.812, 1.102] | no clear difference | 0.021 / −0.095 |
| 0.80 | 54 | 0.974 [0.774, 1.269] | 0.992 [0.820, 1.183] | no clear difference | −0.050 / −0.131 |

The Spearman correlation between the hybrid ratio and the residual from each role's salary trend line is −0.104 for VORP (p = 0.18) and −0.128 for Win Shares (p = 0.10).

## 6. HDBSCAN Outliers show no robust price difference

- **Outliers (35 players):** VORP index 0.876 [0.642, 1.228], Win Shares index 0.752 [0.562, 0.954]. Result: no clear difference.
- **Noise in both HDBSCAN runs (23 players):** VORP index 1.071 [0.722, 2.001], Win Shares index 0.905 [0.629, 1.211]. Result: no clear difference.

## 7. Unique players: 13, too few to index

Thirteen players are extremes (far from every role).
- **By contract group:** 4 are on max-level contracts, 4 on rookie-scale contracts and 5 on veteran non-max contracts.
- **Too few to index:** the 5 veteran non-max players are below the 10-player minimum for an index, so they are listed in `value_small_groups_players.csv` instead.

## 8. Availability

The ten highest-paid players under 1,000 minutes earned a combined **$416,043,421** in 2025-26. Two of them didn't play at all.

## 9. Salary tiers (exploratory)

Tiers for veteran non-max contracts:
- **Low:** up to $5,685,000, the 2025-26 taxpayer mid-level exception.
- **Middle:** up to $14,104,000, the non-taxpayer mid-level exception.
- **High:** above $14,104,000.

| Population | Tier | Players | VORP index | Win Shares index | Result |
|---|---|---|---|---|---|
| Main (166) | Low | 57 | 0.295 [0.229, 0.409] | 0.232 [0.196, 0.280] | underpaid |
| Main (166) | Middle | 41 | 0.910 [0.696, 1.253] | 0.805 [0.671, 0.970] | no clear difference |
| Main (166) | High | 68 | 1.344 [1.181, 1.577] | 1.617 [1.446, 1.858] | overpaid |
| With 500-999-minute players (217) | Low | 86 | 0.361 [0.277, 0.515] | 0.269 [0.231, 0.319] | underpaid |
| With 500-999-minute players (217) | Middle | 57 | 1.011 [0.773, 1.437] | 0.891 [0.753, 1.073] | no clear difference |
| With 500-999-minute players (217) | High | 74 | 1.291 [1.115, 1.540] | 1.641 [1.463, 1.892] | overpaid |

Note: low-paid players only reach 1,000 minutes if they play well.

Players by role and tier (Low / Middle / High):

| Role | Main population (166) | With 500-999-minute players (217) |
|---|---|---|
| Secondary guards | 9 / 8 / 18 | 15 / 10 / 19 |
| Versatile forwards | 7 / 4 / 21 | 10 / 6 / 23 |
| Lead creators | 3 / 1 / 7 | 3 / 1 / 8 |
| Rim bigs | 13 / 4 / 9 | 17 / 8 / 10 |
| Floor spacers | 10 / 12 / 7 | 16 / 19 / 7 |
| Low-usage wings | 15 / 12 / 6 | 25 / 13 / 7 |

## Limitations

- **Dončić's salary:** ESPN shows $54,126,450 for Luka Dončić, against his $45,999,660 contract for 2025-26. The ESPN value is used.
- **Released and re-signed players:** ESPN lists only a player's latest deal. Players whose ESPN salary is less than half their `salary.csv` salary are flagged `released_and_resigned` and kept out of the main population: 4 among the 279. The flag also catches players whose option was declined and who re-signed for less.
- **Players with no salary:** Kobe Sanders, Rayan Rupert and Caleb Love have no 2025-26 ESPN salary. They are in the `unknown` contract group and are not in any price index.
- **Overpaid at the minimum salary:** this label is not meaningful. Some players listed as overpaid within their role earn about the minimum, for example Russell Westbrook ($2.30M), Adem Bona ($1.96M), Precious Achiuwa ($2.11M) and Jericho Sims ($2.46M).
