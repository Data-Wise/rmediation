# `df` in the Monte Carlo intervals: each coefficient is drawn from a t distribution with its
# own degrees of freedom, and the correlation is that of the underlying normal scores.

est <- c(a = .4, b = .5)
S <- matrix(c(.010, .004, .004, .020), 2, dimnames = list(names(est), names(est)))
nu <- c(a = 4, b = 9)

# Oracle: P(a * b <= q) by one-dimensional integration, with no simulation. Given the normal
# score z2 of b, the event is a <= q / b (or >= for b < 0), a threshold on the score z1 of a,
# which is normal with mean r z2 and variance 1 - r^2.
p_product <- function(q, est, S, nu) {
  s <- sqrt(diag(S))
  r <- S[1, 2] / prod(s)
  f <- function(z2) {
    b <- est[[2]] + s[[2]] * stats::qt(stats::pnorm(z2), nu[[2]])
    z1 <- stats::qnorm(stats::pt((q / b - est[[1]]) / s[[1]], nu[[1]]))
    p <- stats::pnorm((z1 - r * z2) / sqrt(1 - r^2))
    ifelse(b > 0, p, 1 - p) * stats::dnorm(z2)
  }
  cut <- stats::qnorm(stats::pt(-est[[2]] / s[[2]], nu[[2]])) # where b = 0
  stats::integrate(f, -8, cut, rel.tol = 1e-8, subdivisions = 2000L)$value +
    stats::integrate(f, cut, 8, rel.tol = 1e-8, subdivisions = 2000L)$value
}

test_that("a single coefficient gets its exact t interval", {
  set.seed(1)
  r <- ci(est, S, quant = ~a, type = "MC", n.mc = 1e6, df = nu)
  exact <- est[["a"]] + stats::qt(c(.025, .975), 4) * .1
  expect_equal(unname(r[[1]]), exact, tolerance = .01)
  # the normal interval is far outside that tolerance
  expect_gt(max(abs(est[["a"]] + stats::qnorm(c(.025, .975)) * .1 - exact)), .07)
})

test_that("the product interval has the right tail areas, by integration", {
  tails <- function(ci, nu) c(p_product(ci[[1]], est, S, nu), 1 - p_product(ci[[2]], est, S, nu))
  # the oracle itself, against pprodnormal() with (almost) normal reference
  exact <- pprodnormal(.35, .4, .5, .1, sqrt(.02), rho = .004 / sqrt(2e-4))
  expect_equal(p_product(.35, est, S, c(1e7, 1e7)), exact, tolerance = 1e-4)
  set.seed(2)
  r <- ci(est, S, quant = ~ a * b, type = "MC", n.mc = 1e6, df = nu)
  se <- sqrt(.025 * .975 / 1e6)
  expect_lt(max(abs(tails(r[[1]], nu) - .025)), 5 * se)
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  p <- ci(pn, type = "mc", n.mc = 1e6, df = unname(nu))
  expect_lt(max(abs(tails(p$CI, nu) - .025)), 5 * se)
  # Planted defects: each must miss by much more than that.
  wrong <- list(
    swapped_df = ci(est, S, quant = ~ a * b, type = "MC", n.mc = 1e6, df = c(a = 9, b = 4))[[1]],
    normal = ci(est, S, quant = ~ a * b, type = "MC", n.mc = 1e6)[[1]],
    no_correlation = ci(est, diag(diag(S)), quant = ~ a * b, type = "MC", n.mc = 1e6, df = nu)[[1]]
  )
  for (k in names(wrong)) expect_gt(max(abs(tails(wrong[[k]], nu) - .025)), 10 * se, label = k)
})

test_that("without df, and with df = Inf, the draws are what they were", {
  set.seed(3)
  old <- MASS::mvrnorm(2000, est, S)
  set.seed(3)
  r <- ci(est, S, quant = ~ a * b, type = "MC", n.mc = 2000)
  expect_identical(unname(r[[1]]), unname(stats::quantile(old[, 1] * old[, 2], c(.025, .975))))
  set.seed(3)
  expect_equal(ci(est, S, quant = ~ a * b, type = "MC", n.mc = 2000, df = c(Inf, Inf)), r)
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  set.seed(4)
  p <- ci(pn, type = "mc", n.mc = 2000)
  set.seed(4)
  expect_equal(ci(pn, type = "mc", n.mc = 2000, df = c(Inf, Inf)), p)
})

test_that("a normal path next to a t path keeps the sign of the correlation", {
  one <- function(df) {
    set.seed(3)
    ci(est, S, quant = ~ a * b, type = "MC", n.mc = 2000, df = df)[[1]]
  }
  # t with 1e8 df is the normal, so the same draws must come back, not mirrored ones
  expect_equal(one(c(1e8, Inf)), one(NULL), tolerance = 1e-5)
  expect_equal(one(c(Inf, 1e8)), one(NULL), tolerance = 1e-5)
})

test_that("df changes the interval but not Estimate, SE and MCError", {
  one <- function(df) {
    set.seed(5)
    ci(est, S, quant = ~ a * b, type = "MC", n.mc = 5000, df = df)
  }
  keep <- c("Estimate", "SE", "MCError")
  expect_equal(one(c(1.2, 1.5))[keep], one(NULL)[keep])
  expect_gt(diff(one(c(1.2, 1.5))[[1]]), diff(one(NULL)[[1]]))
})

test_that("a named df is matched by name, and a linear recoding changes nothing", {
  one <- function(est, S, q, df) {
    set.seed(6)
    unname(ci(est, S, quant = q, type = "MC", n.mc = 5000, df = df)[[1]])
  }
  r <- one(est, S, ~ a * b, nu)
  expect_equal(one(est, S, ~ a * b, rev(nu)), r)
  expect_equal(one(est, S, ~ a * b, unname(nu)), r)
  D <- diag(c(10, 1)) # a measured in other units
  # mvrnorm() may order its eigenvectors differently, so compare within simulation error
  set.seed(7)
  r1 <- ci(est, S, quant = ~ a * b, type = "MC", n.mc = 1e6, df = nu)[[1]]
  s <- c(a = 4, b = .5)
  r2 <- ci(s, D %*% S %*% D, quant = ~ a * b, type = "MC", n.mc = 1e6, df = nu)[[1]] / 10
  expect_equal(unname(r2), unname(r1), tolerance = .01)
})

test_that("a fixed coefficient (zero variance) stays fixed", {
  pn <- ProductNormal(mu = c(.4, 2), Sigma = matrix(c(.01, 0, 0, 0), 2))
  set.seed(8)
  r <- ci(pn, type = "mc", n.mc = 1e6, df = c(5, 3))
  expect_equal(r$CI, 2 * (.4 + stats::qt(c(.025, .975), 5) * .1), tolerance = .01)
})

test_that("df is refused where it cannot apply, not ignored", {
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  for (ty in c("dop", "asymp", "all")) expect_error(ci(pn, type = ty, df = nu), "type = \"MC\"")
  expect_error(ci(pn, df = nu), "type = \"MC\"") # the default type is "dop"
  for (ty in c("asymp", "all")) expect_error(ci(est, S, quant = ~ a * b, type = ty, df = nu), "type = \"MC\"")
  expect_error(ci(est, S, quant = ~ a * b, type = "MC", H0 = TRUE, df = nu), "H0")
  expect_error(medci(.4, .5, .1, .1, type = "mc", df = nu), "no `df`")
  expect_error(ci(ProductNormal3(mu = c(.4, .5, .6), Sigma = diag(3) * .01), df = c(4, 9, 9)), "`df`")
  for (bad in list(4, c(4, 0), c(4, -1), c(4, NA), c(4, NaN), "4", c(a = 4, x = 9))) {
    expect_error(ci(est, S, quant = ~ a * b, type = "MC", df = bad), "`df`")
  }
})

test_that("lavaan fits take df with a formula and refuse it without one", {
  skip_if_not_installed("lavaan")
  set.seed(9)
  X <- rnorm(100)
  M <- .5 * X + rnorm(100)
  Y <- .5 * M + rnorm(100)
  fit <- lavaan::sem("M ~ a*X\nY ~ b*M + X\nab := a*b", data.frame(X, M, Y))
  q <- c("a", "b")
  set.seed(10)
  r <- ci(fit, quant = ~ a * b, type = "MC", df = nu)
  set.seed(10)
  V <- unclass(lavaan::vcov(fit))[q, q]
  expect_equal(r[[1]], ci(lavaan::coef(fit)[q], V, quant = ~ a * b, type = "MC", df = nu)[[1]])
  expect_error(ci(fit, type = "MC", df = nu), "quant")
  set.seed(10)
  expect_equal(ci(fit, quant = ~ a * b, df = nu), r) # no `type`: Monte Carlo
  for (ty in c("dop", "asymp", "all")) {
    expect_error(ci(fit, quant = ~ a * b, type = ty, df = nu), "type = \"MC\"")
  }
})

test_that("medfit objects take df in path order", {
  skip_if_not_installed("medfit")
  set.seed(11)
  X <- rnorm(60)
  M <- .5 * X + rnorm(60)
  Y <- .5 * M + rnorm(60)
  d <- data.frame(X, M, Y)
  fit_y <- stats::lm(Y ~ X + M, d)
  md <- medfit::extract_mediation(stats::lm(M ~ X, d), model_y = fit_y, treatment = "X", mediator = "M")
  V <- unname(md@vcov[c("a", "b"), c("a", "b")])
  set.seed(12)
  r <- ci_mediation_data(md, type = "MC", n.mc = 5000, df = c(a = 4, b = 9))
  set.seed(12)
  expect_equal(r, ci(ProductNormal(mu = c(md@a_path, md@b_path), Sigma = V), type = "mc", n.mc = 5000, df = c(4, 9)))
  set.seed(12)
  expect_equal(ci_mediation_data(md, type = "MC", n.mc = 5000, df = c(b = 9, a = 4)), r)
  expect_error(ci_mediation_data(md, df = c(4, 9)), "type = \"MC\"")
})

test_that("serial mediation takes one df per path", {
  skip_if_not_installed("medfit")
  k <- c("a", "d1", "b")
  V <- diag(c(.01, .02, .01))
  V[1, 3] <- V[3, 1] <- .003
  md <- medfit::SerialMediationData(
    a_path = .4, d_path = .5, b_path = .6, c_prime = 0, estimates = stats::setNames(c(.4, .5, .6), k),
    vcov = `dimnames<-`(V, list(k, k)), sigma_mediators = c(1, 1), sigma_y = 1, treatment = "X",
    mediators = c("M1", "M2"), outcome = "Y", mediator_predictors = list("X", c("X", "M1")),
    outcome_predictors = c("X", "M1", "M2"), data = NULL, n_obs = 50L, converged = TRUE, source_package = "stats"
  )
  one <- function(...) {
    set.seed(13)
    ci_serial_mediation_data(md, n.mc = 1e4, ...)
  }
  r <- one(df = c(a = 4, d1 = 6, b = 9))
  set.seed(13)
  pn <- ci(ProductNormal(mu = c(.4, .5, .6), Sigma = V), type = "mc", n.mc = 1e4, df = c(4, 6, 9))
  expect_equal(unname(r$CI), pn$CI)
  expect_equal(r$SE, one()$SE)
  expect_false(isTRUE(all.equal(r$CI, one()$CI)))
  expect_error(one(df = c(4, 9)), "`df`")
  expect_error(one(type = "dop", df = c(4, 6, 9)), "type = \"MC\"")
})

test_that("a named df needs named coefficients, so it is never matched by position", {
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  expect_error(ci(pn, type = "mc", df = c(b = 100, a = 3)), "have no names")
  named <- ProductNormal(mu = est, Sigma = unname(S))
  one <- function(object, df) {
    set.seed(14)
    ci(object, type = "mc", n.mc = 5000, df = df)$CI
  }
  expect_equal(one(named, c(b = 100, a = 3)), one(pn, c(3, 100)))
})

test_that("functions without t draws refuse df instead of ignoring it", {
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  pn3 <- ProductNormal3(mu = c(.4, .5, .6), Sigma = diag(3) * .01)
  expect_error(cdf(pn, .1, type = "mc", df = c(1, 1)), "`cdf\\(\\)` has no `df`")
  expect_error(dist_quantile(pn, .1, type = "mc", df = c(1, 1)), "`dist_quantile\\(\\)` has no `df`")
  expect_error(cdf(pn3, .1, df = c(1, 1, 1)), "has no `df`")
  expect_error(dist_quantile(pn3, .1, df = c(1, 1, 1)), "has no `df`")
  expect_error(confint(pn3, df = c(1, 1, 1)), "has no `df`")
  expect_error(pMC(.1, est, S, ~ a * b, df = nu), "`pMC\\(\\)` has no `df`")
  expect_error(qMC(.1, est, S, ~ a * b, df = nu), "`qMC\\(\\)` has no `df`")
})

test_that("the check for df does not evaluate the other extra arguments", {
  # each of these calls worked before `df` existed: the extra argument is ignored
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  pn3 <- ProductNormal3(mu = c(.4, .5, .6), Sigma = diag(3) * .01)
  boom <- function() stop("evaluated")
  expect_equal(cdf(pn, .2, "dop", 1e5, TRUE, ), cdf(pn, .2))
  expect_equal(cdf(pn, .2, extra = boom()), cdf(pn, .2))
  expect_equal(dist_quantile(pn, .2, extra = boom()), dist_quantile(pn, .2))
  expect_equal(cdf(pn3, .1, extra = boom()), cdf(pn3, .1))
  expect_equal(dist_quantile(pn3, .1, extra = boom()), dist_quantile(pn3, .1))
  expect_equal(confint(pn3, extra = boom()), confint(pn3))
  expect_equal(ci(pn3, extra = boom()), ci(pn3))
  expect_equal(medci(.4, .5, .1, .1, extra = boom()), medci(.4, .5, .1, .1))
  one <- function(f, ...) {
    set.seed(15)
    f(.1, est, S, ~ a * b, n.mc = 1000, ...)
  }
  expect_equal(one(pMC, extra = boom()), one(pMC))
  expect_equal(one(qMC, extra = boom()), one(qMC))
  # df = NULL means no df, and `d` is another argument, not an abbreviation of df
  expect_equal(cdf(pn, .2, df = NULL), cdf(pn, .2))
  expect_equal(cdf(pn, .2, d = 3), cdf(pn, .2))
  # df is still found behind another extra argument
  expect_error(cdf(pn, .2, extra = boom(), df = c(4, 9)), "has no `df`")
  expect_error(medci(.4, .5, .1, .1, extra = boom(), df = nu), "no `df`")
  expect_error(ci(pn3, extra = boom(), df = c(4, 9, 9)), "`df`")
})

test_that("every coefficient gets its own t draws, also the third", {
  mu <- c(a = .4, b = .5, d = .6)
  V <- diag(c(.01, .02, .01))
  set.seed(16)
  r <- ci(mu, V, quant = ~d, type = "MC", n.mc = 1e6, df = c(a = 50, b = 50, d = 4))
  expect_equal(unname(r[[1]]), .6 + stats::qt(c(.025, .975), 4) * .1, tolerance = .01)
})

test_that("p comes from the t draws", {
  # a / se = 2 with 4 df, so p = 2 P(T > 2) = .116; the normal draws would give .046
  set.seed(17)
  r <- ci(c(a = .2, b = .5), S, quant = ~a, type = "MC", n.mc = 1e6, df = nu)
  expect_equal(r$p, 2 * stats::pt(-2, 4), tolerance = .02)
})

test_that("Estimate, SE and MC.Error of a ProductNormal come from the normal draws", {
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  one <- function(df) {
    set.seed(18)
    ci(pn, type = "mc", n.mc = 5000, df = df)
  }
  keep <- c("Estimate", "SE", "MC.Error")
  expect_equal(one(c(1.2, 1.5))[keep], one(NULL)[keep])
  expect_gt(diff(one(c(1.2, 1.5))$CI), diff(one(NULL)$CI))
})

test_that("a named df with duplicate names is refused", {
  # with two coefficients of the same name, both would silently get the first value
  twice <- ProductNormal(mu = c(a = .4, a = .5), Sigma = unname(S))
  expect_error(ci(twice, type = "mc", df = c(a = 4, a = 9)), "names of `df`")
})

test_that("type = \"prodclin\" refuses df", {
  pn <- ProductNormal(mu = unname(est), Sigma = unname(S))
  expect_error(ci(pn, type = "prodclin", df = unname(nu)), "type = \"MC\"")
})

test_that("serial mediation matches a named df by name", {
  skip_if_not_installed("medfit")
  k <- c("a", "d1", "b")
  md <- medfit::SerialMediationData(
    a_path = .4, d_path = .5, b_path = .6, c_prime = 0, estimates = stats::setNames(c(.4, .5, .6), k),
    vcov = `dimnames<-`(diag(c(.01, .02, .01)), list(k, k)), sigma_mediators = c(1, 1), sigma_y = 1,
    treatment = "X", mediators = c("M1", "M2"), outcome = "Y", mediator_predictors = list("X", c("X", "M1")),
    outcome_predictors = c("X", "M1", "M2"), data = NULL, n_obs = 50L, converged = TRUE, source_package = "stats"
  )
  one <- function(df) {
    set.seed(19)
    ci_serial_mediation_data(md, n.mc = 1e4, df = df)$CI
  }
  r <- one(c(4, 6, 90))
  expect_equal(one(c(b = 90, a = 4, d1 = 6)), r)
  expect_false(isTRUE(all.equal(one(c(90, 4, 6)), r))) # the order matters here
  expect_error(one(c(a = 4, d2 = 6, b = 90)), "names of `df`")
})

test_that("a partly named df or coefficient vector is refused, not drawn as normal", {
  # matching by name gives NA for a coefficient without a name, which used to mean normal draws
  V <- unname(S)
  part <- c(a = 4, 2)
  na_names <- function(x) stats::setNames(x, c("a", NA))
  for (mu in list(c(a = .4, .5), na_names(c(.4, .5)))) {
    pn <- ProductNormal(mu = mu, Sigma = V)
    for (df in list(part, na_names(c(4, 2)), c(a = 4, b = 2))) {
      expect_error(ci(pn, type = "mc", df = df), "a name for every")
    }
  }
  expect_error(ci(ProductNormal(mu = est, Sigma = V), type = "mc", df = part), "a name for every")
  expect_error(ci(c(a = .4, .5), V, quant = ~a, type = "MC", df = part), "a name for every")
  # without names on df, the order decides, whatever the coefficients are called
  one <- function(mu, df) {
    set.seed(20)
    ci(ProductNormal(mu = mu, Sigma = V), type = "mc", n.mc = 5000, df = df)$CI
  }
  expect_equal(one(c(a = .4, .5), c(4, 2)), one(c(.4, .5), c(4, 2)))
})
