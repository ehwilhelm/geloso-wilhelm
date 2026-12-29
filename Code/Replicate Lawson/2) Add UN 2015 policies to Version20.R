# =============================================================================
# Code/Replicate Lawson/2) Add UN 2015 policies to Version20.R    29 Dec 2026
#
# Eric (29 Dec 2026): the UN World Population Policies 2015 database is the
# right source for Lawson's three policy covariates (p. 5); the 2019 columns
# in Version20 stay for robustness. This script adds the 2015 variables to a
# COPY of Version20, coded as at the bottom of Lawson's Table 1 (p. 16).
#
# Input (read-only):  Datawork~Nishant/Version20.csv
#                     Source data/undesa_pd_2015_population_policies_fertility_fp_rh_dataset.xls
# Output:             Data/Version20_UN2015.csv  (Version20 + the columns below)
#
# Columns added (static within country, merged by country):
#   fertpol15            policy on the fertility level: Raise, Maintain, Lower,
#                        No intervention. The 2015 file also has "No official
#                        policy" (12 countries, e.g. Brazil, Ireland); Lawson's
#                        Table 1 has only the four categories, so it is merged
#                        into "No intervention" (Lawson's dummies sum to 0.991).
#   fert_raise, fert_maintain, fert_lower, fert_nointervention   0/1 dummies
#   fertpol15_raw        the 2015 label before merging
#   abortion15           number of legal grounds on which abortion is
#                        permitted (count of the listed codes 1-7;
#                        "Not permitted" = 0)
#   fpsupport15          government support for family planning: Direct
#                        support, Indirect support, No support (the only
#                        "Not permitted" country is the Holy See, not in the
#                        panel)
#   fp_direct, fp_indirect, fp_nosupport                         0/1 dummies
# Hong Kong and Taiwan are not in the UN file and stay missing.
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
root <- find_root()
here <- file.path(root, "Code", "Replicate Lawson")
dir.create(file.path(here, "Data"), showWarnings = FALSE)

# Read as text so every Version20 value is written back exactly as it is
# (write.csv would round numbers to 15 significant digits)
v20 <- read.csv(file.path(root, "Datawork~Nishant", "Version20.csv"),
                check.names = FALSE, colClasses = "character", na.strings = character(0))

x <- as.data.frame(suppressMessages(read_excel(
  file.path(here, "Source data", "undesa_pd_2015_population_policies_fertility_fp_rh_dataset.xls"),
  sheet = 1, col_names = FALSE, col_types = "text")))
hdr <- trimws(unlist(x[2, ]))
col <- function(lab) which(hdr == lab)[1]
x <- x[!is.na(suppressWarnings(as.numeric(x[[2]]))), ]          # country rows only
un <- data.frame(un_name       = trimws(x[[1]]),
                 fertpol15_raw = trimws(x[[col("Policy on fertility level")]]),
                 fpsupport15   = trimws(x[[col("Government support for family planning")]]),
                 grounds_raw   = trimws(x[[col("Legal grounds on which abortion is permitted")]]),
                 stringsAsFactors = FALSE)
stopifnot(nrow(un) == 197)

# panel name -> name in the 2015 file (only names that differ)
crosswalk <- c(
  "Bolivia" = "Bolivia (Plurinational State of)", "Brunei" = "Brunei Darussalam",
  "Congo, Dem. Rep." = "Democratic Republic of the Congo", "Congo, Rep." = "Congo",
  "Cote d'Ivoire" = "C\u00f4te d'Ivoire", "Eswatini" = "Swaziland",
  "Iran" = "Iran (Islamic Republic of)", "Laos" = "Lao People's Democratic Republic",
  "Moldova" = "Republic of Moldova", "North Macedonia" = "The former Yugoslav Rep. of Macedonia",
  "Russia" = "Russian Federation", "South Korea" = "Republic of Korea",
  "Syria" = "Syrian Arab Republic", "Tanzania" = "United Republic of Tanzania",
  "United States" = "United States of America",
  "Venezuela" = "Venezuela (Bolivarian Republic of)", "Vietnam" = "Viet Nam")
countries <- data.frame(country = unique(v20$country), stringsAsFactors = FALSE)
countries$un_name <- ifelse(countries$country %in% names(crosswalk),
                            crosswalk[countries$country], countries$country)
countries <- merge(countries, un, by = "un_name", all.x = TRUE)
unmatched <- countries$country[is.na(countries$fertpol15_raw)]
cat("Panel countries not in the 2015 file:", paste(unmatched, collapse = ", "), "\n")
stopifnot(setequal(unmatched, c("Hong Kong", "Taiwan")))

countries$fertpol15 <- ifelse(countries$fertpol15_raw %in% c("No intervention", "No official policy"),
                              "No intervention", countries$fertpol15_raw)
stopifnot(all(countries$fertpol15 %in% c("Raise", "Maintain", "Lower", "No intervention", NA)))
countries$fert_raise          <- as.integer(countries$fertpol15 == "Raise")
countries$fert_maintain       <- as.integer(countries$fertpol15 == "Maintain")
countries$fert_lower          <- as.integer(countries$fertpol15 == "Lower")
countries$fert_nointervention <- as.integer(countries$fertpol15 == "No intervention")

countries$abortion15 <- ifelse(is.na(countries$grounds_raw), NA,
  ifelse(countries$grounds_raw == "Not permitted", 0,
         lengths(strsplit(gsub("[^0-9,]", "", countries$grounds_raw), ","))))
stopifnot(all(countries$abortion15 %in% c(0:7, NA)))

stopifnot(all(countries$fpsupport15 %in% c("Direct support", "Indirect support", "No support", NA)))
countries$fp_direct    <- as.integer(countries$fpsupport15 == "Direct support")
countries$fp_indirect  <- as.integer(countries$fpsupport15 == "Indirect support")
countries$fp_nosupport <- as.integer(countries$fpsupport15 == "No support")

add <- c("fertpol15", "fert_raise", "fert_maintain", "fert_lower", "fert_nointervention",
         "fertpol15_raw", "abortion15", "fpsupport15", "fp_direct", "fp_indirect", "fp_nosupport")
idx <- match(v20$country, countries$country)
stopifnot(!anyNA(idx))
out <- v20
for (a in add) out[[a]] <- ifelse(is.na(countries[[a]][idx]), "", as.character(countries[[a]][idx]))

# write.csv quotes text fields; numbers in Version20 are unquoted, so quote only the added labels
write.csv(out, file.path(here, "Data", "Version20_UN2015.csv"), row.names = FALSE, na = "",
          quote = which(names(out) %in% c("country", "fertpol15", "fertpol15_raw", "fpsupport15")))
cat("Wrote Data/Version20_UN2015.csv:", nrow(out), "rows,", ncol(out), "columns\n")
cs <- countries[!is.na(countries$fertpol15), ]
cat("Countries with 2015 data:", nrow(cs), "\n")
print(table(cs$fertpol15)); print(table(cs$fpsupport15)); print(table(cs$abortion15))
