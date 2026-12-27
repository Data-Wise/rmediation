# Confidence Interval for MediationData Objects

Computes confidence intervals for the indirect effect from a medfit fit
using RMediation's methods (DOP, Monte Carlo, etc.). For a fit with a
treatment-by-mediator interaction, the direct and total effects are also
available.
[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) gives
the same result.

## Usage

``` r
ci_mediation_data(
  object,
  level = 0.95,
  type = "dop",
  n.mc = 1e+05,
  df = NULL,
  effect = "nie",
  ...
)

ci_serial_mediation_data(
  object,
  level = 0.95,
  type = "MC",
  n.mc = 1e+05,
  df = NULL,
  effect = "nie",
  ...
)
```

## Arguments

- object:

  A `MediationData`, `SerialMediationData` or `InteractionMediationData`
  object from the medfit package. `ci_mediation_data()` passes a serial
  fit on to `ci_serial_mediation_data()`. Other classes stop with an
  error.

- level:

  Confidence level (default 0.95 for 95% CI)

- type:

  Type of CI method: "dop" (Distribution of Product), "MC" (Monte
  Carlo), or "asymp" (asymptotic normal). A serial fit has only the
  Monte Carlo interval, which is its default; another type gives a
  warning. The effects `"nde"` and `"total"` of an interaction fit also
  have only `"MC"`, which is their default; another type is an error.

- n.mc:

  Number of Monte Carlo samples (for type = "MC")

- df:

  Degrees of freedom of the paths, for type = "MC" only: one value per
  path, in the order a, b (or a, d1, d2, ..., b), or named by path. Each
  path is then drawn from a t distribution instead of a normal one; see
  the section on t draws in
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md). The
  default, `NULL`, gives normal draws. For an interaction fit only
  `NULL` is allowed.

- effect:

  The effect to compute. An interaction fit has `"nie"`, the indirect
  effect `a * (b + theta3)`, and `"pie"`, the pure indirect effect
  `a * b`. With medfit 0.29.0 or later it also has `"nde"`, the natural
  direct effect, and `"total"`, the total effect. Other fits have only
  `"nie"`.

- ...:

  Additional arguments passed to underlying methods. An interaction fit
  accepts none.

## Value

A list with components:

- CI:

  The confidence interval (lower, upper)

- Estimate:

  Point estimate of the effect. For a simple fit it is the mean of the
  product, `a * b` plus the covariance of a and b (simulated for
  `type = "MC"`). For a serial fit it is the product of all paths, and
  for an interaction fit medfit's own value of the effect.

- SE:

  Standard error of the effect

- MC.Error:

  For `type = "MC"` with a simple or interaction fit: the simulation
  standard error of the mean of the simulated effects. For an
  interaction fit `Estimate` is not that mean.

For a simple fit, `type = "all"` gives a list with one such list for
each method.

A serial fit also has `type`, `level`, `n.mc` and `k`, the number of
paths between mediators; it has no `MC.Error`, and `type = "all"` gives
only the Monte Carlo result, with a warning. An interaction fit also has
`effect`, `type` and `level`, and `n.mc` for `type = "MC"`; it has no
`type = "all"`.

## Details

This method extracts the a and b path coefficients from the
MediationData object, along with their standard errors and covariance,
and computes confidence intervals using RMediation's methods.

The effect is for a treatment change from 0 to 1, whatever the coding of
the treatment, so code a two-group treatment as 0 and 1. For a treatment
coded 0 and 2, linear models without an interaction give half of the
effect between the groups. With an interaction this is not so: half of
the indirect effect between the groups is `a * (b + 2 * theta3)`, but
the result is `a * (b + theta3)`.

### Treatment-by-mediator interaction

With a treatment-by-mediator interaction `theta3`, the effects are those
of medfit for a treatment change from 0 to 1. `Estimate` is medfit's own
value. For `"asymp"` the interval is centered on the mean of the product
instead, so with correlated paths `Estimate` is not its midpoint.

The natural direct effect is `c_prime + theta3 * m_ref`, where `m_ref`
is the mean of the mediator at treatment 0, and the total effect is
`"nde"` plus `"nie"`. They are not products of two paths, so they have
only the Monte Carlo interval. Each draw takes all coefficients
together, and the total effect uses the same draw for both of its parts.
The means of the covariates, and of an offset, count as fixed, as in
medfit's standard errors by default.

Both effects need linear models and medfit 0.29.0 or later, which gives
`m_ref`; without it they stop. medfit has a delta-method interval for
them, `confint(fit, parm = "effects")`, but an older medfit can leave an
offset of the mediator model out of it.

Center each covariate that has a product with the treatment or the
mediator, such as `X:C`. The paths of medfit are those where the
covariate is 0, but `m_ref` uses its mean. Without centering, `"total"`
mixes the two and is not an average over the data; the same holds for
`"nde"` when the outcome model has a product such as `X:C`.

### Outcomes that are not linear

When a model of the fit has a link other than the identity, such as a
logistic outcome model, the effect is a product of coefficients on the
link scale and not a change in the mean of the outcome. A warning of
class `rmediation_link_scale_warning` says so. The numbers do not depend
on it. The effects `"nde"` and `"total"` stop instead. The warning can
only use what medfit records:

- A serial fit from medfit 0.21.3 does not record its link, and gives no
  warning.

- A lavaan model with an ordered outcome is probit, but medfit records
  it as linear, so it gives no warning.

- A regmedint fit from medfit 0.21.3 does not record its link, and gives
  the warning even if it is linear.

### What "exact" means

`"dop"` gives the quantiles of the product of two normal variables
without simulation error. The coverage of the interval is still
approximate: when both paths are 0, the 95% interval contains 0 much
more often than 95%.

### Method Options

- **"dop"**: Distribution of Product method. Uses the exact or
  approximate distribution of the product of two normal random
  variables. Recommended for most applications.

- **"MC"**: Monte Carlo simulation. Samples from the joint distribution
  of a and b to estimate the CI, of a and `b + theta3` for the `"nie"`
  of an interaction fit, or of all coefficients of `"nde"` and
  `"total"`. Use `n.mc` to control precision.

- **"asymp"**: Normal approximation with the mean and standard deviation
  of the product of two normals, so it is centered on a\*b plus the
  covariance of a and b (with `b + theta3` for b in the `"nie"` of an
  interaction fit). It is close to the delta method but not the same;
  for that, use
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) with
  a formula and `type = "asymp"`. Fast but may be inaccurate for small
  samples or non-normal distributions.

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

# With a treatment-by-mediator interaction: the natural direct effect
fit_xm <- lm(Y ~ X * M + C, data = mydata)
int_data <- extract_mediation(fit_m, model_y = fit_xm, treatment = "X", mediator = "M")
ci(int_data, effect = "nde")
} # }
```
