# ci() for medfit interaction fits, and `effect` and the link-scale warning for all medfit fits.

skip_if_not_installed("medfit")
skip_if_not("InteractionMediationData" %in% getNamespaceExports("medfit"))

quiet <- function(expr) suppressMessages(expr)
seeded <- function(expr, seed = 1) {
  set.seed(seed)
  expr
}
set.seed(4)
n <- 300
d <- data.frame(X = rbinom(n, 1, .5), C = rnorm(n))
d$M <- 1 + .5 * d$X + .3 * d$C + rnorm(n)
d$M2 <- .4 * d$M + rnorm(n)
d$Y <- .4 * d$M + .3 * d$M2 + .2 * d$X + .25 * d$X * d$M + rnorm(n)
d$B <- rbinom(n, 1, plogis(d$Y - 1))
d$P <- exp(d$Y / 4)
fit_m <- stats::lm(M ~ X + C, d)
extract <- function(model_y, ..., m = fit_m, mediator = "M") {
  quiet(medfit::extract_mediation(m, model_y = model_y, treatment = "X", mediator = mediator, ...))
}
fit <- extract(stats::lm(Y ~ X * M + C, d))
simple <- extract(stats::lm(Y ~ X + M + C, d))
serial_of <- function(model_y) {
  extract(model_y, mediator = c("M", "M2"), mediator_models = list(stats::lm(M2 ~ X + M + C, d)))
}
serial <- serial_of(stats::lm(Y ~ X + M + M2 + C, d))
k <- c("a", "b", "theta3")

# The same fit with a large covariance whose terms all differ. It stays valid when any one term is dropped, so a
# dropped term changes the interval and does not only raise an error.
s <- c(.15, .12, .13)
S <- matrix(c(1, .5, -.75, .5, 1, -.4, -.75, -.4, 1), 3) * outer(s, s)
correlated <- fit
V <- correlated@vcov
V[k, k] <- S
correlated@vcov <- V

test_that("the interval has the right tail areas under draws of a, b and theta3", {
  skip_on_cran()
  draws <- seeded(MASS::mvrnorm(1e6, fit@estimates[k], S), 9)
  truth <- list(nie = draws[, 1] * (draws[, 2] + draws[, 3]), pie = draws[, 1] * draws[, 2])
  for (effect in names(truth)) {
    r <- ci(correlated, effect = effect)
    tails <- c(mean(truth[[effect]] < r$CI[["lower"]]), mean(truth[[effect]] > r$CI[["upper"]]))
    expect_lt(max(abs(tails - .025)), 5 * sqrt(.025 * .975 / 1e6))
    expect_equal(r$SE, stats::sd(truth[[effect]]), tolerance = .005)
  }
})

test_that("every type gives medfit's estimate and the documented elements", {
  expect_gt(abs(S[1, 2] + S[1, 3]), .005) # so the mean of the product is not the estimate
  base <- c("CI", "Estimate", "SE", "effect", "type", "level")
  for (effect in c("nie", "pie")) {
    for (type in c("dop", "MC", "asymp")) {
      r <- seeded(ci(correlated, type = type, effect = effect, level = .9, n.mc = 1000))
      expect_identical(r$Estimate, S7::prop(correlated, effect))
      expect_named(r, if (type == "MC") c(base, "n.mc", "MC.Error") else base)
      expect_named(r$CI, c("lower", "upper"))
      expect_identical(r[c("effect", "type", "level")], list(effect = effect, type = type, level = .9))
      expect_equal(r, seeded(ci_mediation_data(correlated, type = type, effect = effect, level = .9, n.mc = 1000)))
    }
  }
  expect_gt(abs(ci(fit)$Estimate - ci(fit, effect = "pie")$Estimate), .05)
  wide <- ci(fit)$CI
  narrow <- ci(fit, level = .8)$CI
  expect_true(narrow[["lower"]] > wide[["lower"]] && narrow[["upper"]] < wide[["upper"]])
  mc <- seeded(ci(correlated, type = "MC", n.mc = 2e5))
  expect_equal(mc$CI, ci(correlated)$CI, tolerance = .03)
})

test_that("the asymp interval has the mean and SD of the product, not the estimate or the dop interval", {
  m <- fit@estimates[k]
  for (effect in c("nie", "pie")) {
    nie <- effect == "nie"
    # Moments of a * f by hand, with f = b + theta3 or f = b
    f <- m[["b"]] + if (nie) m[["theta3"]] else 0
    var_a <- S[1, 1]
    var_f <- S[2, 2] + if (nie) S[3, 3] + 2 * S[2, 3] else 0
    cov_af <- S[1, 2] + if (nie) S[1, 3] else 0
    center <- m[["a"]] * f + cov_af
    se <- sqrt(m[["a"]]^2 * var_f + f^2 * var_a + 2 * m[["a"]] * f * cov_af + var_a * var_f + cov_af^2)
    r <- ci(correlated, type = "asymp", effect = effect, level = .9)
    expect_equal(r$SE, se, tolerance = 1e-10)
    expect_equal(r$CI, c(lower = center - stats::qnorm(.95) * se, upper = center + stats::qnorm(.95) * se),
      tolerance = 1e-10
    )
    # The two wrong intervals this test is for are far enough away to fail it.
    expect_gt(abs(center - r$Estimate), .005)
    expect_gt(max(abs(r$CI - ci(correlated, effect = effect, level = .9)$CI)), .005)
  }
})

test_that("the effects are contrasts of fitted means from 0 to 1, also for a treatment coded 0 and 2", {
  d2 <- transform(d, X = 2 * X)
  m2 <- stats::lm(M ~ X + C, d2)
  y2 <- stats::lm(Y ~ X * M + C, d2)
  f2 <- extract(y2, m = m2)
  med <- function(x) stats::predict(m2, data.frame(X = x, C = 0))
  out <- function(x, x_m) stats::predict(y2, data.frame(X = x, M = med(x_m), C = 0))
  effect <- function(x, to) unname(out(x, to) - out(x, 0))
  expect_equal(ci(f2)$Estimate, effect(1, 1))
  expect_equal(ci(f2, effect = "pie")$Estimate, effect(0, 1))
  # As the help says: half of the effect between the groups is another number for nie, and the same for pie.
  e <- f2@estimates
  expect_equal(effect(2, 2) / 2, e[["a"]] * (e[["b"]] + 2 * e[["theta3"]]))
  expect_gt(abs(effect(2, 2) / 2 - ci(f2)$Estimate), .01)
  expect_equal(effect(0, 2) / 2, ci(f2, effect = "pie")$Estimate)
})

test_that("the result of each kind of fit has the elements in the help", {
  one <- c("CI", "Estimate", "SE")
  expect_named(ci(simple, type = "MC", n.mc = 100), c(one, "MC.Error"))
  expect_named(ci(simple, type = "dop"), one)
  expect_length(ci(simple, type = "all", n.mc = 100), 3)
  expect_warning(r <- ci(serial, type = "all", n.mc = 100), "only a Monte Carlo interval")
  expect_named(r, c(one, "type", "level", "n.mc", "k"))
})

test_that("type ignores case, prodclin means dop, and dop is the default", {
  dop <- ci(fit, type = "dop")
  for (r in list(ci(fit), ci(fit, type = "DOP"), ci(fit, type = "prodclin"), ci_mediation_data(fit))) {
    expect_equal(r, dop)
  }
  expect_equal(seeded(ci(fit, type = "mc", n.mc = 500)), seeded(ci(fit, type = "MC", n.mc = 500)))
  for (f in list(ci, ci_mediation_data)) {
    for (bad in list("all", "d", "other", c("dop", "MC"), NA)) expect_error(f(fit, type = bad), "`type` must be")
  }
})

test_that("arguments that do not apply to an interaction fit stop", {
  for (f in list(ci, ci_mediation_data)) {
    for (bad in list("NIE", "ni", NULL, c("nie", "pie"), 1)) {
      expect_error(f(fit, effect = bad), "`effect` must be \"nie\", \"pie\", \"nde\" or \"total\"")
    }
    expect_error(f(fit, type = "MC", df = c(a = 5, b = 5)), "`df` is not supported")
    expect_error(f(fit, df = Inf), "`df` is not supported")
    expect_error(f(fit, quant = ~ a * b), "does not use: quant")
    expect_error(f(fit, .95, "dop", 1e5, NULL, "nie", 3), "does not use: \\(unnamed\\)")
    for (bad in c(0, 1, 2)) expect_error(f(fit, level = bad), "level")
    expect_error(f(fit, type = "MC", n.mc = 1), "at least 2")
  }
  # medfit's own interval, which the message points to, has these effects
  expect_true(all(c("nde", "total") %in% rownames(quiet(stats::confint(fit, parm = "effects")))))
})

test_that("simple and serial fits accept only effect = \"nie\"", {
  for (f in list(ci, ci_mediation_data)) {
    expect_equal(f(simple, effect = "nie"), f(simple))
    expect_equal(seeded(f(serial, effect = "nie", n.mc = 500)), seeded(f(serial, n.mc = 500)))
    for (bad in list("nde", "pie", "NIE", NULL)) {
      expect_error(f(simple, effect = bad), "effect = \"nie\"")
      expect_error(f(serial, effect = bad), "effect = \"nie\"")
    }
  }
  expect_error(ci_serial_mediation_data(serial, effect = "nde"), "effect = \"nie\"")
})

test_that("an object that disagrees with medfit's own values stops", {
  change <- function(object, name, value) {
    e <- object@estimates
    e[[name]] <- value
    S7::props(object, check = FALSE) <- list(estimates = e)
    object
  }
  for (name in k) expect_error(ci(change(fit, name, fit@estimates[[name]] + .01)), paste0("own value of: ", name))
  # with a = 0 the effect is 0 whatever theta3 is, so only the check on the path can see it
  zero <- change(fit, "a", 0)
  S7::props(zero, check = FALSE) <- list(a_path = 0, nie = 0, pie = 0)
  expect_equal(ci(zero)$Estimate, 0)
  expect_error(ci(change(zero, "theta3", 5)), "own value of: theta3")
  wrong <- fit
  S7::props(wrong, check = FALSE) <- list(nie = fit@nie + .01)
  expect_error(ci(wrong), "own value of: nie")
})

test_that("coefficients are found by name in the estimates and on both sides of the covariance", {
  p <- rev(seq_along(fit@estimates))
  want <- ci(correlated)
  shuffled <- function(e = seq_along(p), r = seq_along(p), c = seq_along(p)) {
    x <- correlated
    S7::props(x, check = FALSE) <- list(estimates = x@estimates[e], vcov = x@vcov[r, c])
    x
  }
  expect_equal(ci(shuffled(e = p)), want)
  expect_equal(ci(shuffled(r = p)), want)
  expect_equal(ci(shuffled(c = p)), want)
  noname <- correlated
  V <- noname@vcov
  colnames(V)[colnames(V) == "theta3"] <- "other"
  S7::props(noname, check = FALSE) <- list(vcov = V)
  expect_error(ci(noname), "exactly once")
  # simple fits read the columns by name too
  mixed <- simple
  S7::props(mixed, check = FALSE) <- list(vcov = simple@vcov[, rev(seq_len(ncol(simple@vcov)))])
  expect_equal(ci(mixed), ci(simple))
})

test_that("fits of other designs and engines agree with medfit", {
  y <- Y ~ X * M + C
  d2 <- transform(d, X = 2 * X, w = rep(c(1, 2), length.out = n), o = C^2)
  fits <- list(
    m_star = extract(stats::lm(y, d), m_star = 1),
    coded02 = extract(stats::lm(y, d2), m = stats::lm(M ~ X + C, d2)),
    weights = extract(stats::lm(y, d2, weights = w), m = stats::lm(M ~ X + C, d2, weights = w)),
    offset = extract(stats::lm(Y ~ X * M + C + offset(o), d2), m = stats::lm(M ~ X + C + offset(o), d2)),
    no_intercept = extract(stats::lm(Y ~ 0 + X * M + C, d), m = stats::lm(M ~ 0 + X + C, d))
  )
  if (requireNamespace("lavaan", quietly = TRUE)) {
    lav <- lavaan::sem("M ~ a*X + C\n Y ~ b*M + cp*X + t3*X:M + C", d, meanstructure = TRUE, fixed.x = FALSE)
    fits$lavaan <- quiet(medfit::extract_mediation(lav, treatment = "X", mediator = "M", outcome = "Y"))
  }
  for (label in names(fits)) {
    f <- fits[[label]]
    expect_s3_class(f, "medfit::InteractionMediationData")
    r <- ci(f)
    expect_equal(r$Estimate, f@nie, info = label)
    # medfit's delta-method interval is close, not equal
    m <- quiet(stats::confint(f, parm = "effects"))["nie", ]
    expect_lt(max(abs(r$CI - m)) / diff(m), .1)
  }
})

test_that("a covariance matrix that is symmetric only up to rounding works, and one that is not stops", {
  shift <- function(size) {
    f <- correlated
    V <- f@vcov
    V["a", "b"] <- V["a", "b"] + size * sqrt(V["a", "a"] * V["b", "b"])
    S7::props(f, check = FALSE) <- list(vcov = V)
    f
  }
  for (effect in c("nie", "pie")) {
    expect_false(isSymmetric(shift(1e-11)@vcov[k, k]))
    expect_equal(ci(shift(1e-11), effect = effect), ci(correlated, effect = effect), tolerance = 1e-8)
    expect_error(ci(shift(1e-6), effect = effect), "must be finite and symmetric")
  }
})

test_that("a robust covariance matrix of a mediator far from 0 works", {
  skip_if_not_installed("lavaan")
  for (seed in 1:3) {
    set.seed(seed)
    x <- rbinom(300, 1, .5)
    m <- 120 + 5 * x + rnorm(300, 0, 10)
    d3 <- data.frame(X = x, M = m, Y = .3 * m + .2 * x + .1 * x * m + rnorm(300))
    d3$XM <- d3$X * d3$M
    model <- "M ~ a*X\n Y ~ b*M + cp*X + theta3*XM"
    # lavaan warns that the variances differ by a factor of more than 1000
    robust <- suppressWarnings(lavaan::sem(model, d3, estimator = "MLR", meanstructure = TRUE, fixed.x = FALSE))
    f <- extract(stats::lm(Y ~ X * M, d3), m = stats::lm(M ~ X, d3))
    V <- f@vcov
    V[k, k] <- unclass(lavaan::vcov(robust))[k, k]
    S7::props(f, check = FALSE) <- list(vcov = V)
    r <- ci(f)
    expect_true(r$CI[["lower"]] < f@nie && f@nie < r$CI[["upper"]])
  }
})

test_that("n.mc and level reach the routines, and MC.Error is SE / sqrt(n.mc)", {
  for (f in list(simple, correlated)) {
    r <- seeded(ci(f, type = "MC", n.mc = 400))
    expect_equal(r$MC.Error, r$SE / 20)
    expect_false(isTRUE(all.equal(seeded(ci(f, type = "MC", n.mc = 800))$CI, r$CI)))
  }
  for (type in c("dop", "MC", "asymp")) {
    widths <- vapply(c(.8, .95), function(l) diff(seeded(ci(simple, type = type, level = l, n.mc = 5000))$CI), 1)
    expect_lt(widths[1], .8 * widths[2])
  }
})

test_that("a factor without variance stops for dop and works for MC", {
  fixed <- correlated
  V <- fixed@vcov
  V["a", ] <- V[, "a"] <- 0
  fixed@vcov <- V
  expect_error(ci(fixed), "type = 'mc'")
  asymp <- ci(fixed, type = "asymp") # b + theta3 times the constant a
  half <- stats::qnorm(.975) * abs(fit@a_path) * sqrt(sum(S[2:3, 2:3]))
  expect_equal(asymp$CI, c(lower = fit@nie - half, upper = fit@nie + half))
  expect_equal(seeded(ci(fixed, type = "MC", n.mc = 1e4))$SE,
    abs(fit@a_path) * sqrt(sum(S[2:3, 2:3])),
    tolerance = .05
  )
})

# --- nde and total ----------------------------------------------------------------------------------------------

# The weights of the mean of the mediator at treatment 0 come from medfit's accessor, which older versions lack. Most
# tests put known weights in its place, so that they run with every medfit.
use_reference <- function(weights, constant = 0, env = parent.frame()) {
  ref <- list(weights = weights, constant = constant)
  testthat::local_mocked_bindings(
    .reference_mean_accessor = function() function(object) ref, .package = "RMediation", .env = env
  )
}
skip_without_accessor <- function() {
  skip_if_not("mediator_reference_mean" %in% getNamespaceExports("medfit"), "medfit has no mediator_reference_mean()")
}
set_props <- function(object, ...) {
  S7::props(object, check = FALSE) <- list(...)
  object
}

d5 <- seeded({
  x <- data.frame(X = rbinom(n, 1, .5), C = rnorm(n, 2), o = runif(n, 1, 3), w = runif(n, .2, 3))
  x$M <- 1 + .5 * x$X + .3 * x$C + x$o + rnorm(n)
  x$Y <- .4 * x$M + .2 * x$X + .25 * x$X * x$M + rnorm(n)
  x
}, 11)
means <- c(b0 = 1, m_C = mean(d5$C))
offset_mean <- mean(d5$o)

# A fit with a covariate and an offset, and a large covariance of all six coefficients. nde and total_effect are set by
# hand, because medfit 0.21.3 leaves the offset out of them.
wide <- extract(stats::lm(Y ~ X * M + C, d5), m = stats::lm(M ~ X + C + offset(o), d5))
six <- c(a = .2, b = .25, theta3 = .04, c_prime = .15, b0 = .6, m_C = .3)
# The loadings all differ, so no two eigenvalues are equal; with equal ones, rounding changes the draws for a seed.
loadings <- c(.55, -.75, .8, .6, .65, .7)
V6 <- (outer(loadings, loadings) + diag(1 - loadings^2)) * outer(six, six)
dimnames(V6) <- list(names(six), names(six))
mean6 <- wide@estimates[names(six)]
nde_of <- function(e, w = means, constant = offset_mean) {
  e[["c_prime"]] + e[["theta3"]] * (sum(w * e[names(w)]) + constant)
}
nie_of <- function(e) e[["a"]] * (e[["b"]] + e[["theta3"]])
wide <- local({
  V <- wide@vcov
  V[names(six), names(six)] <- V6
  set_props(wide, vcov = V, nde = nde_of(mean6), total_effect = nde_of(mean6) + nie_of(mean6))
})
medfit_value <- function(object, effect) if (effect == "nde") object@nde else object@total_effect

# Exact mean and SD of an effect, as a quadratic form in the six normal coefficients. Neither uses simulation or the
# reduction to five variables.
moments <- function(effect, V = V6, w = means, constant = offset_mean) {
  Q <- matrix(0, 6, 6, dimnames = dimnames(V6))
  linear <- stats::setNames(numeric(6), names(six))
  if (effect != "nie") {
    linear[c("c_prime", "theta3")] <- c(1, constant)
    Q["theta3", names(w)] <- Q[names(w), "theta3"] <- w / 2
  }
  if (effect != "nde") Q["a", c("b", "theta3")] <- Q[c("b", "theta3"), "a"] <- 1 / 2
  gradient <- linear + drop(2 * Q %*% mean6)
  c(
    mean = sum(linear * mean6) + sum(mean6 * (Q %*% mean6)) + sum(Q * V),
    sd = sqrt(2 * sum(diag(Q %*% V %*% Q %*% V)) + sum(gradient * (V %*% gradient)))
  )
}

test_that("the SE of nde and total is exact, and no defect gives the same SE", {
  use_reference(means, offset_mean)
  sd_of <- function(...) moments(...)[["sd"]]
  for (effect in c("nde", "total")) {
    exact <- sd_of(effect)
    expect_equal(seeded(ci(wide, effect = effect, n.mc = 2e5))$SE, exact, tolerance = .008)
    # Each defect moves the exact SE by more than twice the tolerance, so the line above fails for it.
    far <- function(x, label) expect_gt(abs(x / exact - 1), .016, label = paste(effect, label))
    far(sd_of(effect, constant = 0), "without the constant")
    for (name in names(means)) far(sd_of(effect, w = replace(means, name, 0)), paste("without the weight of", name))
    used <- if (effect == "nde") names(six)[-(1:2)] else names(six)
    for (i in used) {
      for (j in used[match(i, used):length(used)]) {
        V <- V6
        V[i, j] <- V[j, i] <- 0
        far(sd_of(effect, V = V), paste("without the covariance of", i, j))
      }
    }
  }
  separate <- sqrt(sd_of("nde")^2 + sd_of("nie")^2)
  expect_gt(abs(separate / sd_of("total") - 1), .016)
})

test_that("nde and total have the right tail areas under draws of the six coefficients", {
  use_reference(means, offset_mean)
  draws <- as.data.frame(seeded(MASS::mvrnorm(1e6, mean6, V6), 9))
  nde <- draws$c_prime + draws$theta3 * (draws$b0 + means[["m_C"]] * draws$m_C + offset_mean)
  truth <- list(nde = nde, total = nde + draws$a * (draws$b + draws$theta3))
  for (effect in names(truth)) {
    for (level in c(.95, .8)) {
      r <- seeded(ci(wide, effect = effect, level = level, n.mc = 4e5))
      tails <- c(mean(truth[[effect]] < r$CI[["lower"]]), mean(truth[[effect]] > r$CI[["upper"]]))
      p <- (1 - level) / 2
      expect_lt(max(abs(tails - p)), 5 * sqrt(p * (1 - p) * (1 / 4e5 + 1 / 1e6)))
    }
  }
})

test_that("nde and total give medfit's estimate and the elements of an MC result", {
  use_reference(means, offset_mean)
  for (effect in c("nde", "total")) {
    value <- medfit_value(wide, effect)
    r <- seeded(ci(wide, effect = effect, level = .9, n.mc = 1000))
    expect_identical(r$Estimate, value)
    expect_gt(abs(moments(effect)[["mean"]] - value), .005) # the mean of the draws is another number
    expect_named(r, names(ci(fit, type = "MC", n.mc = 100)))
    expect_named(r$CI, c("lower", "upper"))
    expect_identical(
      r[c("effect", "type", "level", "n.mc")],
      list(effect = effect, type = "MC", level = .9, n.mc = 1000)
    )
    expect_equal(r$MC.Error, r$SE / sqrt(1000))
    for (f in list(ci, ci_mediation_data)) {
      for (type in list(NULL, "MC", "mc", "Mc")) {
        expect_equal(seeded(f(wide, type = type, effect = effect, level = .9, n.mc = 1000)), r)
      }
      expect_equal(seeded(f(wide, effect = effect, level = .9, n.mc = 1000)), r)
      for (type in list("dop", "DOP", "prodclin", "asymp", "all", "other", c("MC", "dop"), NA)) {
        expect_error(f(wide, type = type, effect = effect), "not a product of two paths, so it has only .*\"MC\"")
      }
      expect_error(f(wide, effect = effect, n.mc = 1), "at least 2")
      expect_error(f(wide, effect = effect, level = 1), "level")
      expect_error(f(wide, effect = effect, df = 5), "`df` is not supported")
    }
  }
})

test_that("the coefficients of nde and total are found by name, each exactly once", {
  use_reference(means, offset_mean)
  p <- rev(seq_along(wide@estimates))
  draw <- function(object, effect) seeded(ci(object, effect = effect, n.mc = 1000))
  for (effect in c("nde", "total")) {
    want <- draw(wide, effect)
    expect_equal(draw(set_props(wide, estimates = wide@estimates[p]), effect), want)
    expect_equal(draw(set_props(wide, vcov = wide@vcov[p, ]), effect), want)
    expect_equal(draw(set_props(wide, vcov = wide@vcov[, p]), effect), want)
    for (name in c("c_prime", "b0", "m_C")) {
      e <- wide@estimates
      names(e)[names(e) == name] <- "other"
      expect_error(draw(set_props(wide, estimates = e), effect), "exactly once")
      for (side in 1:2) {
        V <- wide@vcov
        dimnames(V)[[side]][1] <- name
        expect_error(draw(set_props(wide, vcov = V), effect), "exactly once")
      }
    }
  }
})

test_that("nde and total stop when a coefficient or the effect disagrees with medfit", {
  use_reference(means, offset_mean)
  change <- function(name, by) {
    e <- wide@estimates
    e[[name]] <- e[[name]] + by
    set_props(wide, estimates = e)
  }
  for (effect in c("nde", "total")) {
    for (name in names(six)[1:4]) {
      expect_error(ci(change(name, .01), effect = effect), paste0("own value of: ", name))
    }
    for (name in c("b0", "m_C")) expect_error(ci(change(name, .01), effect = effect), paste0("own value of: ", effect))
    expect_error(ci(change("b0", NA), effect = effect), "own value of")
  }
  # Rounding grows with the terms, not with the effect: here c_prime, which cancels in the effect. Only that is allowed.
  big <- wide
  e <- big@estimates
  e[["c_prime"]] <- 1e6
  e[["b0"]] <- -1e6 / e[["theta3"]]
  big <- set_props(big, estimates = e, c_prime = 1e6, nde = nde_of(e), total_effect = nde_of(e) + nie_of(e))
  expect_lt(abs(big@nde), 10)
  for (effect in c("nde", "total")) {
    property <- if (effect == "nde") "nde" else "total_effect"
    off <- function(by) {
      S7::props(big, check = FALSE) <- stats::setNames(list(S7::prop(big, property) + by), property)
      ci(big, effect = effect, n.mc = 100)
    }
    expect_equal(off(5e-7)$Estimate, medfit_value(big, effect) + 5e-7)
    expect_error(off(1e-4), paste0("own value of: ", effect))
  }
})

test_that("the agreement with medfit does not depend on the units of the outcome", {
  use_reference(means, offset_mean)
  u <- 1e-9
  by <- c(a = 1, b = u, theta3 = u, c_prime = u, b0 = 1, m_C = 1)
  e <- wide@estimates
  V <- wide@vcov
  e[names(by)] <- e[names(by)] * by
  V[names(by), names(by)] <- V6 * outer(by, by)
  small <- set_props(wide,
    estimates = e, vcov = V, b_path = e[["b"]], interaction = e[["theta3"]], c_prime = e[["c_prime"]],
    nie = nie_of(e), pie = e[["a"]] * e[["b"]], nde = nde_of(e), total_effect = nde_of(e) + nie_of(e)
  )
  wrong <- small
  e[["theta3"]] <- 1.01 * e[["theta3"]]
  wrong <- set_props(wrong, estimates = e)
  for (effect in c("nie", "nde", "total")) {
    expect_equal(ci(small, effect = effect, type = "MC", n.mc = 100)$Estimate / u,
      S7::prop(small, if (effect == "total") "total_effect" else effect) / u
    )
    expect_error(ci(wrong, effect = effect), "own value of: theta3")
  }
})

test_that("an impossible covariance matrix stops for every effect that uses it", {
  use_reference(means, offset_mean)
  run <- function(change, effect) {
    V <- wide@vcov
    V[names(six), names(six)] <- change(V6)
    ci(set_props(wide, vcov = V), effect = effect, type = "MC", n.mc = 100)
  }
  fixed <- function(V, names) {
    V[names, ] <- V[, names] <- 0
    V
  }
  negative <- function(name) {
    function(V) {
      V <- fixed(V, name)
      V[name, name] <- -1e-7
      V
    }
  }
  for (effect in c("nde", "total")) {
    for (name in names(six)) expect_error(run(negative(name), effect), "positive semi-definite")
    # A coefficient without variance cannot vary with another one, also when the reference mean hides it.
    expect_error(run(function(V) {
      V <- fixed(V, c("b0", "m_C"))
      V["b0", "theta3"] <- V["theta3", "b0"] <- .1
      V
    }, effect), "positive semi-definite")
    # Each pair is possible, the three together are not
    expect_error(run(function(V) {
      three <- c("c_prime", "theta3", "b0")
      V[three, three] <- (diag(1.9, 3) - .9) * outer(six[three], six[three])
      V
    }, effect), "positive semi-definite")
    expect_no_error(run(identity, effect))
    # The same when other coefficients have much larger variances
    use_reference(means * c(1, 1e-7), offset_mean)
    V <- wide@vcov
    by <- c(1, 1, 1, 1, 1, 1e7)
    V[names(six), names(six)] <- fixed(V6, "c_prime") * outer(by, by)
    V["c_prime", "theta3"] <- V["theta3", "c_prime"] <- .001
    e <- wide@estimates
    e[["m_C"]] <- 1e7 * e[["m_C"]]
    big <- set_props(wide, estimates = e, vcov = V)
    expect_error(ci(big, effect = effect, n.mc = 100), "positive semi-definite")
    use_reference(means, offset_mean)
    # Rounding is no reason to stop
    expect_no_error(run(function(V) {
      V <- fixed(V, "theta3")
      V["theta3", "b0"] <- V["b0", "theta3"] <- 1e-18
      V
    }, effect))
  }
  for (effect in c("nie", "pie")) expect_error(run(negative("a"), effect), "positive semi-definite")
  expect_error(run(negative("theta3"), "nie"), "positive semi-definite")
})

test_that("a constraint on b + theta3 leaves it without variance, not with an unreadable error", {
  # b + theta3 is fixed: its variance is only rounding, of either sign
  for (size in 1:20 / 7) {
    V <- correlated@vcov
    V[k, k] <- 0
    V["a", "a"] <- .01
    V["b", "b"] <- V["theta3", "theta3"] <- size
    V["b", "theta3"] <- V["theta3", "b"] <- -size * (1 + 1e-15)
    f <- set_props(correlated, vcov = V)
    expect_error(ci(f), "type = 'mc'")
    expect_equal(seeded(ci(f, type = "MC", n.mc = 1e4))$SE, .1 * abs(sum(fit@estimates[c("b", "theta3")])),
      tolerance = .03
    )
  }
})

test_that("the covariance of all coefficients of nde and total must be finite and symmetric", {
  use_reference(means, offset_mean)
  for (effect in c("nde", "total")) {
    for (pair in list(c("a", "b"), c("b0", "m_C"), c("c_prime", "m_C"))) {
      shifted <- function(size) {
        V <- wide@vcov
        V[pair[1], pair[2]] <- V[pair[1], pair[2]] + size * six[[pair[1]]] * six[[pair[2]]]
        seeded(ci(set_props(wide, vcov = V), effect = effect, n.mc = 1e5))
      }
      # Rounding is accepted. It can flip the sign of an eigenvector in mvrnorm(), and so give other draws with the
      # same seed (seen on Linux at r-universe), so only the estimate is the same to the last digits.
      rounded <- shifted(1e-11)
      exact <- shifted(0)
      expect_equal(rounded$Estimate, exact$Estimate, tolerance = 1e-8)
      expect_equal(rounded$CI, exact$CI, tolerance = .02)
      expect_equal(rounded$SE, exact$SE, tolerance = .02)
      expect_error(shifted(1e-6), "covariance matrix of the coefficients must be finite and symmetric")
      expect_error(shifted(NaN), "finite and symmetric")
    }
  }
})

test_that("coefficients without variance give a finite interval for nde and total", {
  use_reference(means, offset_mean)
  without <- function(names) {
    V <- V6
    V[names, ] <- V[, names] <- 0
    V
  }
  run <- function(V, effect) {
    all_V <- wide@vcov
    all_V[names(six), names(six)] <- V
    seeded(ci(set_props(wide, vcov = all_V), effect = effect, n.mc = 2e4))
  }
  for (effect in c("nde", "total")) {
    for (fixed in c(as.list(names(six)), list(c("b0", "m_C")))) {
      V <- without(fixed)
      r <- run(V, effect)
      expect_true(all(is.finite(r$CI)))
      expect_equal(r$SE, moments(effect, V = V)[["sd"]], tolerance = .03, info = toString(fixed))
    }
    r <- run(without(names(six)), effect)
    expect_equal(unname(r$CI), rep(medfit_value(wide, effect), 2))
    expect_equal(r$SE, 0)
    # b0 and m_C vary, but the reference mean does not: its variance is only rounding, of either sign.
    V <- without(c("b0", "m_C"))
    exact <- moments(effect, V = V)[["sd"]]
    # At this size a negative one is too large for mvrnorm(), and a positive one too small to change the SE.
    for (size in 1:20 * 1e6 / 7) {
      u <- c(-means[["m_C"]], 1) * size
      V[c("b0", "m_C"), c("b0", "m_C")] <- outer(u, u)
      expect_equal(run(V, effect)$SE, exact, tolerance = .03)
    }
  }
})

test_that("a small variance of the reference mean is kept when its terms cancel", {
  # The variance of b0 + 1e7 * m_C is 1, next to terms of 1e14. With theta3 = 1 and the rest fixed, so is the SE.
  w <- c(b0 = 1, m_C = 1e7)
  use_reference(w)
  e <- wide@estimates
  e[c("theta3", "b0", "m_C")] <- c(1, 2, 0)
  V <- wide@vcov
  V[] <- 0
  V[names(w), names(w)] <- c(1e14 + 1, -1e7, -1e7, 1)
  f <- set_props(wide,
    estimates = e, vcov = V, interaction = 1, nde = nde_of(e, w, 0), total_effect = nde_of(e, w, 0) + nie_of(e)
  )
  for (effect in c("nde", "total")) {
    r <- seeded(ci(f, effect = effect, n.mc = 1e5))
    expect_equal(r$SE, 1, tolerance = .02)
    expect_equal(unname(r$CI), medfit_value(f, effect) + c(-1, 1) * stats::qnorm(.975), tolerance = .02)
  }
})

test_that("the variance of the reference mean has no rounding of its own", {
  # The variances of these sums are 1 and 2, below the last digit of the entries, in any order of the coefficients.
  A <- 2^53
  three <- matrix(c(2 * A, -A + 1, -A, -A + 1, 2 * A, -A, -A, -A, 2 * A), 3)
  for (o in list(1:3, 3:1, c(2, 3, 1))) expect_identical(.exact_quadratic(c(1, 1, 1), three[o, o]), 2)
  expect_identical(.exact_quadratic(c(1, 1e7), matrix(c(1e14 + 1, -1e7, -1e7, 1), 2)), 1)
  # (1 + 2^-30)^2 needs more digits than a double has
  expect_identical(.exact_sum_of_products(c(1 + 2^-30, -1, -1), c(1 + 2^-30, 1, 2^-29)), 2^-60)
  # Sizes near the largest double do not overflow in the split
  expect_identical(.exact_quadratic(1, matrix(2^1000)), 2^1000)
  expect_identical(.exact_quadratic(c(1, 1), 2^950 * matrix(c(2, -1, -1, 2), 2)), 2^951)
  top <- .Machine$double.xmax
  expect_identical(.exact_quadratic(c(1, 0), matrix(c(1, 0, 0, top), 2)), 1)
  expect_identical(.exact_quadratic(c(2^-512, 0), matrix(c(top, 0, 0, 1), 2)), top * 2^-1024)
  expect_identical(.exact_sum_of_products(c(2^-600, 2^600), c(2^600, 2^-600)), 2)
  expect_identical(.symmetric_vcov(diag(top, 2)), diag(top, 2))
  set.seed(2)
  R <- crossprod(matrix(stats::rnorm(25), 5))
  w <- stats::rnorm(5)
  expect_equal(.exact_quadratic(w, R), drop(w %*% R %*% w))
  expect_identical(.exact_quadratic(numeric(0), matrix(0, 0, 0)), 0)

  # The same matrix through ci(): with theta3 = 1 and the other paths fixed, the SE is that of the reference mean.
  w <- c(b0 = 1, m_C = 1, m_Z = 1)
  use_reference(w)
  e <- c(wide@estimates, m_Z = 0)
  e[c("theta3", "b0", "m_C")] <- c(1, 2, 0)
  V <- matrix(0, length(e), length(e), dimnames = list(names(e), names(e)))
  V[names(w), names(w)] <- three
  f <- set_props(wide,
    estimates = e, vcov = V, interaction = 1, nde = nde_of(e, w, 0), total_effect = nde_of(e, w, 0) + nie_of(e)
  )
  for (effect in c("nde", "total")) {
    r <- seeded(ci(f, effect = effect, n.mc = 1e5))
    expect_equal(r$SE, sqrt(2), tolerance = .02)
    expect_equal(unname(r$CI), medfit_value(f, effect) + c(-1, 1) * stats::qnorm(.975) * sqrt(2), tolerance = .02)
  }
})

test_that("a mediator in very different units gives the same nde and total", {
  use_reference(means, offset_mean)
  # M divided by u: a, b0 and m_C are divided by u, b and theta3 are multiplied by it
  for (u in c(1e-7, 1e7)) {
    by <- c(a = 1 / u, b = u, theta3 = u, c_prime = 1, b0 = 1 / u, m_C = 1 / u)
    e <- wide@estimates
    V <- wide@vcov
    e[names(by)] <- e[names(by)] * by
    V[names(by), names(by)] <- V6 * outer(by, by)
    scaled <- set_props(wide,
      estimates = e, vcov = V, a_path = e[["a"]], b_path = e[["b"]], interaction = e[["theta3"]]
    )
    use_reference(means, offset_mean / u)
    for (effect in c("nde", "total")) {
      r <- seeded(ci(scaled, effect = effect, n.mc = 1e5))
      exact <- moments(effect)
      expect_equal(r$SE, exact[["sd"]], tolerance = .015)
    }
  }
})

# Designs, each with the weights and constant that follow from its data
designs <- local({
  y <- stats::lm(Y ~ X * M + C, d5)
  d02 <- transform(d5, X = 2 * X)
  none <- stats::setNames(numeric(0), character(0))
  list(
    covariate = list(extract(y, m = stats::lm(M ~ X + C, d5)), means, 0),
    m_star = list(extract(y, m = stats::lm(M ~ X + C, d5), m_star = 1), means, 0),
    no_intercept = list(extract(y, m = stats::lm(M ~ 0 + X + C, d5)), means["m_C"], 0),
    no_weights = list(extract(y, m = stats::lm(M ~ 0 + X, d5)), none, 0),
    coded02 = list(extract(stats::lm(Y ~ X * M + C, d02), m = stats::lm(M ~ X + C, d02)), means, 0),
    weights = list(
      extract(stats::lm(Y ~ X * M + C, d5, weights = w), m = stats::lm(M ~ X + C, d5, weights = w)),
      c(b0 = 1, m_C = stats::weighted.mean(d5$C, d5$w)), 0
    )
  )
})

test_that("nde and total of fits of other designs agree with medfit", {
  for (label in names(designs)) {
    f <- designs[[label]][[1]]
    use_reference(designs[[label]][[2]], designs[[label]][[3]])
    delta <- quiet(stats::confint(f, parm = "effects"))
    for (effect in c("nde", "total")) {
      r <- seeded(ci(f, effect = effect, n.mc = 5e4))
      expect_identical(r$Estimate, medfit_value(f, effect), info = label)
      # medfit's delta-method interval is close, not equal
      expect_lt(max(abs(r$CI - delta[effect, ])) / diff(delta[effect, ]), .1, label = paste(label, effect))
    }
  }
})

test_that("medfit's own weights are the ones that these tests put in their place", {
  skip_without_accessor()
  offset <- extract(stats::lm(Y ~ X * M + C, d5), m = stats::lm(M ~ X + C + offset(o), d5))
  for (x in c(designs, list(offset = list(offset, means, offset_mean)))) {
    f <- x[[1]]
    expect_equal(.reference_mean_accessor()(f), list(weights = x[[2]], constant = x[[3]]))
    for (effect in c("nde", "total")) {
      real <- seeded(ci(f, effect = effect, n.mc = 1000))
      expect_identical(real$Estimate, medfit_value(f, effect))
      local({
        use_reference(x[[2]], x[[3]])
        expect_equal(real, seeded(ci(f, effect = effect, n.mc = 1000)))
      })
    }
  }
  # medfit gives nothing for a fit whose estimates were changed
  e <- offset@estimates
  e[["b0"]] <- e[["b0"]] + 1
  expect_error(ci(set_props(offset, estimates = e), effect = "nde"), "estimates were changed")
})

test_that("a lavaan MLR fit with a covariate far from 0 works for nde and total", {
  skip_if_not_installed("lavaan")
  d6 <- transform(d5, year = 2010 + as.numeric(scale(C)), XM = X * M)
  model <- "M ~ a*X + year\n Y ~ b*M + cp*X + t3*XM + year"
  # lavaan warns about the size of the smallest eigenvalue
  robust <- suppressWarnings(lavaan::sem(model, d6, estimator = "MLR", meanstructure = TRUE, fixed.x = FALSE))
  f <- quiet(medfit::extract_mediation(robust,
    treatment = "X", mediator = "M", outcome = "Y", interaction = "XM"
  ))
  # medfit 0.8.0 has only lavaan's name for the coefficient of the covariate
  year <- intersect(c("m_year", "M~year"), names(f@estimates))[1]
  w <- stats::setNames(c(1, mean(d6$year)), c("b0", year))
  # Delta-method intervals by hand: that of medfit 0.8.0 is hundreds of times too wide for this fit.
  e <- f@estimates
  coefs <- c("a", "b", "theta3", "c_prime", names(w))
  slopes <- list(nde = c(0, 0, sum(w * e[names(w)]), 1, e[["theta3"]] * w))
  slopes$total <- slopes$nde + c(e[["b"]] + e[["theta3"]], e[["a"]], e[["a"]], 0, 0, 0)
  delta <- t(vapply(c("nde", "total"), function(effect) {
    half <- stats::qnorm(.975) * sqrt(drop(slopes[[effect]] %*% f@vcov[coefs, coefs] %*% slopes[[effect]]))
    medfit_value(f, effect) + c(-half, half)
  }, numeric(2)))
  check <- function(f) {
    for (effect in c("nde", "total")) {
      r <- seeded(ci(f, effect = effect, n.mc = 5e4))
      expect_equal(r$Estimate, medfit_value(f, effect))
      expect_lt(max(abs(r$CI - delta[effect, ])) / diff(delta[effect, ]), .1)
    }
  }
  # lavaan's matrix is often asymmetric by rounding, but not on every platform, so set the size of it here: below the
  # tolerance for the coefficients, and far above it once b0 is part of the reference mean, whose SE is much smaller.
  V <- (f@vcov + t(f@vcov)) / 2
  se <- sqrt(diag(V))
  shift <- 1e-9 * se[["b0"]] * se[["theta3"]]
  se_ref <- sqrt(drop(w %*% V[names(w), names(w)] %*% w))
  expect_gt(shift / (se_ref * se[["theta3"]]), 1e-7)
  V["theta3", "b0"] <- V["theta3", "b0"] + shift
  rounded <- set_props(f, vcov = V)
  local({
    use_reference(w)
    check(f)
    check(rounded)
  })
  if (!is.null(.reference_mean_accessor())) {
    check(f)
    check(rounded)
  }
})

test_that("nde and total say what to do when there is no reference mean", {
  message_of <- function(effect, accessor, links = character()) {
    testthat::local_mocked_bindings(
      .reference_mean_accessor = function() accessor, .recorded_links = function(object) links, .package = "RMediation"
    )
    tryCatch(ci(wide, effect = effect), error = conditionMessage)
  }
  delta <- "confint(fit, parm = \"effects\")"
  never <- function(object) stop("the accessor was called")
  for (effect in c("nde", "total")) {
    missing <- message_of(effect, NULL)
    expect_match(missing, "medfit 0.29.0 or later", fixed = TRUE)
    expect_match(missing, "Please update medfit.*wrong when the mediator model has an offset")
    expect_match(missing, delta, fixed = TRUE)
    for (accessor in list(never, NULL)) {
      link <- message_of(effect, accessor, c("identity", "logit"))
      expect_match(link, "a logit link", fixed = TRUE)
      expect_match(link, delta, fixed = TRUE)
    }
    null <- message_of(effect, function(object) NULL, "identity")
    for (text in c("not linear", "standardized estimates", "data or estimates were changed", "older medfit",
                   "refit", "extract it again, unstandardized, with a current medfit")) {
      expect_match(null, text, fixed = TRUE)
    }
    expect_no_match(null, "confint", fixed = TRUE)
    for (m in c(missing, link, null)) expect_match(m, paste0("effect = \"", effect, "\""), fixed = TRUE)
  }
  # medfit's own interval, which two of the messages point to, has these effects
  expect_true(all(c("nde", "total") %in% rownames(quiet(stats::confint(fit, parm = "effects")))))
})

test_that("the accessor is medfit's own function, or NULL", {
  name <- "mediator_reference_mean"
  found <- .reference_mean_accessor()
  if (name %in% getNamespaceExports("medfit")) {
    expect_identical(found, getExportedValue("medfit", name))
  } else {
    expect_null(found)
  }
})

# --- outcome scale ----------------------------------------------------------------------------------------------

scale_warnings <- function(expr) {
  count <- 0
  withCallingHandlers(expr, rmediation_link_scale_warning = function(w) {
    count <<- count + 1
    invokeRestart("muffleWarning")
  })
  count
}

test_that("a link other than the identity gives one classed warning and the same numbers", {
  logistic <- extract(stats::glm(B ~ X + M + C, stats::binomial(), d))
  for (f in list(ci, ci_mediation_data)) {
    expect_warning(r <- f(logistic), "logit link", class = "rmediation_link_scale_warning")
    expect_equal(scale_warnings(f(logistic)), 1)
    expect_equal(r, ci(ProductNormal(
      mu = c(logistic@a_path, logistic@b_path), Sigma = unname(logistic@vcov[c("a", "b"), c("a", "b")])
    )))
  }
  loglink <- extract(stats::glm(P ~ X + M + C, stats::gaussian(link = "log"), d, start = c(0, 0, 0, 0)))
  expect_warning(ci(loglink), "log link", class = "rmediation_link_scale_warning")
  mediator <- extract(stats::glm(Y ~ X + B + C, stats::gaussian(), d),
    m = stats::glm(B ~ X + C, stats::binomial(), d), mediator = "B"
  )
  expect_warning(ci(mediator), "logit link", class = "rmediation_link_scale_warning")
})

test_that("linear fits give no warning", {
  expect_no_warning(ci(simple))
  expect_no_warning(ci(serial, n.mc = 500))
  expect_no_warning(ci(fit))
})

test_that("a serial fit warns once when medfit records the link, and is silent when it does not", {
  logistic <- serial_of(stats::glm(B ~ X + M + M2 + C, stats::binomial(), d))
  recorded <- S7::prop_exists(logistic, "equations")
  for (f in list(ci, ci_mediation_data, ci_serial_mediation_data)) {
    expect_equal(scale_warnings(f(logistic, n.mc = 500)), as.numeric(recorded))
  }
})

test_that("regmedint interaction fits: logistic warns, and the effect is medfit's", {
  skip_if_not_installed("regmedint")
  engine <- function(formula, ...) {
    args <- list(formula, M ~ X + C, data = d, treatment = "X", mediator = "M", engine = "regmedint", ...)
    suppressWarnings(quiet(do.call(medfit::fit_mediation, args)))
  }
  logistic <- engine(B ~ X * M + C, family_y = stats::binomial())
  linear <- engine(Y ~ X * M + C)
  recorded <- S7::prop_exists(linear, "equations")
  expect_warning(r <- ci(logistic), if (recorded) "logit link" else "does not record",
    class = "rmediation_link_scale_warning"
  )
  expect_equal(r$Estimate, logistic@nie)
  expect_equal(scale_warnings(ci(linear)), as.numeric(!recorded))
  # A medfit that does not record the link also lacks the accessor.
  for (effect in c("nde", "total")) {
    expect_error(ci(logistic, effect = effect), if (recorded) "a logit link" else "medfit 0.29.0 or later")
  }
})
