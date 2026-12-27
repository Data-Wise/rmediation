# What Changed Since 1.6.1

CRAN served RMediation 1.6.1 until 1.11.3 reached CRAN on 2026-12-01;
releases 1.7.0 to 1.11.2, and so far 1.12.0 to 1.13.0, are on GitHub
only (see [Reporting RMediation in a
Paper](https://data-wise.github.io/rmediation/articles/reporting.md) for
how to install a tag). This page lists what can change a number you
already have or break code you already wrote. The
[News](https://data-wise.github.io/rmediation/news/index.md) page has
every change by version; this page does not repeat the bug fixes that
only affect rare inputs.

## 1. Results that changed

Re-run anything you computed with 1.6.1 if it falls under one of these.

| Version | What changed | Who is affected |
|----|----|----|
| 1.7.0 | [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md) now integrates with Gauss-Legendre quadrature by default (`method = "gauss"`). The earlier adaptive integrator (`method = "hcubature"`, still available) returned wrong values on ill-conditioned covariance, silently. | Anyone using [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md), `ProductNormal3`, or [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on three-factor products, above all with highly correlated estimates. Well-conditioned input agrees to about `1e-6`. |
| 1.8.0 | The CDF of the product of two normals is exact at `|rho| = 1`, and no longer collapses at large standardized means ([`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md), [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md), [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)). | `|rho| = 1`, or paths with a large estimate relative to its standard error. |
| 1.8.0 | Point masses use the right-continuous CDF: [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md) returned `0.5` at `q == 0` for a product identically zero; it now returns `1`. | Zero-variance inputs. |
| 1.8.0 | `medci(type = "mc")` reports `MC.Error` as `SE / sqrt(n.mc)`; it was `SE / n.mc`. Intervals and estimates did not change. | Anyone reading `MC.Error`. |
| 1.9.0 | `ci(type = "asymp")` names its interval by its confidence level (`95% CI` at the default). It was `97.5% CI`. The interval itself was always correct. | Code that indexes the result by the old name. |
| 1.9.0 | [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md) and [`dprodnormal3()`](https://data-wise.github.io/rmediation/reference/dprodnormal3.md) no longer return `0`, `NA` or a silently low density when a mean is very large relative to its standard error. | Large `mu / se`. |

Three of these you can see directly:

``` r

# 1.6.1 returned about 8e-7 here; the correct value is about 0.507
pprodnormal(400, mu.x = 20, mu.y = 20, se.x = 1, se.y = 1)
#> [1] 0.5070403

# a product identically equal to 0 is at or below 0 with probability 1
pprodnormal3(0, mean = c(0, 0, 0), cov = matrix(0, 3, 3))
#> [1] 1

# the interval is labeled by its confidence level
names(ci(c(a = 0.5, b = 0.6), diag(c(0.08, 0.04)^2), ~ a * b, type = "asymp"))
#> [1] "95% CI"   "Estimate" "SE"
```

## 2. Code that may stop working

- **`medci_prototype()` is removed** (1.8.0). It shipped in 1.6.1 as an
  exported prototype that nothing in the package called. Use
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
  or [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on
  a `ProductNormal`; they return the same intervals.
- **[`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  rejects an invalid covariance** (1.8.0): one that is not finite and
  positive semidefinite, including negative variances at very different
  scales. It used to clamp negative variances to zero.
- **[`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  is stricter** (1.8.0). It checks the constraints of `h0` and `h1` at
  the fitted solution and signals classed conditions
  (`RMediation_h0_refit`, `RMediation_constraint_not_enforced`,
  `RMediation_h0_refit_failed` and others; the [Quick
  Reference](https://data-wise.github.io/rmediation/articles/refcard.md)
  lists them). `type = "parametric"` now checks every bootstrap
  replicate like `type = "semi"` does, and stops with
  `RMediation_bootstrap_infeasible` when it cannot repair one, where it
  used to let a bad replicate into the null distribution. Equal-df and
  reversed model pairs are rejected.
- **Defined parameters in `ci(<lavaan>)`** used to stop the whole call
  on a `:=` that uses another `:=`, and on a product of three or more
  coefficients under most `type` values. They now return a result
  (1.10.0); see below.

## 3. New since 1.6.1

| Version | Addition |
|----|----|
| 1.8.0 | [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md) and [`dprodnormal3()`](https://data-wise.github.io/rmediation/reference/dprodnormal3.md), the exact densities of the product of two and three normals |
| 1.8.0 | [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md) and [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md) accept vectors |
| 1.8.0 | [`mbco_product_null()`](https://data-wise.github.io/rmediation/reference/mbco_product_null.md): an exact test of `a*b = 0` that cannot land on the wrong branch |
| 1.8.0 | [`ml_omitted_confounder()`](https://data-wise.github.io/rmediation/reference/ml_omitted_confounder.md): sensitivity of two-level 1-1-1 mediation to an omitted confounder |
| 1.8.0 | `mbco(h0, h1, type = "asymp")` on two medfit `SEMFit` fits (needs medfit 0.8.0 or later) |
| 1.10.0 | `@provenance` on [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md) results: versions, test type, bootstrap size, [`RNGkind()`](https://rdrr.io/r/base/Random.html) and run time (the seed is not recorded) |
| 1.10.0 | `ci(<lavaan>)` resolves a `:=` built from other `:=` and handles products of three or more coefficients |

The defined-parameter rules in 1.10.0 are easiest to see on a small fit:

``` r

set.seed(2)
d <- data.frame(x = rnorm(300))
d$m <- 0.5 * d$x + rnorm(300)
d$y <- 0.4 * d$m + 0.2 * d$x + rnorm(300)
fit <- lavaan::sem("m ~ a*x\n y ~ b*m + cp*x\n ab := a*b\n abx := ab*a", d)
res <- suppressWarnings(ci(fit, type = "MC", n.mc = 5000))
names(res)
#> [1] "ab"  "abx"
```

`abx := ab*a` is `a*b*a`, a product that repeats a coefficient. Releases
up to 1.10.0 stop on it for every `type` except `"MC"`; 1.11.0 gives it
a Monte Carlo interval with a warning when you chose another `type`.

## 4. New in 1.11.0

See the 1.11.0 entry on the
[News](https://data-wise.github.io/rmediation/news/index.md) page.

- A coefficient repeated inside a product of three or more factors gets
  a Monte Carlo interval instead of an error.
- [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  accepts a vector of `q`, like the other distribution functions, and
  takes `lower.tail`; with `lower.tail = FALSE` it integrates the upper
  tail directly, so far tails are resolved (use a `tol` well below the
  probability you want).
- [`qprodnormal3()`](https://data-wise.github.io/rmediation/reference/qprodnormal3.md)
  is new: the quantile of the product of three normals, both tails.
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  on a `ProductNormal3` uses the same routine and now returns `-Inf` and
  `Inf` at `p = 0` and `p = 1`.
- [`?ci`](https://data-wise.github.io/rmediation/reference/ci.md) now
  documents the `p` element of the Monte Carlo result (a sign
  proportion, not a null test).

## 5. New in 1.11.1

See the 1.11.1 entry on the
[News](https://data-wise.github.io/rmediation/news/index.md) page. It
fixes bugs only.

- [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md) on
  a `ProductNormal3` with `lower.tail = FALSE` integrates the upper tail
  directly, and
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) use the
  object’s integration `method`.
- [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  on a `ProductNormal` accepts a vector of probabilities.
- `ci(mu = ..., Sigma = ...)` stops with a message saying to pass the
  estimates by position;
  [`?ci`](https://data-wise.github.io/rmediation/reference/ci.md) lists
  the numeric-form arguments.

## 6. New in 1.11.2

RMediation installs and loads with S7 1.0.0, including after upgrading
S7 from 0.2.2. See the
[News](https://data-wise.github.io/rmediation/news/index.md) page for
the compatibility fix.

## 7. New in 1.11.3

A maintenance release: no function changes and no result changes.
`Suggests` now asks for medfit 0.8.0 or later (the SEMFit
[`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
route needs it, and medfit 0.21.3 is on CRAN), the package build no
longer picks up local assistant folders, and the site has a “Where to
start” page. See the
[News](https://data-wise.github.io/rmediation/news/index.md) page.

## 8. New in 1.12.0

[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md),
[`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
and
[`ci_serial_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
take `df` for Monte Carlo intervals, so each coefficient can be drawn
from a t distribution with its own degrees of freedom. Without `df`,
results are the same as in 1.11.3, with one exception:
[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on a
lavaan fit with a `quant` formula ignored `type` and `n.mc` and always
gave a Monte Carlo interval; it now uses them, so `type = "asymp"` gives
the asymptotic interval. Where `df` does not apply, for example with
another interval type, it now stops with an error; earlier versions
ignored it silently. See recipe 5 of the
[Cookbook](https://data-wise.github.io/rmediation/articles/cookbook.md)
and [`?ci`](https://data-wise.github.io/rmediation/reference/ci.md).

`citation("RMediation")` now returns the 2011 article; it returned
nothing before.

## 9. Fixed in 1.12.1

Matching a named `df` to the coefficients failed when both were only
partly named, as in `mu = c(a = .4, .5)` with `df = c(a = 4, 2)`: the
coefficient without a name was drawn from a normal distribution and its
degrees of freedom were ignored.
[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) now
stops and asks for a name for every value, or for a `df` without names.
**If you used 1.12.0 with a partly named `df`, rerun that interval.**
Fully named and unnamed `df` give the same results as in 1.12.0.

The functions that refuse `df`, such as
[`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md) and
[`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
no longer evaluate your other extra arguments, so a trailing comma in a
call works again, as in 1.11.3.

## 10. Fixed in 1.12.2

**[`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
could return a wrong indirect effect without a warning, in every release
from 1.5.0 to 1.12.1, including 1.11.3 on CRAN.** It did not check which
kind of medfit object it was given:

- A **serial** fit gave `a * b` and left out the paths between the
  mediators. It now gives the whole chain.
- An **interaction** fit gave `a * b` and left out the
  treatment-by-mediator interaction. It now stops and shows how to get
  the estimate and its interval.

Rerun any such call. If you stay on 1.11.3, use
[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on a
serial fit, which was always right. Simple fits were right and give the
same numbers.

A serial fit has only a Monte Carlo interval. Asking for another `type`,
which was silently ignored, now gives a warning.

[`summary()`](https://rdrr.io/r/base/summary.html) of a `ProductNormal`
now prints tables with the coefficient names; it printed raw lists
before.

## 11. New in 1.13.0

[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) and
[`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
give intervals for a medfit fit with a treatment-by-mediator
interaction: `effect = "nie"` (the default), `"pie"`, `"nde"` and
`"total"`. The last two need medfit 0.29.0 or later, which is on GitHub
only so far. See the
[Cookbook](https://data-wise.github.io/rmediation/articles/cookbook.md),
recipe 9.

Two calls that ran before now stop or warn; the numbers do not change:

- For a simple or serial fit, `effect` must be `"nie"`. It was ignored
  before, so `ci(fit, effect = "nde")` returned the indirect effect.
  **Rerun any such call.**
- A fit with a link other than the identity, such as a logistic outcome
  model, gives a warning: the effect is a product of coefficients on the
  link scale.

`type = "asymp"` gave `NaN` for a `ProductNormal` or a medfit fit when
one factor has no variance. It now gives the interval.

## Which version to cite

Report the tag you ran, not `dev`: [Reporting RMediation in a
Paper](https://data-wise.github.io/rmediation/articles/reporting.md)
lists what to record, and the [Quick
Reference](https://data-wise.github.io/rmediation/articles/refcard.md)
has the one-page summary of functions and result shapes.
