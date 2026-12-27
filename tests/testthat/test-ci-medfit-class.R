# ci_mediation_data() read `a` and `b` from any medfit object, so a serial fit lost its middle paths and an
# interaction fit its interaction, both without a word. The class now decides.

skip_if_not_installed("medfit")

set.seed(4)
n <- 250
X <- rbinom(n, 1, .5)
M <- 1 + .5 * X + rnorm(n)
M2 <- .4 * M + .2 * X + rnorm(n)
Y <- .4 * M + .3 * M2 + .2 * X + .25 * X * M + rnorm(n)
d <- data.frame(X, M, M2, Y)
fit_m <- stats::lm(M ~ X, d)

simple <- medfit::extract_mediation(fit_m, model_y = stats::lm(Y ~ X + M, d), treatment = "X", mediator = "M")
serial <- medfit::extract_mediation(fit_m,
  model_y = stats::lm(Y ~ X + M + M2, d), treatment = "X", mediator = c("M", "M2"),
  mediator_models = list(stats::lm(M2 ~ X + M, d))
)
seeded <- function(expr) {
  set.seed(1)
  expr
}

test_that("ci_mediation_data() gives a serial fit its whole chain", {
  r <- seeded(ci_mediation_data(serial, n.mc = 5000))
  expect_equal(r$Estimate, serial@a_path * serial@d_path * serial@b_path)
  # the old answer, a * b, is far from it
  expect_gt(abs(serial@a_path * serial@b_path - r$Estimate), .05)
  expect_equal(r, seeded(ci(serial, n.mc = 5000)))
  # the arguments reach the serial method
  nu <- c(a = 5, d1 = 9, b = 7)
  expect_equal(
    seeded(ci_mediation_data(serial, level = .8, type = "MC", n.mc = 5000, df = nu)),
    seeded(ci_serial_mediation_data(serial, level = .8, n.mc = 5000, df = nu))
  )
  expect_error(ci_mediation_data(serial, type = "dop", df = nu), "type = \"MC\"")
})

test_that("ci_mediation_data() stops for an interaction fit, and the call it suggests works", {
  skip_if_not("InteractionMediationData" %in% getNamespaceExports("medfit"))
  fit <- suppressMessages(
    medfit::extract_mediation(fit_m, model_y = stats::lm(Y ~ X * M, d), treatment = "X", mediator = "M")
  )
  skip_if_not(inherits(fit, "medfit::InteractionMediationData"))
  msg <- tryCatch(ci_mediation_data(fit), error = conditionMessage)
  expect_match(msg, "InteractionMediationData")
  code <- regmatches(msg, regexpr("k <- .*theta3\\)\\)", msg))
  r <- seeded(eval(parse(text = code)))
  expect_equal(r$Estimate, fit@nie, tolerance = .01)
  # leaving the interaction out, as before, is far from it
  expect_gt(abs(fit@a_path * fit@b_path - fit@nie), .05)
})

test_that("with correlated paths, the suggested call gives the interval and fit@nie the estimate", {
  skip_if_not_installed("lavaan")
  skip_if_not("InteractionMediationData" %in% getNamespaceExports("medfit"))
  model <- "M ~ a*X\n Y ~ b*M + cp*X + t3*X:M"
  lav <- suppressWarnings(lavaan::sem(model, d, meanstructure = TRUE, estimator = "MLR", fixed.x = FALSE))
  fit <- suppressMessages(medfit::extract_mediation(lav, treatment = "X", mediator = "M", outcome = "Y"))
  msg <- tryCatch(ci_mediation_data(fit), error = conditionMessage)
  expect_match(msg, "the estimate is `fit@nie`", fixed = TRUE)
  k <- c("a", "b", "theta3")
  L <- rbind(c(1, 0, 0), c(0, 1, 1))
  V <- L %*% fit@vcov[k, k] %*% t(L)
  expect_gt(abs(V[1, 2]), 1e-4) # the paths are correlated here
  set.seed(2)
  r <- ci(fit@estimates[k], fit@vcov[k, k], quant = ~ a * (b + theta3), n.mc = 1e6)
  # the interval is the exact one of the product of `a` and `b + theta3`
  exact <- ci(ProductNormal(mu = as.numeric(L %*% fit@estimates[k]), Sigma = V))
  expect_equal(unname(r[[1]]), exact$CI, tolerance = .005)
  # the simulated mean is shifted by the covariance, so it is not medfit's estimate
  expect_equal(r$Estimate - fit@nie, V[1, 2], tolerance = .3)
})

test_that("simple fits are unchanged", {
  pn <- ProductNormal(
    mu = c(simple@a_path, simple@b_path), Sigma = unname(simple@vcov[c("a", "b"), c("a", "b")])
  )
  expect_equal(ci_mediation_data(simple), ci(pn))
  expect_equal(ci(simple), ci(pn))
})

test_that("other objects are refused by name", {
  expect_error(ci_mediation_data(fit_m), "MediationData.*`lm`")
  expect_error(ci_mediation_data(list(a_path = 1, b_path = 1)), "`list`")
  expect_error(ci_serial_mediation_data(simple), "medfit::MediationData.*use `ci\\(\\)`")
  expect_error(ci_serial_mediation_data(fit_m), "`lm`")
})

# missingmed relies on the next two: it checks for `df` among the formals, and it reuses saved results.
test_that("df is a named argument of the exported medfit functions", {
  for (f in list(ci_mediation_data, ci_serial_mediation_data)) {
    expect_true(all(c("object", "level", "type", "n.mc", "df") %in% names(formals(f))))
  }
})

test_that("objects saved by another R session keep their class", {
  skip_on_cran()
  rds <- withr::local_tempfile(fileext = ".rds")
  script <- withr::local_tempfile(fileext = ".R")
  writeLines(c(
    sprintf(".libPaths(%s)", paste(deparse(.libPaths()), collapse = "")),
    "set.seed(4); n <- 100; X <- rbinom(n, 1, .5); M <- .5 * X + rnorm(n); M2 <- .4 * M + rnorm(n)",
    "d <- data.frame(X, M, M2, Y = .4 * M + .3 * M2 + .25 * X * M + rnorm(n)); f <- lm(M ~ X, d)",
    "ex <- function(...) suppressMessages(medfit::extract_mediation(f, ..., treatment = 'X'))",
    "saveRDS(list(",
    "  simple = ex(model_y = lm(Y ~ X + M, d), mediator = 'M'),",
    "  serial = ex(model_y = lm(Y ~ X + M + M2, d), mediator = c('M', 'M2'),",
    "    mediator_models = list(lm(M2 ~ X + M, d))),",
    "  interaction = ex(model_y = lm(Y ~ X * M, d), mediator = 'M')",
    sprintf("), %s)", deparse(rds))
  ), script)
  rscript <- file.path(R.home("bin"), "Rscript")
  status <- system2(rscript, c("--no-init-file", shQuote(script)), stdout = FALSE, stderr = FALSE)
  skip_if(status != 0, "could not run a second R session with medfit")
  saved <- readRDS(rds)
  expect_equal(ci_mediation_data(saved$simple, type = "asymp")$Estimate, saved$simple@a_path * saved$simple@b_path)
  expect_equal(
    ci_mediation_data(saved$serial, n.mc = 1000)$Estimate,
    saved$serial@a_path * saved$serial@d_path * saved$serial@b_path
  )
  expect_error(ci_mediation_data(saved$interaction), "InteractionMediationData")
})

test_that("a serial fit warns when another interval type is asked for, and uses Monte Carlo", {
  mc <- seeded(ci(serial, n.mc = 1000))
  for (f in list(ci, ci_mediation_data, ci_serial_mediation_data)) {
    expect_no_warning(seeded(f(serial, n.mc = 1000))) # no type: Monte Carlo is the default
    expect_no_warning(seeded(f(serial, type = "mc", n.mc = 1000)))
    for (ty in c("dop", "asymp", "all", "prodclin")) {
      expect_warning(r <- seeded(f(serial, type = ty, n.mc = 1000)), paste0("Monte Carlo.*type = \"", ty, "\""))
      expect_equal(r, mc)
    }
    expect_error(f(serial, type = "other"), "should be one of")
  }
})

# --- medfit classes without a method ----------------------------------------------------------------------------
# `type` used to be matched first, so ci(<parallel fit>, type = "mc") complained about `type`, not about the class.

run_suggestion <- function(fit) {
  msg <- tryCatch(ci(fit), error = conditionMessage)
  code <- regmatches(msg, regexpr("k <- (.|\n)*\\)$", msg))
  seeded(eval(parse(text = code), list(fit = fit), globalenv()))
}

test_that("ci() names an unsupported class whatever the other arguments are", {
  for (cls in c("ParallelMediationData", "JointMediationData", "ClusterMediationData", "TwoLevelMediationData",
                "TwoLevelParallelMediationData", "InteractionMediationData", "SEMFit")) {
    fit <- structure(list(), class = c(paste0("medfit::", cls), "S7_object"))
    for (args in list(list(), list(type = "mc"), list(type = "other"), list(level = 2), list(n.mc = -1))) {
      expect_error(do.call(ci, c(list(fit), args)), paste0("No method defined for class: medfit::", cls))
    }
    expect_error(ci_mediation_data(fit), cls)
  }
  expect_error(ci(list(1), type = "mc"), "^No method defined for class: list$")
})

test_that("no formula is suggested for the joint, cluster and two-level classes", {
  for (cls in c("JointMediationData", "ClusterMediationData", "TwoLevelMediationData",
                "TwoLevelParallelMediationData")) {
    fit <- structure(list(), class = c(paste0("medfit::", cls), "S7_object"))
    msg <- tryCatch(ci(fit), error = conditionMessage)
    expect_match(msg, "not supported yet")
    expect_no_match(msg, "quant")
  }
})

test_that("the calls suggested by ci() work on real fits", {
  skip_if_not("ParallelMediationData" %in% getNamespaceExports("medfit"))
  parallel <- suppressMessages(medfit::extract_mediation(.fit_sem("M ~ X\nM2 ~ X\nY ~ M + M2 + X", d),
    treatment = "X", mediator = c("M", "M2")
  ))
  e <- parallel@estimates
  r <- run_suggestion(parallel)
  expect_equal(r$Estimate, e[["a1"]] * e[["b1"]] + e[["a2"]] * e[["b2"]], tolerance = .01)
  expect_error(ci_mediation_data(parallel), "a1 * b1 + a2 * b2", fixed = TRUE)

  sem <- .fit_sem("M ~ a*X\nY ~ b*M + cp*X", d)
  r <- run_suggestion(sem)
  expect_equal(r$Estimate, prod(stats::coef(sem)[c("a", "b")]), tolerance = .01)

  interaction <- suppressMessages(
    medfit::extract_mediation(fit_m, model_y = stats::lm(Y ~ X * M, d), treatment = "X", mediator = "M")
  )
  skip_if_not(inherits(interaction, "medfit::InteractionMediationData"))
  expect_equal(run_suggestion(interaction)$Estimate, interaction@nie, tolerance = .01)
})
