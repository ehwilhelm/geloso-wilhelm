# =============================================================================
# Code/Replicate Lawson/3) Replicate Lawson Table 8.R          29 Dec 2026
#
# Goal (Eric, 29 Dec 2026): replicate the "Infant Mortality Rate (5 yrs)"
# column of Lawson (working paper, Table 8, p. 20) with the IGME 2025 point
# estimates in our panel. Liberalizers only. The IGME interval width is left
# out for now. Plan and results: "Replicate Lawson Plan.md" (this folder).
#
# Lawson's design (paper pp. 5-7, Table 2; she follows Grier and Grier 2021):
#   Treatment  an EFW increase of 1 point or more over 5 years that is
#              sustained (Grier and Grier 2021, as stated in Grier 2025: the
#              score must not fall by more than 0.20 in the next 5 years).
#              Countries with more than one jump: the first jump only.
#   Outcome    infant mortality (deaths per 1,000 live births) 5 years
#              after the end of the jump.
#   Matching   on GDP per capita, population, human capital, employment
#              (PWT), lagged EFW, and three UN World Population Policies
#              variables: policy on fertility (raise / maintain / lower /
#              no intervention), number of grounds on which abortion is
#              permitted, government support for family planning (direct /
#              indirect / none).
#   Methods    PSM nearest 1, 2 and 3 neighbours; Mahalanobis distance
#              nearest 1, 2 and 3 neighbours; chi-squared covariate balance
#              test (Stata pstest) for the PSM rows.
#
# Our version on the 5-year panel (choices are settings below):
#   - Window t-5..t on the 5-year grid; jump = EFW(t) - EFW(t-5) >= 1;
#     sustained = EFW(t+5) - EFW(t) >= -0.20; outcome = IMR at t+5;
#     covariates at t-5 (the panel's last observation before the jump;
#     Lawson's annual data lag them one year). Windows start in 1975 or
#     later (Lawson's data cover 1979-2019; her first jumps are 1975-80),
#     so t runs 1980-2015 and the outcome 1985-2020.
#   - EFW index: the EFW Panel Dataset (project default since 24 Nov 2026).
#   - GDP per capita = rgdpe / pop, in levels like Lawson's Table 1;
#     population and employment in millions.
#   - Policy variables from the UN 2015 database (Eric, 29 Dec), as dummies
#     (reference: no intervention; no support) and the abortion count.
#   - Controls: windows with an EFW change below 1 point, from countries that
#     never jump or from treated countries before their first jump. Windows
#     with any jump (sustained or not) and windows after a country's first
#     sustained jump are not used as controls.
#   - PSM: logit propensity score, matching with replacement, common support,
#     no caliper. Mahalanobis: Matching::Match(Weight = 2), with replacement,
#     no bias adjustment. Standard errors: Abadie-Imbens (Matching package).
#
# Runs (one table each):
#   A  headline: our sustained first jumps, UN 2015 policies
#   B  Lawson's own treated list (her Table 2) on our data, UN 2015 policies
#   C  robustness: as A with the UN 2019 policy variables from Version20
#   D  as A, matching only on what p. 7 says the propensity score uses
#      (lagged EFW, GDP per capita, human capital)
#   E  as B, with the p. 7 covariates only
#
# Inputs:  Code/Replicate Lawson/Data/Version20_UN2015.csv (built by
#          "2) Add UN 2015 policies to Version20.R" from Version20.csv)
# Outputs: Code/Replicate Lawson/Results/
# Packages: Matching (as in "3) Revised Analysis (draft).R").
# =============================================================================

suppressPackageStartupMessages(library(Matching))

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
res_dir <- file.path(here, "Results")
dir.create(res_dir, showWarnings = FALSE)

# -----------------------------------------------------------------------------
# Settings (override with Sys.setenv before sourcing, or edit here)
# -----------------------------------------------------------------------------
EFW_INDEX    <- Sys.getenv("EFW_INDEX", "panel")        # "panel" or "ratings"
JUMP_CUT     <- 1                                       # EFW points over 5 years
STRICT       <- as.logical(Sys.getenv("STRICT", "FALSE")) # FALSE: >= 1 (Lawson); TRUE: > 1
SUSTAIN_TOL  <- as.numeric(Sys.getenv("SUSTAIN_TOL", "0.20")) # max fall over t..t+5
FIRST_START  <- as.integer(Sys.getenv("FIRST_START", "1975")) # earliest window start
LAST_OUTCOME <- 2020L                                   # headline panel ends 2020
COV_AT       <- Sys.getenv("COV_AT", "t-5")             # "t-5" (pre-jump) or "t"
PS_LINK      <- Sys.getenv("PS_LINK", "logit")          # psmatch2 default is probit
MAH_BIASADJ  <- FALSE
set.seed(20261229)                                      # Match() breaks no ties at random; kept for safety

efw_var <- if (EFW_INDEX == "panel") "ECONOMIC FREEDOM ALL AREAS Panel Data Set" else
  "ECONOMIC FREEDOM ALL AREAS"

log_lines <- character(0)
say <- function(...) { s <- paste0(...); cat(s, "\n"); log_lines <<- c(log_lines, s) }

# -----------------------------------------------------------------------------
# Part 1: Panel, windows, treatment
# -----------------------------------------------------------------------------
d <- read.csv(file.path(here, "Data", "Version20_UN2015.csv"), check.names = FALSE,
              stringsAsFactors = FALSE, na.strings = c("NA", ""))
d <- d[order(d$iso3, d$year), ]
d$efw   <- d[[efw_var]]
d$gdppc_l <- d$rgdpe / d$pop                      # GDP per capita (PWT), level

# previous and next 5-year rows within country
same_prev <- c(FALSE, head(d$iso3, -1) == d$iso3[-1]) & c(NA, diff(d$year)) == 5
same_next <- c(head(d$iso3, -1) == d$iso3[-1], FALSE) & c(diff(d$year), NA) == 5
same_prev[is.na(same_prev)] <- FALSE; same_next[is.na(same_next)] <- FALSE
lagv  <- function(x) ifelse(same_prev, c(NA, head(x, -1)), NA)
leadv <- function(x) ifelse(same_next, c(x[-1], NA), NA)

d$dEFW     <- d$efw - lagv(d$efw)
d$dEFW_next <- leadv(d$efw) - d$efw
d$IM_post  <- leadv(d$infantmortality)            # outcome: IMR at t+5
d$in_window <- same_prev & (d$year - 5) >= FIRST_START & (d$year + 5) <= LAST_OUTCOME

d$jump <- if (STRICT) d$dEFW > JUMP_CUT else d$dEFW >= JUMP_CUT
d$jump[is.na(d$jump)] <- FALSE
d$sustained <- d$jump & !is.na(d$dEFW_next) & d$dEFW_next >= -SUSTAIN_TOL

first_t <- tapply(ifelse(d$sustained & d$in_window, d$year, NA), d$iso3,
                  function(x) if (all(is.na(x))) NA else min(x, na.rm = TRUE))
d$first_t <- as.vector(first_t[d$iso3])

# Covariates: at t-5 (default) or t. Policy variables are static.
cov_src <- c(efw = "efw", gdppc = "gdppc_l", pop = "pop", hc = "hc", emp = "emp")
for (v in names(cov_src))
  d[[paste0("x_", v)]] <- if (COV_AT == "t-5") lagv(d[[cov_src[[v]]]]) else d[[cov_src[[v]]]]

policy_sets <- list(
  un2015 = c("fert_raise", "fert_maintain", "fert_lower", "abortion15", "fp_direct", "fp_indirect"),
  un2019 = c("p19_raise", "p19_maintain", "p19_lower", "abortion_grounds", "p19_direct", "p19_indirect"))
# 2019 columns as dummies (reference: No Official Policy; No support)
d$p19_raise    <- as.integer(d$fertpolicy == "Raise")
d$p19_maintain <- as.integer(d$fertpolicy == "Maintain at Current Levels")
d$p19_lower    <- as.integer(d$fertpolicy == "Lower")
d$p19_direct   <- as.integer(d$fpsupport == "Direct support")
d$p19_indirect <- as.integer(d$fpsupport == "Indirect support")
base_cov <- paste0("x_", names(cov_src))
cov_label <- c(x_efw = "EFW (t-5)", x_gdppc = "GDP per capita (t-5)", x_pop = "Population (t-5)",
               x_hc = "Human capital (t-5)", x_emp = "Employment (t-5)",
               fert_raise = "Fertility policy: raise", fert_maintain = "Fertility policy: maintain",
               fert_lower = "Fertility policy: lower", abortion15 = "Abortion grounds (0-7)",
               fp_direct = "FP support: direct", fp_indirect = "FP support: indirect",
               p19_raise = "Fertility policy 2019: raise", p19_maintain = "Fertility policy 2019: maintain",
               p19_lower = "Fertility policy 2019: lower", abortion_grounds = "Abortion grounds 2019 (0-9)",
               p19_direct = "FP support 2019: direct", p19_indirect = "FP support 2019: indirect")
if (COV_AT == "t") cov_label[base_cov] <- sub("(t-5)", "(t)", cov_label[base_cov], fixed = TRUE)

# Lawson Table 2 (p. 17), mapped to the end year of our 5-year window.
# Bulgaria 2001-2005 -> 2000-2005. Portugal appears twice; with her
# first-jump rule only 1975-80 is used.
lawson_t2 <- data.frame(country = c(
  "Chile", "Portugal", "Indonesia", "Jamaica", "Kuwait", "Mauritius", "Togo", "Turkey",
  "Bolivia", "Brazil", "Costa Rica", "France", "Ghana", "Nicaragua", "El Salvador", "Uganda",
  "Jordan", "Mexico", "New Zealand", "Peru", "Dominican Republic", "Egypt", "Hungary", "Ireland",
  "Israel", "Philippines", "Poland", "Portugal", "Russia", "Sri Lanka", "Tanzania",
  "Trinidad and Tobago", "Zambia", "Albania", "Croatia", "Estonia", "Iran", "Latvia", "Lithuania",
  "Mali", "Madagascar", "Nigeria", "Romania", "Rwanda", "Senegal", "Ukraine", "Bulgaria"),
  t = c(1980, 1980, 1985, 1985, 1985, 1985, 1985, 1985, 1990, 1990, 1990, 1990, 1990, 1995, 1995,
        1995, 2000, 1990, 1990, 1990, 1995, 1995, 1995, 1995, 1995, 1995, 1995, 1995, 1995, 1995,
        1995, 1995, 1995, 2000, 2000, 2000, 2000, 2000, 2000, 2000, 2000, 2000, 2000, 2000, 2000,
        2000, 2005),
  jump = c(1.77, 1.82, 1.04, 1.11, 1.92, 1.48, 1.28, 1.06, 2.11, 1.01, 1.65, 1.01, 1.79, 3.13, 2.73,
           2.37, 1.01, 1.59, 1.57, 1.40, 1.62, 1.41, 1.28, 1.19, 1.43, 1.25, 1.76, 1.20, 1.20, 1.21,
           1.45, 1.67, 1.66, 1.31, 1.40, 1.57, 1.70, 1.42, 1.25, 1.28, 1.35, 1.49, 1.64, 1.65, 1.38,
           1.53, 1.44), stringsAsFactors = FALSE)
stopifnot(all(lawson_t2$country %in% d$country))
lawson_first <- tapply(lawson_t2$t, lawson_t2$country, min)
d$lawson_first <- as.vector(lawson_first[d$country])

# Treatment and control flags for the two treated sets
d$D_ours   <- ifelse(d$in_window & !is.na(d$first_t) & d$year == d$first_t, 1L,
              ifelse(d$in_window & !d$jump & (is.na(d$first_t) | d$year < d$first_t), 0L, NA))
d$D_lawson <- ifelse(d$in_window & !is.na(d$lawson_first) & d$year == d$lawson_first, 1L,
              ifelse(d$in_window & !d$jump & is.na(d$lawson_first), 0L,
              ifelse(d$in_window & !d$jump & d$year < d$lawson_first, 0L, NA)))

say("Replicate Lawson Table 8, IMR (5 yrs). Settings: EFW index = ", EFW_INDEX,
    "; jump ", if (STRICT) "> " else ">= ", JUMP_CUT, "; sustained if the next 5-year change >= -",
    SUSTAIN_TOL, "; windows ", FIRST_START, "-", FIRST_START + 5, " to ", LAST_OUTCOME - 10, "-",
    LAST_OUTCOME - 5, "; covariates at ", COV_AT, "; PS link ", PS_LINK)
w <- d[d$in_window, ]
say("Windows in range: ", nrow(w), "; jumps (>= 1): ", sum(w$jump), "; sustained: ", sum(w$sustained),
    "; first sustained jump per country: ", sum(w$D_ours %in% 1))

# Episode list, ours vs Lawson's
ep_ours <- w[w$D_ours %in% 1, c("country", "year", "dEFW", "dEFW_next")]
ep_ours$in_lawson_same_window <- paste(ep_ours$country, ep_ours$year) %in% paste(lawson_t2$country, lawson_t2$t)
ep_ours$lawson_country <- ep_ours$country %in% lawson_t2$country
lt <- lawson_t2
lt$our_change <- d$dEFW[match(paste(lt$country, lt$t), paste(d$country, d$year))]
lt$our_next   <- d$dEFW_next[match(paste(lt$country, lt$t), paste(d$country, d$year))]
lt$ours_first_sustained <- paste(lt$country, lt$t) %in% paste(ep_ours$country, ep_ours$year)
write.csv(transform(ep_ours, period = paste0(year - 5, "-", year), dEFW = round(dEFW, 2),
                    dEFW_next = round(dEFW_next, 2))[, c("country", "period", "dEFW", "dEFW_next",
                    "in_lawson_same_window", "lawson_country")],
          file.path(res_dir, "T1_our_treated_episodes.csv"), row.names = FALSE)
write.csv(transform(lt, period = paste0(t - 5, "-", t), our_change = round(our_change, 2),
                    our_next = round(our_next, 2))[, c("country", "period", "jump", "our_change",
                    "our_next", "ours_first_sustained")],
          file.path(res_dir, "T1b_lawson_table2_on_our_data.csv"), row.names = FALSE)
say("Our first sustained jumps that are also in Lawson's Table 2 (same window): ",
    sum(ep_ours$in_lawson_same_window), " of ", nrow(ep_ours),
    "; Lawson's 47 Table 2 rows with a change >= 1 in our data: ", sum(lt$our_change >= 1, na.rm = TRUE),
    "; no EFW change in our data: ", sum(is.na(lt$our_change)))

# -----------------------------------------------------------------------------
# Part 2: Estimators
# -----------------------------------------------------------------------------
ps_model <- function(df, covars) {
  glm(as.formula(paste("D ~", paste(covars, collapse = " + "))), data = df,
      family = binomial(link = PS_LINK))
}

match_psm <- function(df, ps, M) {
  m <- Match(Y = df$IM_post, Tr = df$D, X = ps, M = M, estimand = "ATT",
             replace = TRUE, CommonSupport = TRUE)
  # CommonSupport trims df; keep the map from Match()'s rows to rows of df
  tr <- df$D == 1
  lo <- max(min(ps[tr]), min(ps[!tr])); hi <- min(max(ps[tr]), max(ps[!tr]))
  m$rows <- which(ps >= lo - 1e-05 & ps <= hi + 1e-05)
  stopifnot(length(m$rows) == m$orig.nobs)
  m
}
match_mah <- function(df, covars, M) {
  m <- Match(Y = df$IM_post, Tr = df$D, X = as.matrix(df[, covars]), M = M, estimand = "ATT",
             Weight = 2, replace = TRUE, BiasAdjust = MAH_BIASADJ)
  m$rows <- seq_len(nrow(df))
  m
}

# Matched-sample weights: treated 1, controls the sum of their match weights
w_from_match <- function(n, m) {
  w <- numeric(n)
  w[unique(m$rows[m$index.treated])] <- 1
  wc <- tapply(m$weights, m$rows[m$index.control], sum)
  w[as.integer(names(wc))] <- w[as.integer(names(wc))] + wc
  w
}

# Chi-squared balance test as in Stata's pstest (copied from
# "3) Revised Analysis (draft).R", Part 9b): the propensity-score logit is
# re-estimated on the matched sample (treated weight 1, controls their match
# weights); LR chi2 (df = number of covariates) that all coefficients are 0.
wmean <- function(x, w) sum(w * x) / sum(w)
pstest_lr <- function(D, X, w) {
  keep <- w > 0
  fit <- suppressWarnings(glm.fit(cbind(1, X[keep, , drop = FALSE]), D[keep],
                                  weights = w[keep], family = binomial()))
  p  <- pmin(pmax(fit$fitted.values, 1e-12), 1 - 1e-12)
  p0 <- wmean(D[keep], w[keep])
  ll1 <- sum(w[keep] * (D[keep] * log(p) + (1 - D[keep]) * log(1 - p)))
  ll0 <- sum(w[keep] * (D[keep] * log(p0) + (1 - D[keep]) * log(1 - p0)))
  lr <- 2 * (ll1 - ll0)
  c(chi2 = lr, p = pchisq(lr, ncol(X), lower.tail = FALSE))
}
std_bias <- function(X, D, w) {
  tr <- D == 1
  sd_pool <- sqrt((apply(X[tr, , drop = FALSE], 2, var) + apply(X[!tr, , drop = FALSE], 2, var)) / 2)
  100 * (apply(X, 2, wmean, w = w * tr) - apply(X, 2, wmean, w = w * !tr)) / sd_pool
}
stars <- function(p) ifelse(is.na(p), "", ifelse(p < 0.001, "***", ifelse(p < 0.01, "**", ifelse(p < 0.05, "*", ""))))

# covset "p5": the full list on Lawson p. 5 (plus lagged EFW, p. 7);
# covset "p7": only what p. 7 says the propensity score uses (income,
# human capital, lagged EFW)
run <- function(label, treat_col, policy, covset = "p5") {
  covars <- if (covset == "p7") c("x_efw", "x_gdppc", "x_hc") else c(base_cov, policy_sets[[policy]])
  df <- d[!is.na(d[[treat_col]]), ]
  df$D <- as.numeric(df[[treat_col]])
  ok <- complete.cases(df[, c("IM_post", covars)])
  dropped_tr <- df$country[df$D == 1 & !ok]
  df <- df[ok, ]
  # drop covariates that do not vary in the sample (Mahalanobis needs a full-rank matrix)
  covars <- covars[vapply(covars, function(v) length(unique(df[[v]])) > 1, logical(1))]
  X <- as.matrix(df[, covars]); D <- df$D
  fit <- ps_model(df, covars)
  ps <- suppressWarnings(fitted(fit))
  say("")
  say("== Run ", label, ": treated ", sum(D == 1), ", control windows ", sum(D == 0),
      " (", length(unique(df$iso3[D == 0])), " countries); treated dropped for missing data: ",
      if (length(dropped_tr)) paste(dropped_tr, collapse = ", ") else "none")
  before <- pstest_lr(D, X, rep(1, nrow(df)))
  say("   Balance before matching: chi2(", length(covars), ") = ", round(before[["chi2"]], 1),
      ", p = ", signif(before[["p"]], 3))
  out <- list(); bal <- list()
  for (M in 1:3) {
    for (meth in c("PSM", "Mahalanobis")) {
      m <- if (meth == "PSM") match_psm(df, ps, M) else match_mah(df, covars, M)
      est <- as.numeric(m$est); se <- as.numeric(m$se); p <- 2 * pnorm(-abs(est / se))
      wts <- w_from_match(nrow(df), m)
      lr <- pstest_lr(D, X, wts)
      name <- paste0(if (meth == "PSM") "Propensity Score" else "Mahalanobis Distance",
                     ": ", c("Nearest Neighbor", "Nearest 2 Neighbors", "Nearest 3 Neighbors")[M])
      out[[length(out) + 1]] <- data.frame(run = label, method = name, att = est, se = se, p = p,
        stars = stars(p), chi2 = lr[["chi2"]], chi2_p = lr[["p"]],
        n_treated = length(unique(m$rows[m$index.treated])),
        n_controls_used = length(unique(m$rows[m$index.control])), stringsAsFactors = FALSE)
      bal[[length(bal) + 1]] <- data.frame(run = label, method = name, covariate = cov_label[covars],
        mean_treated = apply(X, 2, wmean, w = wts * (D == 1)),
        mean_matched_controls = apply(X, 2, wmean, w = wts * (D == 0)),
        std_bias_pct = std_bias(X, D, wts), row.names = NULL)
    }
  }
  bal[[length(bal) + 1]] <- data.frame(run = label, method = "Unmatched", covariate = cov_label[covars],
    mean_treated = colMeans(X[D == 1, , drop = FALSE]), mean_matched_controls = colMeans(X[D == 0, , drop = FALSE]),
    std_bias_pct = std_bias(X, D, rep(1, nrow(df))), row.names = NULL)
  out <- do.call(rbind, out)
  ord <- c(paste0("Propensity Score: ", c("Nearest Neighbor", "Nearest 2 Neighbors", "Nearest 3 Neighbors")),
           paste0("Mahalanobis Distance: ", c("Nearest Neighbor", "Nearest 2 Neighbors", "Nearest 3 Neighbors")))
  out <- out[match(ord, out$method), ]
  for (i in seq_len(nrow(out)))
    say(sprintf("   %-42s %8.3f%-3s (%6.3f)  chi2 %6.1f [%.3f]  treated %d", out$method[i], out$att[i],
                out$stars[i], out$se[i], out$chi2[i], out$chi2_p[i], out$n_treated[i]))
  list(table = out, balance = do.call(rbind, bal),
       raw_gap = mean(df$IM_post[D == 1]) - mean(df$IM_post[D == 0]),
       treated = df[D == 1, c("country", "year")], ps_fit = summary(fit)$coefficients)
}

# -----------------------------------------------------------------------------
# Part 3: Runs and comparison with Lawson's Table 8
# -----------------------------------------------------------------------------
lawson_tab8 <- data.frame(
  method = c(paste0("Propensity Score: ", c("Nearest Neighbor", "Nearest 2 Neighbors", "Nearest 3 Neighbors")),
             paste0("Mahalanobis Distance: ", c("Nearest Neighbor", "Nearest 2 Neighbors", "Nearest 3 Neighbors"))),
  lawson_att = c(-26.156, -48.712, -52.809, -69.507, -50.315, -53.390),
  lawson_stars = c("**", "***", "***", "***", "***", "***"),
  lawson_se = c(10.972, 11.405, 11.341, 11.048, 11.144, 11.233),
  lawson_chi2 = c(46, 171, 187, NA, NA, NA), stringsAsFactors = FALSE)

runs <- list(
  A = run("A: our sustained jumps, UN 2015 policies", "D_ours", "un2015"),
  B = run("B: Lawson's Table 2 treated list, UN 2015 policies", "D_lawson", "un2015"),
  C = run("C: our sustained jumps, UN 2019 policies (robustness)", "D_ours", "un2019"),
  D = run("D: our sustained jumps, p. 7 covariates only (EFW, GDP pc, hc)", "D_ours", "un2015", "p7"),
  E = run("E: Lawson's Table 2 list, p. 7 covariates only (EFW, GDP pc, hc)", "D_lawson", "un2015", "p7"))

tab <- do.call(rbind, lapply(runs, `[[`, "table"))
tab <- merge(tab, lawson_tab8, by = "method", sort = FALSE)
tab <- tab[order(tab$run, match(tab$method, lawson_tab8$method)), ]
num <- c("att", "se", "p", "chi2", "chi2_p")
tab[num] <- lapply(tab[num], round, 3)
write.csv(tab, file.path(res_dir, "T2_table8_imr5_comparison.csv"), row.names = FALSE, na = "")
write.csv(do.call(rbind, lapply(runs, `[[`, "balance")), file.path(res_dir, "T3_balance_by_covariate.csv"),
          row.names = FALSE)
for (k in names(runs)) say("Run ", k, ": raw treated-control gap in IMR at t+5 (no matching) = ",
                           round(runs[[k]]$raw_gap, 2))
ps_tab <- do.call(rbind, lapply(names(runs), function(k) {
  co <- runs[[k]]$ps_fit
  data.frame(run = k, term = rownames(co), estimate = round(co[, 1], 4), se = round(co[, 2], 4),
             p = round(co[, 4], 4), row.names = NULL)
}))
write.csv(ps_tab, file.path(res_dir, "T4_propensity_score_logit.csv"), row.names = FALSE)
writeLines(log_lines, file.path(res_dir, "run_log.txt"))
say("Wrote: ", paste(list.files(res_dir), collapse = ", "))
