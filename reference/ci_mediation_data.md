# Confidence Interval for MediationData Objects

Computes confidence intervals for the indirect effect from a medfit
MediationData object using RMediation's methods (DOP, Monte Carlo,
etc.).

## Usage

``` r
ci_mediation_data(
  object,
  level = 0.95,
  type = "dop",
  n.mc = 1e+05,
  df = NULL,
  ...
)

ci_serial_mediation_data(
  object,
  level = 0.95,
  type = "MC",
  n.mc = 1e+05,
  df = NULL,
  ...
)
```

## Arguments

- object:

  A `MediationData` object from the medfit package, or a
  `SerialMediationData` object, which `ci_mediation_data()` passes on to
  `ci_serial_mediation_data()`. Other classes stop with an error.

- level:

  Confidence level (default 0.95 for 95% CI)

- type:

  Type of CI method: "dop" (Distribution of Product), "MC" (Monte
  Carlo), or "asymp" (asymptotic normal). A serial fit has only the
  Monte Carlo interval, which is its default; another type gives a
  warning.

- n.mc:

  Number of Monte Carlo samples (for type = "MC")

- df:

  Degrees of freedom of the paths, for type = "MC" only: one value per
  path, in the order a, b (or a, d1, d2, ..., b), or named by path. Each
  path is then drawn from a t distribution instead of a normal one; see
  the section on t draws in
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md). The
  default, `NULL`, gives normal draws.

- ...:

  Additional arguments passed to underlying methods

## Value

A list with components:

- CI:

  The confidence interval (lower, upper)

- Estimate:

  Point estimate of indirect effect (a\*b)

- SE:

  Standard error of indirect effect

- type:

  Method used for CI computation

## Details

This method extracts the a and b path coefficients from the
MediationData object, along with their standard errors and covariance,
and computes confidence intervals using RMediation's methods.

### Method Options

- **"dop"**: Distribution of Product method. Uses the exact or
  approximate distribution of the product of two normal random
  variables. Recommended for most applications.

- **"MC"**: Monte Carlo simulation. Samples from the joint distribution
  of a and b to estimate the CI. Use `n.mc` to control precision.

- **"asymp"**: Asymptotic normal approximation using the delta method.
  Fast but may be inaccurate for small samples or non-normal
  distributions.

## See also

[`ci`](https://data-wise.github.io/rmediation/reference/ci.md) for the
generic function,
[`MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
for the input class,
[`ProductNormal`](https://data-wise.github.io/rmediation/reference/ProductNormal.md)
for the underlying distribution class

## Examples

``` r
if (FALSE) { # \dontrun{
library(medfit)
library(RMediation)

# Fit mediation models
fit_m <- lm(M ~ X + C, data = mydata)
fit_y <- lm(Y ~ X + M + C, data = mydata)

# Extract mediation structure
med_data <- extract_mediation(fit_m,
  model_y = fit_y,
  treatment = "X", mediator = "M"
)

# Compute CI using Distribution of Product
ci(med_data, type = "dop")

# Compute CI using Monte Carlo
ci(med_data, type = "MC", n.mc = 10000)
} # }
```
