# =============================================================================
# Code/Replicate Lawson/1) Validate Version20 panel.R        29 Dec 2026
#
# Task (Eric, 29 Dec 2026): replicate Table 8 (p. 20) of Lawson's working
# paper (Papers/Lawson Working Paper.pdf), liberalizers only. Step 1 is to
# validate Nishant's Datawork~Nishant/Version20.csv. Version20 adds five
# columns to Version19_updated.csv:
#   emp                       PWT 11.0, persons engaged (millions)
#   fertpolicy                UN World Population Policies 2019, Q2.1
#                             (policy on the present level of fertility)
#   abortion_grounds          count of "Yes" in Q2.34.a - Q2.34.i
#   abortion_grounds_unknown  count of ".." in Q2.34.a - Q2.34.i (Nishant's
#                             extra column, not requested)
#   fpsupport                 from Q2.25.a - Q2.25.c (government provision of
#                             modern contraceptive methods)
# Lawson (p. 5) matches on GDP pc, population, human capital, employment
# (all PWT) and three UN World Population Policies variables: policy on the
# fertility rate, number of grounds on which abortion is permitted, and
# government support for family planning (direct, indirect, none).
#
# Checks
#   A  Structure: keys, years, and that the 137 Version19_updated columns are
#      unchanged (compared as text).
#   B  emp against PWT 11.0 (the csv in "Downloaded Dataset_Updated.zip").
#      That csv (PWT data tool export) rounds emp to whole millions, so the
#      check is round(emp) == PWT emp; also missing pattern, 2024 = PWT 2023,
#      single-precision storage (PWT ships its data in float), emp <= pop.
#   C  The four UN columns rebuilt from the 2019 DESA workbook, country by
#      country, and the coverage of the workbook (which countries answered
#      the 2019 UN Inquiry).
#   D  Coverage of liberalization episodes (EFW Panel Dataset change > 1 over
#      t-5..t, end year 1975-2020) and of Lawson's Table 2 countries.
#   E  For comparison: the same three variables from the UN World Population
#      Policies 2015 database, whose categories ("No intervention"; direct,
#      indirect, no support) are the ones in Lawson's Table 1 and p. 5.
#
# Inputs (read-only): Datawork~Nishant/Version20.csv, Version19_updated.csv,
#   Datawork~Nishant/Downloaded Dataset_Updated.zip (PWT 11.0),
#   Datawork~Nishant/desa_pd_2019_..._country_data.xlsx (Eric pushed it on
#   29 Dec; same cell values as the copy on the UN site that day),
#   Code/Replicate Lawson/Source data/undesa_pd_2015_population_policies_
#   fertility_fp_rh_dataset.xls (downloaded 29 Dec 2026 from
#   https://www.un.org/development/desa/pd/data/world-population-policies)
# Outputs: Code/Replicate Lawson/Validation/
# Packages: base R and readxl only.
# =============================================================================

suppressPackageStartupMessages(library(readxl))

find_root <- function() {
  d <- normalizePath(getwd(), winslash = "/")
  for (i in 1:5) {
    if (dir.exists(file.path(d, "Code")) && dir.exists(file.path(d, "Datawork~Nishant")))
      return(d)
    d <- dirname(d)
  }
  stop("Run this script from the repository root or from a folder inside it.")
}
root    <- find_root()
nishant <- file.path(root, "Datawork~Nishant")
here    <- file.path(root, "Code", "Replicate Lawson")
src     <- file.path(here, "Source data")
out     <- file.path(here, "Validation")
dir.create(out, showWarnings = FALSE, recursive = TRUE)

V20_FILE <- file.path(nishant, "Version20.csv")
V19_FILE <- file.path(nishant, "Version19_updated.csv")
PWT_ZIP  <- file.path(nishant, "Downloaded Dataset_Updated.zip")
WPP19    <- "desa_pd_2019_fertility_family_planning_reproductive_health_country_data.xlsx"
WPP19_FILE <- file.path(nishant, WPP19)
WPP15_FILE <- file.path(src, "undesa_pd_2015_population_policies_fertility_fp_rh_dataset.xls")

EMDASH <- "\u2014"   # the 2019 workbook marks countries that did not answer with an em dash
log_lines <- character(0)
say <- function(...) {
  s <- paste0(...)
  cat(s, "\n")
  log_lines <<- c(log_lines, s)
}

# -----------------------------------------------------------------------------
# A  Structure
# -----------------------------------------------------------------------------
say("== A  Structure")
v20 <- read.csv(V20_FILE, check.names = FALSE, stringsAsFactors = FALSE, na.strings = c("NA", ""))
v19 <- read.csv(V19_FILE, check.names = FALSE, stringsAsFactors = FALSE, na.strings = c("NA", ""))
say("Version20: ", nrow(v20), " rows x ", ncol(v20), " columns; Version19_updated: ",
    nrow(v19), " x ", ncol(v19))
say("Duplicate iso3-year keys: ", sum(duplicated(v20[, c("iso3", "year")])))
say("Countries: ", length(unique(v20$iso3)), "; years: ", paste(sort(unique(v20$year)), collapse = " "))
new_cols <- setdiff(names(v20), names(v19))
say("Columns added: ", paste(new_cols, collapse = ", "))
dropped <- setdiff(names(v19), names(v20))
say("Columns dropped: ", if (length(dropped)) paste(dropped, collapse = ", ") else "none")
t20 <- read.csv(V20_FILE, check.names = FALSE, colClasses = "character", na.strings = character(0))
t19 <- read.csv(V19_FILE, check.names = FALSE, colClasses = "character", na.strings = character(0))
same_rows <- identical(t20$iso3, t19$iso3) && identical(t20$year, t19$year)
n_changed <- sum(vapply(names(t19), function(c) any(t20[[c]] != t19[[c]]), logical(1)))
say("Same rows in the same order: ", same_rows, "; Version19_updated columns with any text change: ", n_changed)

# -----------------------------------------------------------------------------
# B  emp against PWT 11.0
# -----------------------------------------------------------------------------
say("")
say("== B  emp against PWT 11.0")
members <- unzip(PWT_ZIP, list = TRUE)$Name
pwt_member <- grep("pwt110 \\(2\\)-Data\\.csv$", members, value = TRUE)
pwt_member <- pwt_member[!grepl("__MACOSX", pwt_member)][1]
pwt <- read.csv(unz(PWT_ZIP, pwt_member), stringsAsFactors = FALSE)[, c("countrycode", "year", "emp", "pop", "rgdpe")]
names(pwt) <- c("iso3", "pwt_year", "emp_pwt", "pop_pwt", "rgdpe_pwt")
say("PWT csv: ", pwt_member, "; last year ", max(pwt$pwt_year),
    "; emp values that are not whole numbers: ", sum(pwt$emp %% 1 != 0, na.rm = TRUE))

b <- v20[, c("country", "iso3", "year", "emp", "pop", "rgdpe")]
b$pwt_year <- ifelse(b$year == 2024, 2023, b$year)   # no PWT 2024 yet: 2023 stands in
b <- merge(b, pwt, by = c("iso3", "pwt_year"), all.x = TRUE, sort = FALSE)
b <- b[order(b$iso3, b$year), ]
has <- !is.na(b$emp)
say("emp present: ", sum(has), " of ", nrow(b), "; missing: ", sum(!has),
    " (PWT also missing in ", sum(!has & is.na(b$emp_pwt)), " of them)")
say("emp present but PWT missing: ", sum(has & is.na(b$emp_pwt)))
rnd <- floor(b$emp + 0.5)
say("round(emp) equals PWT emp: ", sum(has & rnd == b$emp_pwt, na.rm = TRUE), " of ", sum(has))
say("pop equals PWT exactly: ", sum(b$pop == b$pop_pwt, na.rm = TRUE), " of ", sum(!is.na(b$pop)),
    "; rgdpe: ", sum(b$rgdpe == b$rgdpe_pwt, na.rm = TRUE), " of ", sum(!is.na(b$rgdpe)),
    " (2024 rows compared with PWT 2023)")
as_single <- function(x) readBin(writeBin(x, raw(), size = 4), "double", n = length(x), size = 4)
e <- b$emp[has]
say("emp values stored exactly as single precision (as in PWT's own files): ",
    sum(abs(as_single(e) - e) <= 1e-12 * abs(e)), " of ", length(e))
say("emp <= pop in every row: ", all(b$emp[has] <= b$pop[has], na.rm = TRUE),
    "; emp/pop ranges from ", round(min(b$emp / b$pop, na.rm = TRUE), 3), " to ",
    round(max(b$emp / b$pop, na.rm = TRUE), 3))
miss_emp <- b[!has, c("country", "iso3", "year")]
write.csv(miss_emp, file.path(out, "B_emp_missing_rows.csv"), row.names = FALSE)
say("Missing emp rows by country: ",
    paste(names(table(miss_emp$country)), table(miss_emp$country), sep = " ", collapse = "; "))

# -----------------------------------------------------------------------------
# C  The four UN columns against the 2019 workbook
# -----------------------------------------------------------------------------
say("")
say("== C  UN World Population Policies 2019")
say("Workbook: ", sub(paste0(root, "/"), "", WPP19_FILE, fixed = TRUE))
w <- suppressMessages(read_excel(WPP19_FILE, sheet = "Table 1-Combined", col_names = FALSE, col_types = "text"))
w <- as.data.frame(w, stringsAsFactors = FALSE)
hdr <- vapply(seq_len(ncol(w)), function(j) paste(na.omit(unlist(w[9:12, j])), collapse = " | "), "")
find_col <- function(code) {
  # data column whose header cell starts with the question code, not its footnote column
  pat <- paste0("(^|\\| )", gsub(".", "\\.", code, fixed = TRUE), "\\.\\s")
  j <- which(grepl(pat, hdr) & !grepl(paste0(gsub(".", "\\.", code, fixed = TRUE), "\\.\\s*Footnote"), hdr))
  # for single-column questions (2.1) the header also holds the sub-question row; keep the first match
  if (length(j) == 0) stop("Column not found: ", code)
  j[1]
}
q <- c("2.1", paste0("2.25.", letters[1:3]), "2.34.0", paste0("2.34.", letters[1:9]))
jj <- vapply(q, find_col, integer(1))
un <- w[!is.na(w[[4]]) & w[[4]] == "Country", c(2, 3, jj)]
names(un) <- c("un_name", "m49", gsub(".", "_", paste0("q", q), fixed = TRUE))
un$un_name <- trimws(un$un_name)
say("Countries in the workbook: ", nrow(un), "; answered the 2019 Inquiry (Q2.1 not an em dash): ",
    sum(un$q2_1 != EMDASH))

# panel name -> workbook name (only names that differ)
crosswalk <- c(
  "Bolivia" = "Bolivia (Plurinational State of)", "Brunei" = "Brunei Darussalam",
  "Congo, Dem. Rep." = "Democratic Republic of the Congo", "Congo, Rep." = "Congo",
  "Cote d'Ivoire" = "C\u00f4te d'Ivoire", "Czech Republic" = "Czechia",
  "Iran" = "Iran (Islamic Republic of)", "Laos" = "Lao People's Democratic Republic",
  "Moldova" = "Republic of Moldova", "Russia" = "Russian Federation",
  "South Korea" = "Republic of Korea", "Syria" = "Syrian Arab Republic",
  "Tanzania" = "United Republic of Tanzania", "United States" = "United States of America",
  "Venezuela" = "Venezuela (Bolivarian Republic of)", "Vietnam" = "Viet Nam")
pc <- v20[!duplicated(v20$iso3), c("country", "iso3", "fertpolicy", "abortion_grounds",
                                   "abortion_grounds_unknown", "fpsupport")]
pc$un_name <- ifelse(pc$country %in% names(crosswalk), crosswalk[pc$country], pc$country)
cc <- merge(pc, un, by = "un_name", all.x = TRUE, sort = FALSE)
cc <- cc[order(cc$country), ]
not_in_wb <- cc$country[is.na(cc$m49)]
say("Panel countries not in the workbook: ", paste(not_in_wb, collapse = ", "))

# static within country?
static <- vapply(c("fertpolicy", "abortion_grounds", "abortion_grounds_unknown", "fpsupport"),
  function(v) sum(tapply(v20[[v]], v20$iso3, function(x) length(unique(x)) > 1)), numeric(1))
say("Countries whose UN value changes across years (should be 0): ",
    paste(names(static), static, sep = " ", collapse = "; "))

g <- paste0("q2_34_", letters[1:9])
cc$responded <- !is.na(cc$q2_1) & cc$q2_1 != EMDASH
cc$n_yes  <- rowSums(cc[, g] == "Yes", na.rm = TRUE)
cc$n_dots <- rowSums(cc[, g] == "..", na.rm = TRUE)
cc$n_varies <- rowSums(cc[, g] == "Varies by Jurisdiction", na.rm = TRUE)
blank <- function(x) ifelse(is.na(x) | x %in% c(EMDASH, ".."), NA, x)
cc$chk_fertpolicy <- blank(cc$q2_1)
cc$chk_abortion_grounds <- ifelse(cc$responded & cc$n_dots < 9, cc$n_yes, NA)
cc$chk_abortion_grounds_unknown <- ifelse(cc$responded, cc$n_dots, NA)
cc$chk_fpsupport <- with(cc, ifelse(!responded | q2_25_a == "..", NA,
  ifelse(q2_25_a == "Yes", "Direct support",
  ifelse(q2_25_b == "Yes" | q2_25_c == "Yes", "Indirect support",
  ifelse(q2_25_b == "No" & q2_25_c == "No", "No support", NA)))))
same <- function(a, b) (is.na(a) & is.na(b)) | (!is.na(a) & !is.na(b) & a == b)
for (v in c("fertpolicy", "abortion_grounds", "abortion_grounds_unknown", "fpsupport")) {
  k <- same(as.character(cc[[v]]), as.character(cc[[paste0("chk_", v)]]))
  say(v, ": Version20 equals the value rebuilt from the workbook in ", sum(k), " of ", nrow(cc), " countries")
}
say("Coding Nishant used for fpsupport (reproduced above): Direct = Q2.25.a Yes; Indirect = Q2.25.a No and",
    " Q2.25.b or Q2.25.c Yes; No support = all three No; '..' in Q2.25.a = missing.")
only_c <- with(cc, responded & q2_25_a == "No" & q2_25_b == "No" & q2_25_c == "Yes")
say("Countries coded Indirect only because the government PERMITS non-governmental provision",
    " without financial support (Q2.25.c): ", paste(cc$country[only_c], collapse = ", "))
say("abortion_grounds counts 'Yes' only: '..' and 'Varies by Jurisdiction' count as not permitted.",
    " Countries with some '..': ", sum(cc$n_dots > 0 & cc$n_dots < 9, na.rm = TRUE),
    "; with 'Varies by Jurisdiction': ", paste(cc$country[cc$n_varies > 0], collapse = ", "))
cov <- table(ifelse(cc$country %in% not_in_wb, "not in workbook",
             ifelse(cc$responded, "answered 2019 Inquiry", "in workbook, did not answer")))
say("Panel countries: ", paste(names(cov), cov, sep = " = ", collapse = "; "))
say("Panel countries with all three Lawson variables (fertpolicy, abortion_grounds, fpsupport): ",
    sum(!is.na(cc$fertpolicy) & !is.na(cc$abortion_grounds) & !is.na(cc$fpsupport)))
write.csv(cc[, c("country", "iso3", "un_name", "m49", "responded", "fertpolicy", "chk_fertpolicy",
                 "abortion_grounds", "chk_abortion_grounds", "abortion_grounds_unknown",
                 "chk_abortion_grounds_unknown", "n_varies", "fpsupport", "chk_fpsupport",
                 "q2_25_a", "q2_25_b", "q2_25_c", "q2_34_0", g)],
          file.path(out, "C_un2019_by_country.csv"), row.names = FALSE, na = "")

# -----------------------------------------------------------------------------
# E  The same variables from the WPP 2015 database (built before D, used in D)
# -----------------------------------------------------------------------------
say("")
say("== E  UN World Population Policies 2015 database (comparison)")
x15 <- as.data.frame(suppressMessages(read_excel(WPP15_FILE, sheet = 1, col_names = FALSE, col_types = "text")))
hdr15 <- unlist(x15[2, ])
c15 <- function(lab) which(trimws(hdr15) == lab)[1]
w15 <- x15[!is.na(suppressWarnings(as.numeric(x15[[2]]))), ]
w15 <- data.frame(un15_name = trimws(w15[[1]]), m49 = w15[[2]],
                  fertpolicy15 = w15[[c15("Policy on fertility level")]],
                  fpsupport15  = w15[[c15("Government support for family planning")]],
                  grounds15_raw = w15[[c15("Legal grounds on which abortion is permitted")]],
                  stringsAsFactors = FALSE)
# 2015 grounds are listed as codes 1-7 (see the UN "Definitions of Policy
# Variables"); the count is the number of codes, "Not permitted" = 0
w15$abortion_grounds15 <- ifelse(is.na(w15$grounds15_raw), NA,
  ifelse(w15$grounds15_raw == "Not permitted", 0,
         lengths(strsplit(gsub("[^0-9,]", "", w15$grounds15_raw), ","))))
say("Countries in the 2015 database: ", nrow(w15),
    "; fertility policy categories: ", paste(names(table(w15$fertpolicy15)), table(w15$fertpolicy15),
                                             sep = " ", collapse = "; "))
cc <- merge(cc, w15, by = "m49", all.x = TRUE, sort = FALSE)
# Hong Kong and Taiwan are in neither file; match the rest of 2015 by code
say("Panel countries with all three variables in the 2015 database: ",
    sum(!is.na(cc$fertpolicy15) & !is.na(cc$fpsupport15) & !is.na(cc$abortion_grounds15)), " of ", nrow(cc))
both <- cc$responded & !is.na(cc$fertpolicy15)
map15 <- c("Lower" = "Lower", "Raise" = "Raise", "Maintain" = "Maintain at Current Levels",
           "No intervention" = "No Official Policy", "No official policy" = "No Official Policy")
say("Where both vintages have data (", sum(both), " countries): same fertility policy in ",
    sum(map15[cc$fertpolicy15[both]] == cc$fertpolicy[both], na.rm = TRUE),
    ", same family planning support in ", sum(cc$fpsupport15[both] == cc$fpsupport[both], na.rm = TRUE))
write.csv(cc[order(cc$country), c("country", "iso3", "responded", "fertpolicy", "fertpolicy15",
                                  "abortion_grounds", "abortion_grounds15", "grounds15_raw",
                                  "fpsupport", "fpsupport15")],
          file.path(out, "E_un2019_vs_un2015_by_country.csv"), row.names = FALSE, na = "")

# -----------------------------------------------------------------------------
# D  Coverage of liberalization episodes and of Lawson's Table 2
# -----------------------------------------------------------------------------
say("")
say("== D  Coverage of liberalizers")
EFW <- "ECONOMIC FREEDOM ALL AREAS Panel Data Set"
p <- v20[order(v20$iso3, v20$year), c("country", "iso3", "year", EFW, "emp", "pop", "rgdpe", "hc")]
prev <- function(x) c(NA, head(x, -1))
same_c <- c(FALSE, head(p$iso3, -1) == p$iso3[-1])
p$dEFW <- ifelse(same_c & p$year - prev(p$year) == 5, p[[EFW]] - prev(p[[EFW]]), NA)
p$emp_tm5 <- ifelse(same_c & p$year - prev(p$year) == 5, prev(p$emp), NA)
p$hc_tm5  <- ifelse(same_c & p$year - prev(p$year) == 5, prev(p$hc), NA)
lib <- p[!is.na(p$dEFW) & p$dEFW > 1 & p$year <= 2020, ]
lib <- merge(lib, cc[, c("iso3", "fertpolicy", "abortion_grounds", "fpsupport",
                         "fertpolicy15", "abortion_grounds15", "fpsupport15")], by = "iso3", all.x = TRUE)
lib$un2019_all3 <- !is.na(lib$fertpolicy) & !is.na(lib$abortion_grounds) & !is.na(lib$fpsupport)
lib$un2015_all3 <- !is.na(lib$fertpolicy15) & !is.na(lib$abortion_grounds15) & !is.na(lib$fpsupport15)
lib$pwt_tm5 <- !is.na(lib$emp_tm5) & !is.na(lib$hc_tm5)
lib <- lib[order(lib$year, lib$country), ]
say("Raw liberalization episodes (EFW Panel Dataset change > 1 over t-5..t, end year <= 2020, before",
    " any adjacency or first-episode rule): ", nrow(lib), " in ", length(unique(lib$iso3)), " countries")
say("  with all three UN 2019 variables: ", sum(lib$un2019_all3),
    "; with all three UN 2015 variables: ", sum(lib$un2015_all3),
    "; with emp and hc at t-5: ", sum(lib$pwt_tm5))
write.csv(lib[, c("country", "iso3", "year", "dEFW", "pwt_tm5", "un2019_all3", "un2015_all3",
                  "fertpolicy", "abortion_grounds", "fpsupport", "fertpolicy15", "abortion_grounds15", "fpsupport15")],
          file.path(out, "D_liberalizer_coverage.csv"), row.names = FALSE, na = "")

# Lawson Table 2 (p. 17): 47 rows, 46 countries (Portugal twice)
lawson_t2 <- c("Chile", "Portugal", "Indonesia", "Jamaica", "Kuwait", "Mauritius", "Togo", "Turkey",
  "Bolivia", "Brazil", "Costa Rica", "France", "Ghana", "Nicaragua", "El Salvador", "Uganda", "Jordan",
  "Mexico", "New Zealand", "Peru", "Dominican Republic", "Egypt", "Hungary", "Ireland", "Israel",
  "Philippines", "Poland", "Portugal", "Russia", "Sri Lanka", "Tanzania", "Trinidad and Tobago", "Zambia",
  "Albania", "Croatia", "Estonia", "Iran", "Latvia", "Lithuania", "Mali", "Madagascar", "Nigeria",
  "Romania", "Rwanda", "Senegal", "Ukraine", "Bulgaria")
lt <- cc[cc$country %in% unique(lawson_t2), ]
say("Lawson Table 2 countries found in the panel: ", nrow(lt), " of ", length(unique(lawson_t2)))
say("  with all three UN 2019 variables: ",
    sum(!is.na(lt$fertpolicy) & !is.na(lt$abortion_grounds) & !is.na(lt$fpsupport)),
    "; with all three UN 2015 variables: ",
    sum(!is.na(lt$fertpolicy15) & !is.na(lt$abortion_grounds15) & !is.na(lt$fpsupport15)))
say("  without UN 2019 data: ", paste(lt$country[is.na(lt$fertpolicy) | is.na(lt$abortion_grounds) |
                                                 is.na(lt$fpsupport)], collapse = ", "))

# Lawson Table 1 shares of the fertility-policy categories vs. both vintages
# (across panel country-years 1980-2015, her sample is 1979-2019; indicative only)
s <- merge(v20[v20$year >= 1980 & v20$year <= 2015, c("iso3", "year")],
           cc[, c("iso3", "fertpolicy", "fertpolicy15")], by = "iso3")
sh <- function(x) round(100 * prop.table(table(x)), 1)
say("Fertility-policy shares, panel country-years 1980-2015 with data (percent):")
say("  2019 workbook: ", paste(names(sh(s$fertpolicy)), sh(s$fertpolicy), sep = " ", collapse = "; "))
say("  2015 database: ", paste(names(sh(s$fertpolicy15)), sh(s$fertpolicy15), sep = " ", collapse = "; "))
say("  Lawson Table 1: raise 22.9; maintain 13.1; lower 40.6; no intervention 22.5")

writeLines(log_lines, file.path(out, "validation_log.txt"))
say("")
say("Wrote: ", paste(list.files(out), collapse = ", "))
