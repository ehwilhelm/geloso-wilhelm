# Replicating Lawson, Table 8: IMR 5 years after an EFW jump (29 Dec 2026)

Goal (Eric, 29 Dec 2026): replicate the "Infant Mortality Rate (5 yrs)"
column of Table 8 (p. 20) in Lawson's working paper
(`Papers/Lawson Working Paper.pdf`) with the IGME 2025 point estimates in
our panel. This covers liberalizers only. The IGME interval width (our data
quality measure) comes later.

Files in this folder, run in this order from the repository root:

| Step | File | What it does |
|---|---|---|
| 1 | `1) Validate Version20 panel.R` | Checks Version20 against its sources (review: `Version20 Data Review 2026-12-29.md`) |
| 2 | `2) Add UN 2015 policies to Version20.R` | Writes `Data/Version20_UN2015.csv`: Version20 plus the UN 2015 policy variables |
| 3 | `3) Replicate Lawson Table 8.R` | Builds the episodes, runs the six matching estimators, writes `Results/` |

Nishant's `Datawork~Nishant/Version20.csv` is not changed. Step 2 copies
every Version20 value exactly as text and adds 11 columns.

## 1. Lawson's design and how we implement it

| Item | Lawson (page) | Here |
|---|---|---|
| Treatment | EFW increase of 1 or more, sustained for at least 5 years; first increase only for repeat countries (pp. 6-7). She takes the jumps from Grier and Grier (2021) | EFW(t) - EFW(t-5) >= 1. Sustained = EFW(t+5) - EFW(t) >= -0.20, the Grier and Grier rule as stated in Grier (2025, PDF p. 4). First sustained jump per country |
| EFW series | Not stated (Grier and Grier used the EFW ratings of their vintage) | EFW Panel Dataset (project default since 24 Nov). Setting `EFW_INDEX = "ratings"` |
| Outcome | Infant mortality 5 years after the jump, from WDI (Table 1), which is an older IGME round | IGME 2025 median IMR at t+5 (`infantmortality`) |
| Period | 1979-2019, annual (p. 7). First jumps are 1975-80 (Table 2) | 5-year windows from 1975-80 to 2010-15; outcomes 1985-2020 |
| Covariates | GDP per capita, population, human capital, employment (PWT), plus 3 UN policy variables (p. 5). On p. 7 the propensity score uses "income, human capital, and economic freedom score lagged one year" | Run A: lagged EFW, GDP per capita (rgdpe/pop, in levels as in her Table 1), population, hc, emp, all at t-5, plus the UN 2015 policies. Runs D and E: the p. 7 set only |
| Policy coding | Fertility policy raise / maintain / lower / no intervention (bottom of Table 1); abortion grounds count; family planning support direct / indirect / none (p. 5) | Dummies with "no intervention" and "no support" as reference categories. The 2015 file's "No official policy" (12 countries) is merged into "no intervention", because her Table 1 has only four categories. The abortion count runs 0-7 |
| Matching | PSM with the nearest 1, 2 and 3 neighbours; Mahalanobis with the nearest 1, 2 and 3 (p. 7) | Matching::Match, ATT, with replacement. PSM uses a logit score, common support and no caliper. Mahalanobis uses Weight = 2 and no bias adjustment. Abadie-Imbens standard errors |
| Balance | Chi-squared covariate balance test, PSM rows only (Tables 4-9) | Stata pstest LR chi2 on the matched sample, reported for every row |
| Controls | Not described beyond "no shortage of potential control units" (p. 6) | Windows with an EFW change below 1 point, from countries that never jump or from treated countries before their first jump |

Covariates are taken at t-5, the last panel observation before the jump.
Her annual data lag them one year, and the 5-year panel cannot do that.

## 2. Treated episodes

- Our rule gives 70 jumps of at least 1 point. 63 of them are sustained, and
  52 are a country's first sustained jump. 51 of these have all the
  covariates (Bosnia and Herzegovina lacks them).
- Only 24 of our 52 episodes are also in Lawson's Table 2 in the same
  window. Of her 47 Table 2 rows, 30 have a change of 1 or more in our data.
  17 do not, for example Chile 1975-80 (0.84 here, 1.77 in her table),
  Portugal 1975-80 (0.66 vs 1.82), Hungary 1990-95 (0.90 vs 1.28) and Mali
  1995-2000 (-0.07 vs 1.28). The EFW Panel Dataset is chain-linked and
  revised, so a jump in an older EFW vintage can disappear.
  Lists: `Results/T1_our_treated_episodes.csv`,
  `Results/T1b_lawson_table2_on_our_data.csv`.
- Run B therefore also uses Lawson's own list as the treated set (46
  countries, first jump only, so Portugal 1990-95 is dropped). Everything
  else in run B comes from our data.

## 3. Results: IMR at t+5, deaths per 1,000 live births

Standard errors are in parentheses and chi2 p-values in brackets.
* p < 0.05, ** p < 0.01, *** p < 0.001, as in Lawson.

| Method | Lawson Table 8 | A: our jumps | B: Lawson's treated list |
|---|---|---|---|
| PSM, nearest neighbour | -26.16** (10.97), chi2 46 [0.000] | -8.17 (7.01), chi2 5.6 [0.90] | -16.82* (6.98), chi2 9.1 [0.61] |
| PSM, nearest 2 | -48.71*** (11.41), chi2 171 [0.000] | -6.52 (5.63), chi2 4.5 [0.95] | -16.05* (6.50), chi2 6.9 [0.81] |
| PSM, nearest 3 | -52.81*** (11.34), chi2 187 [0.000] | -6.70 (5.37), chi2 3.3 [0.99] | -13.45* (5.85), chi2 4.8 [0.94] |
| Mahalanobis, nearest neighbour | -69.51*** (11.05) | -2.72 (2.41) | -9.19*** (2.21) |
| Mahalanobis, nearest 2 | -50.32*** (11.14) | -4.46 (2.59) | -9.40*** (2.14) |
| Mahalanobis, nearest 3 | -53.39*** (11.23) | -4.06 (2.28) | -8.27*** (2.04) |
| Treated | 48 countries (text) | 50 PSM / 51 Mahalanobis | 45 PSM / 46 Mahalanobis |

Robustness, same six rows (full table: `Results/T2_table8_imr5_comparison.csv`):

- C, run A with the UN 2019 policy variables: only 23 treated remain.
  Estimates run from +2.5 to -4.5, none significant.
- D, run A with the p. 7 covariates only (lagged EFW, GDP per capita, hc):
  estimates run from +1.9 to -4.7, none significant.
- E, run B with the p. 7 covariates only: estimates run from 0.0 to -5.0,
  none significant.

## 4. How our estimates compare

1. With our episodes, every estimate is negative but small (-2.7 to -8.2)
   and none is significant. Lawson's estimates are 3 to 26 times larger.
2. With Lawson's own treated list on our data, the estimates double (-8 to
   -17) and all six are significant (PSM at 5%, Mahalanobis at 0.1%). They
   are still between one-eighth and two-thirds of hers. The closest is PSM
   nearest neighbour (-16.8 vs -26.2). The choice of episodes moves the
   estimates, but most of the gap to her numbers remains.
3. Her balance tests reject balance in every PSM row (p = 0.000). Ours pass
   in every row (p = 0.6 to 1.0). Her matched controls therefore still
   differed from her treated countries on the covariates, which can make
   level differences large.
4. Neither her design nor ours matches on infant mortality before the
   jump. In run A, the PSM-matched controls already had higher IMR at t-5
   (56.4 vs 48.5 for nearest neighbour). That gap is about the same size as
   the estimate at t+5 (43.7 vs 35.5). Most of the PSM estimate is a
   pre-existing difference, not a change after the jump.
5. In our data, the significance in run B needs the full p. 5 covariate
   list. With only the p. 7 covariates (run E), no estimate is significant.

## 5. Differences we cannot remove with this panel

- Annual vs 5-year data. Her timing (covariates lagged one year, outcome 5
  years after the jump) can only be approximated.
- The IMR vintage (an older IGME round via WDI vs IGME 2025) and the EFW
  vintage (her source vs the 2026 EFW Panel Dataset).
- Stata psmatch2 vs R Matching. These differ in standard errors, tie
  handling and the probit default (setting `PS_LINK = "probit"`). Common
  support and the control pool are not described in her paper.

## 6. Settings for further runs

Change these at the top of step 3, or with `Sys.setenv` before sourcing:

- `EFW_INDEX`: "panel" or "ratings"
- `STRICT`: TRUE for > 1, the project's rule since 20 Nov
- `SUSTAIN_TOL`: default 0.20
- `FIRST_START`: earliest window start
- `COV_AT`: "t-5" or "t"
- `PS_LINK`: "logit" or "probit"

Outputs in `Results/`:

- T1, T1b: episodes
- T2: the comparison table
- T3: covariate balance by method
- T4: propensity-score logit
- `run_log.txt`

Next, as agreed: Eric reviews the episode assumptions. Then the IGME
interval width is added as the data-quality control.
