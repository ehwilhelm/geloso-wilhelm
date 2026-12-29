# Version20 Data Review (29 Dec 2026)

Panel: `Datawork~Nishant/Version20.csv` (Nishant, 6 Dec 2026).
Purpose: covariates for replicating Lawson (working paper), Table 8, p. 20,
liberalizers only.
Script: `Code/Replicate Lawson/1) Validate Version20 panel.R` (base R and
readxl). Every number below is in `Validation/validation_log.txt`.

## Summary

1. Version20 is Version19_updated plus five columns: `emp`, `fertpolicy`,
   `abortion_grounds`, `abortion_grounds_unknown` and `fpsupport`. The other
   137 columns and the 1,644 rows are unchanged, compared as text.
2. `emp` is the PWT 11.0 variable "number of persons engaged (in millions)",
   the one Lawson uses. It agrees with PWT in all 1,602 rows that have it.
3. The four UN columns match the 2019 DESA workbook in all 165 countries.
   They are static within each country, as you asked.
4. The main problem is coverage, not the merge. Only 107 of the 197
   countries in the 2019 workbook answered the UN Inquiry. In the panel, 89
   of 165 countries have all three of Lawson's policy variables. Matching on
   them would drop 38 of the 71 raw liberalization episodes, and 25 of the 46
   countries in Lawson's Table 2.
5. Lawson's categories look like the UN World Population Policies **2015**
   database, not the 2019 workbook (Section 4). The 2015 database covers 163
   of the 165 panel countries, all 71 episodes and all 46 of her Table 2
   countries.

## 1. Structure

- 1,644 rows, 165 countries, years 1970, 1975, ..., 2020 and 2024. There are
  no duplicate iso3-year keys.
- Added: `emp`, `fertpolicy`, `abortion_grounds`, `abortion_grounds_unknown`,
  `fpsupport`. Nothing was dropped.
- All 137 Version19_updated columns are identical as text, in the same row
  order.

## 2. emp (Penn World Tables 11.0)

- `emp` is present in 1,602 rows. In the 42 rows where it is missing, PWT has
  no value either: Papua New Guinea (all 12 rows), Libya 2005-2024,
  Timor-Leste 2005-2024, Russia 1975-1985, and 1970 or 1975 for 10 other
  countries. List: `Validation/B_emp_missing_rows.csv`.
- The PWT csv in the repo (`Downloaded Dataset_Updated.zip`, the PWT data
  tool export) rounds `emp` to whole millions. So the decimals cannot be
  checked to the last digit. The checks that can be run all pass:
  - round(emp) equals the PWT value in 1,602 of 1,602 rows.
  - The 2024 rows carry PWT 2023, the same rule as `pop` and `rgdpe`. Those
    two still equal PWT exactly in every row.
  - All 1,602 values are stored at single precision, which is how PWT
    ships its own files. That points to an official PWT file, not to
    rounding or interpolation.
  - emp <= pop in every row. emp/pop runs from 0.14 (Algeria 1975, Somalia)
    to 0.80.
- For Nishant: please commit the file the full-precision `emp` came from,
  so that the panel can be rebuilt from the repo.

## 3. UN World Population Policies 2019 columns

Source: `Datawork~Nishant/desa_pd_2019_fertility_family_planning_reproductive_health_country_data.xlsx`,
sheet "Table 1-Combined". Your copy has the same cell values in all six
sheets as the file on the UN site on 29 Dec. Only the file size differs,
because it was re-saved in Excel.

| Column | Built from | Matches workbook |
|---|---|---|
| fertpolicy | Q2.1, policy on the present level of fertility | 165 of 165 |
| abortion_grounds | count of "Yes" in Q2.34.a-i (9 grounds) | 165 of 165 |
| abortion_grounds_unknown | count of ".." in Q2.34.a-i (Nishant's extra) | 165 of 165 |
| fpsupport | Q2.25.a-c (provision of modern contraceptives) | 165 of 165 |

Coding choices worth knowing:

- `fpsupport`: Direct if Q2.25.a (the government provides contraceptives
  itself) is Yes. Indirect if a is No and either b (it funds
  non-governmental providers) or c (it permits them without funding) is Yes.
  No support if all three are No. Eight countries are Indirect only because
  of c: Georgia, Iraq, Japan, Kazakhstan, Latvia, Libya, Malta and the
  Netherlands. The 2019 workbook has no direct/indirect/no-support question,
  so some rule like this is needed.
- `abortion_grounds` counts only "Yes". A ".." (no answer for that ground)
  counts as not permitted. 35 countries have at least one "..", for example
  Pakistan (1 Yes, 7 "..") and Tanzania (2 Yes, 7 ".."). Where all nine are
  "..", the count is missing (Liberia, Romania, Saudi Arabia). Answers of
  "Varies by jurisdiction" also count as not permitted. That affects
  Bangladesh, Montenegro, Syria, the United Kingdom and Zambia.
- Countries where abortion is not permitted on any ground get 0. In the
  panel these are El Salvador, Haiti, Honduras, Libya, Malta, the
  Philippines and Suriname.

Coverage:

- 96 panel countries answered the 2019 Inquiry. 67 are in the workbook but
  show an em dash (no answer). Hong Kong and Taiwan are not in the workbook.
  The non-answers include the United States, France, Brazil, Chile, Poland,
  Hungary, Indonesia, Ghana, Uganda and Rwanda.
- 89 countries have all three of Lawson's variables. Seven more have only
  some of them.
- Liberalization episodes (EFW Panel Dataset change > 1 over t-5..t, end year
  1975-2020, before any adjacency or first-episode rule): 71 episodes in 57
  countries. 33 have all three 2019 variables. 68 have emp and hc at t-5.
  List: `Validation/D_liberalizer_coverage.csv`.
- Lawson's Table 2: all 46 countries are in the panel. Only 21 have all
  three 2019 variables. The other 25 are Bolivia, Brazil, Bulgaria, Chile,
  Costa Rica, Croatia, Dominican Republic, Estonia, France, Ghana, Hungary,
  Indonesia, Ireland, Israel, Jamaica, Jordan, Kuwait, Madagascar,
  Nicaragua, Poland, Portugal, Romania, Rwanda, Turkey and Uganda.

## 4. Which UN vintage did Lawson use?

Her paper says only "United Nations World Population Policies Database".
Four things point to the 2015 database
(`Source data/undesa_pd_2015_population_policies_fertility_fp_rh_dataset.xls`,
from the same UN page):

1. Her Table 1 labels the fertility policy categories raise, maintain, lower
   and "no intervention". "No intervention" is a category in the 2015
   database. The 2019 workbook uses "No Official Policy" instead.
2. Her p. 5 describes family planning support as "indirect, direct, or no
   support". That is a ready-made variable in the 2015 database ("Government
   support for family planning"). The 2019 workbook has three yes/no
   questions instead, which Nishant had to combine.
3. Her Table 1 policy dummies sum to 0.991 over 1,134 observations, so she
   had almost complete coverage. With the 2019 workbook, about 45 percent of
   countries are blank.
4. In the 2015 database all 197 countries have values. That covers 163 of
   the 165 panel countries (not Hong Kong or Taiwan), all 71 episodes and
   all 46 of her Table 2 countries.

The category shares do not settle it. Neither vintage reproduces her Table 1
shares exactly (panel country-years 1980-2015):

| | Raise | Maintain | Lower | No intervention / no official policy |
|---|---|---|---|---|
| Lawson Table 1 | 22.9 | 13.1 | 40.6 | 22.5 |
| 2015 database | 29.4 | 11.9 | 43.2 | 15.5 |
| 2019 workbook | 21.2 | 8.4 | 37.6 | 32.7 |

The vintages also disagree on the values. Of the 96 countries in both, 56
have the same fertility policy and 69 the same family planning support. The
2015 abortion count runs from 0 to 7 grounds, against 0 to 9 in the 2019
workbook. Country by country: `Validation/E_un2019_vs_un2015_by_country.csv`.

The 2021 workbook you also pushed
(`desa_unpd_2021_13_inquiry_reproductive_health_country.xlsx`) covers
reproductive health laws only. It has no question on the fertility policy,
so it cannot stand in for Q2.1.

## 5. For the next step (replication code)

These are notes from Lawson's paper, not findings about the data:

- She uses annual data for 1979-2019. Her outcomes are IMR 2 and 5 years
  after the jump, and her covariates are lagged one year. Version20 has
  5-year rows, so the "2 yrs" column of Table 8 cannot be built from it.
- Her IMR source in Table 1 is the World Development Indicators, not UN
  IGME.
- She takes her treated countries from Grier and Grier (2021): increases of
  1 or more, sustained, with only the first increase counted for countries
  that have more than one.
