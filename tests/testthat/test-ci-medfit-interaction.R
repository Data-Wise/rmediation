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
    expect_error(f(fit, effect = "nde"), "effect = \"nde\" yet.*confint\\(fit, parm")
    expect_error(f(fit, effect = "total"), "effect = \"total\" yet")
    for (bad in list("NIE", "ni", NULL, c("nie", "pie"), 1)) expect_error(f(fit, effect = bad), "`effect` must be")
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
  expect_error(ci(logistic, effect = "nde"), "effect = \"nde\" yet")
})
