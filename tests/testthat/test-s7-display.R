test_that("ProductNormal display methods work", {
  mu <- c(0.5, 0.3)
  Sigma <- matrix(c(0.01, 0.002, 0.002, 0.01), 2, 2)
  pn <- ProductNormal(mu = mu, Sigma = Sigma)

  # Test print
  expect_output(print(pn), "ProductNormal Distribution")
  expect_output(print(pn), "Number of variables: 2")
  expect_output(print(pn), "Means:")
  expect_output(print(pn), "Covariance matrix:")

  # Test summary
  expect_output(summary(pn), "ProductNormal Distribution Summary")
  expect_output(summary(pn), "Standard Deviations:")
  expect_output(summary(pn), "Correlation Matrix:")

  # Test show
  expect_output(show(pn), "ProductNormal Distribution")
})

test_that("MBCOResult display methods work", {
  res <- MBCOResult(statistic = 10.5, df = 2, p_value = 0.005, type = "asymp")

  # Test print
  expect_output(print(res), "MBCO Test Result")
  expect_output(print(res), "Test type: asymp")
  expect_output(print(res), "Chi-squared statistic:")
  expect_output(print(res), "P-value:")
  expect_output(print(res), "Significance:")

  # Test summary
  expect_output(summary(res), "MBCO Test Summary")
  expect_output(summary(res), "Model-Based Constrained Optimization")
  expect_output(summary(res), "Interpretation:")

  # Test show
  expect_output(show(res), "MBCO Test Result")

  # Test significance levels
  res_ns <- MBCOResult(statistic = 1.5, df = 2, p_value = 0.47, type = "asymp")
  expect_output(print(res_ns), "ns \\(not significant\\)")

  res_sig <- MBCOResult(statistic = 15.5, df = 2, p_value = 0.0004, type = "asymp")
  expect_output(print(res_sig), "\\*\\*\\* \\(p < 0.001\\)")
})

test_that("summary(ProductNormal) prints tables with the coefficient names", {
  V <- matrix(c(.01, .005, .005, .04), 2)
  shown <- function(mu) trimws(gsub(" +", " ", capture.output(summary(ProductNormal(mu = mu, Sigma = V)))))
  after <- function(out, title, n) out[match(title, out) + seq_len(n)]

  out <- shown(c(a = .4, b = .5))
  expect_equal(after(out, "Means:", 3), c("Variable Mean", "a 0.4", "b 0.5"))
  expect_equal(after(out, "Standard Deviations:", 3), c("Variable SD", "a 0.1", "b 0.2"))
  expect_equal(after(out, "Correlation Matrix:", 3), c("a b", "a 1.00 0.25", "b 0.25 1.00"))
  expect_false(any(grepl("$", out, fixed = TRUE))) # not a raw list

  # a coefficient without a name is shown by its position
  expect_equal(after(shown(c(.4, .5)), "Means:", 3), c("Variable Mean", "V1 0.4", "V2 0.5"))
  expect_equal(after(shown(c(a = .4, .5)), "Correlation Matrix:", 3), c("a V2", "a 1.00 0.25", "V2 0.25 1.00"))
  expect_equal(after(shown(stats::setNames(c(.4, .5), c(NA, "b"))), "Means:", 3), c("Variable Mean", "V1 0.4", "b 0.5"))

  pn <- ProductNormal(mu = c(a = .4, b = .5), Sigma = V)
  expect_output(res <- withVisible(summary(pn)))
  expect_false(res$visible)
  expect_identical(res$value, pn)
})
