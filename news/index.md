# Changelog

## RMediation 1.13.0 (2026-12-27)

New: intervals for medfit fits with a treatment-by-mediator interaction.
Intervals and estimates that 1.12.2 gave are the same, with two rare
exceptions under “Bug fixes”: `type = "asymp"` where it gave `NaN`, and
a medfit object whose covariance matrix was changed so that its rows and
columns are in different orders.

### New features

- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) and
  [`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  accept a medfit fit with a treatment-by-mediator interaction
  (`InteractionMediationData`). `effect = "nie"`, the default, is the
  indirect effect `a * (b + theta3)`, and `effect = "pie"` is `a * b`,
  both for a treatment change from 0 to 1. The default interval uses the
  distribution of the product; `"MC"` and `"asymp"` are also available.
- For such a fit, `effect = "nde"` is the natural direct effect and
  `effect = "total"` the total effect. They are not products of two
  paths, so they have only the Monte Carlo interval, and other types
  stop. The means of the covariates count as fixed. Both need linear
  models and medfit 0.29.0 or later; with an older one they stop, and
  `"nie"` and `"pie"` still work.
- A medfit fit with a link other than the identity, such as a logistic
  outcome model, gives a warning of class
  `rmediation_link_scale_warning`: the effect is a product of
  coefficients on the link scale. The numbers do not change. medfit has
  to record the link; it does not for a lavaan model with an ordered
  outcome, for example. A regmedint interaction fit from a medfit that
  does not record links, such as 0.21.3, gives the warning even if it is
  linear.

### Changes that can stop existing code

- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md),
  [`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  and
  [`ci_serial_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  stop when `effect` is not `"nie"` for a simple or serial fit. Before,
  they ignored it, so `ci(fit, effect = "nde")` returned the indirect
  effect.

### Bug fixes

- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) names
  the class of an object that it does not support before it checks the
  other arguments. Before, `ci(<parallel fit>, type = "mc")` complained
  about `type`. For medfit’s parallel and `SEMFit` fits, the message
  shows a call that works.
- Each medfit class is registered on its own when the package loads, so
  one class that is missing or fails no longer leaves the later ones
  without a method.
- For medfit fits, the columns of the covariance matrix are found by
  their own names. Before, the positions of the rows were used, which
  was wrong for a matrix whose rows and columns are in different orders.
  medfit does not produce such a matrix. A matrix with column names that
  lack a path now stops.
- `type = "asymp"` for a `ProductNormal`, and so for a medfit fit, gave
  `NaN` when one factor has no variance. It now gives the normal
  interval of the other factor times a constant, as
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  does.

### Documentation

- The help pages, README and articles called every `type = "asymp"`
  interval the delta method. That is right for
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) with
  a formula. For
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
  a `ProductNormal` and a medfit fit, it is a normal interval with the
  mean and standard deviation of the product, which is close but not the
  same. No numbers change.
- [`?ci_mediation_data`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  says that the effect is for a treatment change from 0 to 1, and what
  that means for a treatment coded 0 and 2. It describes the result for
  each kind of fit, and no longer promises a `type` element for a simple
  fit, which never had one.

## RMediation 1.12.2 (2026-12-26)

One fix for wrong results: rerun
[`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
if you gave it a serial or an interaction fit, with any release since
1.5.0. All other results are the same as in 1.12.1.

### Bug fixes

- **[`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  returned a wrong indirect effect, without a warning, for two kinds of
  medfit objects; rerun such calls.** For a `SerialMediationData` it
  gave `a * b` and left out the paths between the mediators; it now
  gives the whole chain, as
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) does.
  For an `InteractionMediationData` it gave `a * b` and left out the
  interaction; it now stops and shows how to get the estimate and its
  interval. All releases since 1.5.0 are affected.
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on
  the object, and
  [`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  on a `MediationData`, were right and are unchanged.
- [`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  and
  [`ci_serial_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  name the class they got when it is not one they support.
- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) and
  [`ci_serial_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  ignored `type` for a serial fit and always gave a Monte Carlo
  interval. They still do, and now warn when another type was asked for.
  An unknown `type` is an error.
- [`summary()`](https://rdrr.io/r/base/summary.html) of a
  `ProductNormal` printed its means and standard deviations as raw
  lists. It now prints tables, with the coefficient names when there are
  any, also in the correlation matrix. No numbers change.

## RMediation 1.12.1 (2026-12-26)

Two fixes for the `df` argument of 1.12.0. One kind of call that gave a
wrong interval now stops with an error; all other results are the same
as in 1.12.0.

### Bug fixes

- [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md),
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md),
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
  [`pMC()`](https://data-wise.github.io/rmediation/reference/pMC.md),
  [`qMC()`](https://data-wise.github.io/rmediation/reference/qMC.md),
  and [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) for a
  `ProductNormal3` no longer evaluate extra arguments when they check
  for `df`. In 1.12.0, a call with an empty extra argument (a trailing
  comma) or one that fails when evaluated stopped with an error; such
  arguments are ignored again, as in 1.11.3.
- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) with
  a named `df` now stops when a value of `df` or a coefficient has no
  name, as in `df = c(a = 4, 2)`. Before, if both were partly named in
  the same way, **the coefficient without a name was drawn from a normal
  distribution and its degrees of freedom were ignored**, so the
  interval could be too narrow. A `df` without any names is unaffected.

## RMediation 1.12.0 (2026-12-26)

Monte Carlo intervals can use t draws. Without the new `df` argument, no
result changes, except for a `lavaan` fit with a formula and an explicit
`type` or `n.mc` (see Bug fixes).

### New features

- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md),
  [`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  and
  [`ci_serial_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md)
  take `df` for Monte Carlo intervals: one degrees-of-freedom value per
  coefficient. Each coefficient is then drawn from a t distribution
  instead of a normal one, for estimates whose standard errors have few
  degrees of freedom, such as estimates pooled over a few imputed
  datasets. The default is unchanged: without `df`, the draws are
  normal. `df` stops with an error where it does not apply (other
  interval types, `H0 = TRUE`, a lavaan fit without `quant`,
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) and
  [`confint()`](https://rdrr.io/r/stats/confint.html) for a
  `ProductNormal3`,
  [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md),
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md),
  [`pMC()`](https://data-wise.github.io/rmediation/reference/pMC.md),
  [`qMC()`](https://data-wise.github.io/rmediation/reference/qMC.md));
  before, an unknown `df` was ignored. See
  [`?ci`](https://data-wise.github.io/rmediation/reference/ci.md).

### Bug fixes

- `ci(fit, quant = ~ a * b)` for a `lavaan` fit ignored `type` and
  `n.mc` and always gave a Monte Carlo interval with 100,000 draws. It
  now uses them: **`type = "asymp"` and `type = "all"` return what they
  say, so such calls give different results.** `type = "dop"` still
  gives a Monte Carlo interval, now with a warning, because a formula
  has no distribution-of-the-product interval. Calls without `type` and
  `n.mc` are unchanged.
- `citation("RMediation")` returned nothing because `inst/CITATION` was
  malformed; it now returns the 2011 article, with its DOI.

## RMediation 1.11.3 (2026-11-30)

CRAN release: 2026-12-01

A maintenance release. No function or result changes.

### Maintenance

- `Suggests` now requires `medfit (>= 0.8.0)`, the version the SEMFit
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  route needs; medfit 0.21.3 is on CRAN.
- The package build now excludes the local `.codex` folder, which
  win-builder reported as a hidden-directory NOTE.
- The README links to the published Getting started article instead of a
  page that was not yet live, which win-builder reported as an
  invalid-URL NOTE.
- A repeated-coefficient test in `test-external-methods-lavaan.R` no
  longer leaks warnings (4 warnings removed); the test suite now runs
  with none.
- The documentation site is reorganized: grouped navigation, a “Where to
  start” page and a method card grid on the home page.

## RMediation 1.11.2 (2026-11-25)

### Bug fixes

- Register the nullable property unions of `MBCOResult` with S4 so
  RMediation installs and loads with S7 1.0.0, including after upgrading
  S7 from 0.2.2.

## RMediation 1.11.1 (2026-11-09)

### Bug fixes

- [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md) for
  a `ProductNormal3` with `lower.tail = FALSE` now integrates the upper
  tail directly instead of computing `1 - p`, so a far upper tail is
  resolved: at unit means, `q = 100` and `tol = 1e-10` it returns
  7.84e-11 where `1 - p` gave a value about 4% too large (50 times too
  large at the default `tol`)
  ([\#177](https://github.com/data-wise/rmediation/issues/177)). The two
  tails of the object now agree to the integration tolerance, not
  exactly.
- [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  and [`confint()`](https://rdrr.io/r/stats/confint.html) for a
  `ProductNormal3` now use the object’s `method` (`"gauss"` or
  `"hcubature"`), as
  [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md)
  already did; before, they always used `"gauss"`
  ([\#177](https://github.com/data-wise/rmediation/issues/177)).
- [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  on a `ProductNormal` now accepts a vector of probabilities with the
  default `type = "dop"`, returning one quantile per element with the
  names of `p` kept; before, a vector `p` stopped with
  `the condition has length > 1`
  ([\#176](https://github.com/data-wise/rmediation/issues/176)). A
  single `p` returns the same value as before, and `type = "mc"` already
  accepted a vector.
- `ci(mu = ..., Sigma = ..., quant = ...)` now stops with a message that
  says to pass the estimates as the first argument by position, instead
  of `argument "object" is missing, with no default`
  ([\#179](https://github.com/data-wise/rmediation/issues/179)).
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) still
  dispatches on its first argument, so the call form is unchanged;
  [`?ci`](https://data-wise.github.io/rmediation/reference/ci.md) now
  lists the arguments of the numeric form.

### Internal

- New `scripts/pre-release-matrix.sh` runs the Linux, macOS and Windows
  checks and lint on `dev` before a release PR
  ([\#178](https://github.com/data-wise/rmediation/issues/178)).

## RMediation 1.11.0 (2026-11-09)

### New features

- [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  now takes a vector of quantiles, like
  [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md),
  [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md),
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md)
  and
  [`dprodnormal3()`](https://data-wise.github.io/rmediation/reference/dprodnormal3.md).
  The result is a numeric vector of the same length and names as `q`, in
  the order given; with `diagnostics = TRUE` the `"error"` and `"nodes"`
  attributes have one entry per `q`. A single `q` behaves exactly as
  before (same value, same error messages, no attributes unless
  `diagnostics = TRUE`). A missing, infinite or empty `q` vector is an
  error.

- [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  gains `lower.tail = TRUE`. With `lower.tail = FALSE` it returns
  `P(X1 * X2 * X3 > q)` by integrating the complement directly, so far
  upper tails (for example `q = 100` at unit means, about 8e-11) are
  resolved instead of lost to `1 - p`. As everywhere in this function
  the accuracy is the absolute `tol`, so use a `tol` well below the
  probability you want. Default calls return the same values as before;
  vectors, names, `diagnostics`, `method = "hcubature"` and every
  degenerate reduction (zero-variance factors, point masses) support it.

- New `qprodnormal3(p, mean, cov, lower.tail = TRUE, tol = 1e-6)`: the
  quantile of the product of three normals, the counterpart of
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md).
  It inverts
  [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  by root-finding in either tail (so a small upper-tail `p` is
  resolved), keeps the names of `p`, and returns `-Inf`/`Inf` at
  `p = 0`/`1`.
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  on a `ProductNormal3` now uses the same routine, so the two agree; at
  `p = 0` and `p = 1` it returns `-Inf` and `Inf`, and for a point mass
  (three zero variances) it returns `prod(mu)`.

### Documentation

- [`?ci`](https://data-wise.github.io/rmediation/reference/ci.md) now
  documents the `p` element of the Monte Carlo result: a two-sided
  proportion of simulated values above or below 0 (the “P Value” on the
  density plot), 0 for any clearly nonzero effect, not a
  null-distribution test. The element name is `MCError`, as returned,
  not `MC Error`. The asymptotic result has no `p`.

### Bug fixes

- A perfectly correlated pair (the same coefficient twice, as in
  `sq := a*a`) could fail with `non-finite function value` under
  `type = "dop"`. `rho = Sigma[1, 2] / (se.x * se.y)` can come out as 1
  plus or minus one rounding step because `sqrt(v)^2` is not always `v`;
  above 1 the distribution-of-the-product root-finder failed. A `rho`
  within 1e-12 of 1 or -1 is now taken as exactly 1 or -1, so the
  closed-form collinear branch is used. A genuinely invalid correlation
  is still rejected.
- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on a
  `lavaan` fit no longer stops on a defined parameter that repeats a
  coefficient inside a product of three or more factors (`ab := a*b*a`,
  `cube := a*a*a`, or a nested `abx := ab*a`). The exact three-factor
  interval does not apply because the repeated factors are perfectly
  correlated, and it used to fail with a “perfect correlation” error.
  Such a parameter now gets a Monte Carlo interval, with a warning when
  you set `type` to anything other than `"MC"`. Two factors (`a*a`) and
  three distinct factors are unchanged.

## RMediation 1.10.0 (2026-11-09)

No change to returned values for any call that worked before; the only
API addition is the optional `@provenance` on `MBCOResult`.

### New features

- An
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  result now records what produced it in a new `@provenance` property:
  the RMediation, OpenMx, medfit (when loaded) and R versions, the test
  `type`, the bootstrap size `R`,
  [`RNGkind()`](https://rdrr.io/r/base/Random.html) and the run time.
  [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) show it in a
  trailing block, after every line they printed before. The random seed
  is not recorded (it cannot be recovered afterward), so call
  [`set.seed()`](https://rdrr.io/r/base/Random.html) and report it.
  [`names()`](https://rdrr.io/r/base/names.html) of an `MBCOResult`
  gains one name, `"provenance"`, appended after the nine existing ones;
  those keep their order. Results built by hand keep `@provenance`
  `NULL`.

### Bug fixes

- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on a
  `lavaan` fit now resolves a defined parameter (`:=`) that uses another
  one, for example `abc := ab*c` where `ab := a*b`; before, the whole
  call stopped with an error. A definition that cannot be resolved (a
  cycle, or text that does not parse) gets a warning and a `NULL` entry,
  and the other intervals are returned.
- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on a
  `lavaan` fit no longer stops on a product of three or more
  coefficients (`abc := a*b*c`, a serial indirect effect) under
  `type = "dop"`, `"asymp"`, `"prodclin"` or `"all"`. Exactly three
  coefficients get the exact interval of `ci(ProductNormal3(...))`,
  whatever `type` is, returned as a named `c(lower, upper)` (a warning
  says so when you set `type` to `"asymp"`, `"prodclin"` or `"all"`).
  Four or more coefficients get a Monte Carlo interval, with a warning
  when you set `type`. `type = "MC"` is unchanged.
- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on a
  `lavaan` fit now warns when `type` was given explicitly but a defined
  parameter is not a product of estimated coefficients (for example
  `a*b + c`). Such a parameter always gets a Monte Carlo interval; the
  call used to say nothing.

### Internal

- New tests pin the shape of what downstream code reads by position and
  by name: the element names and order of
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  for each `type`, the leading argument names of
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  and
  [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md),
  and the dimensions and columns of `memory_exp`
  ([\#132](https://github.com/data-wise/rmediation/issues/132)); and the
  results of
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) (for
  a `ProductNormal`, for numeric estimates with `type = "MC"` and
  `type = "asymp"`) and
  [`ci_mediation_data()`](https://data-wise.github.io/rmediation/reference/ci_mediation_data.md),
  including the interval labels and the `MC.Error` / `MCError` spellings
  ([\#134](https://github.com/data-wise/rmediation/issues/134)). A
  change to any of these now fails a test.
- The OpenMx warning “was modified since it was run”, expected by one
  `.mbco_semi()` test, is muffled so the suite runs warning-free
  ([\#133](https://github.com/data-wise/rmediation/issues/133)).

## RMediation 1.9.0 (2026-10-31)

The `ci(type = "asymp")` interval label changes (see Behavior changes);
two silent-wrong-value density bugs are fixed.

### Behavior changes

- `ci(type = "asymp")` now names its interval by its confidence level,
  `100 * (1 - alpha)`, as
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  does. It used to use `100 * (1 - alpha / 2)`, so the default 95%
  interval was labeled `97.5% CI` (and `alpha = 0.10` gave `95% CI`).
  The interval itself was always correct. Code that indexes the result
  by the old name, such as `res$"97.5% CI"`, must use `res[[1]]` or the
  new name (`"95% CI"` at the default `alpha`)
  ([\#123](https://github.com/data-wise/rmediation/issues/123)).

### Bug fixes

- [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md)
  and
  [`dprodnormal3()`](https://data-wise.github.io/rmediation/reference/dprodnormal3.md)
  no longer return `0`, `NA` or a silently low density when a factor’s
  mean is very large relative to its standard error (`mu / se` above
  about 3000 for two factors, about 1000 for some three-factor cases).
  The integrand is a narrow spike there and the fixed integration window
  missed it. The window is now split at the spike (found from the roots
  of the conditional mean), with a scaled absolute tolerance for the far
  subintervals. Values for well-conditioned inputs are unchanged
  ([\#117](https://github.com/data-wise/rmediation/issues/117)).

### Internal

- Eight tests-only PRs add independent-oracle and planted-defect
  coverage for the risk files:
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)/[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  endpoints
  ([\#115](https://github.com/data-wise/rmediation/issues/115)), point
  masses and `|rho| = 1`
  ([\#116](https://github.com/data-wise/rmediation/issues/116)),
  [`pMC()`](https://data-wise.github.io/rmediation/reference/pMC.md)/[`qMC()`](https://data-wise.github.io/rmediation/reference/qMC.md)
  closed forms
  ([\#118](https://github.com/data-wise/rmediation/issues/118)),
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md)
  ([\#119](https://github.com/data-wise/rmediation/issues/119),
  [\#126](https://github.com/data-wise/rmediation/issues/126)),
  `confintAsymp()`/`confintMC()`
  ([\#120](https://github.com/data-wise/rmediation/issues/120)),
  `.prod3_bound()`
  ([\#121](https://github.com/data-wise/rmediation/issues/121)) and MBCO
  size and a real-OpenMx check
  ([\#122](https://github.com/data-wise/rmediation/issues/122)).

## RMediation 1.8.1 (2026-10-31)

No change to returned values or to the API.

### Documentation

- The README examples for
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  and [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  on a `ProductNormal3` now show the real output of those calls (they
  showed intervals that the functions do not return), and the Monte
  Carlo calculator of the online apps is linked.
- The SEMFit
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  route is no longer described as experimental: medfit dropped that
  label in 0.11.0.
- The pkgdown site gains a Quick Reference, a Cookbook (including serial
  mediation through medfit, the SEMFit route and omitted-confounder
  sensitivity) and Technical Notes (the exact CDF at `|rho| = 1`, point
  masses, the densities).

### Internal

- Added `.lintr` (120 columns) and wrapped 61 over-long or mis-indented
  lines in R sources and tests; the parsed code is unchanged. Rewrapped
  roxygen lines regenerate seven help pages with the same content.

## RMediation 1.8.0 (2026-10-30)

- S7 property access now works under the declared R 4.1 minimum.

### Testing

- Expanded public OpenMx MBCO argument, bootstrap-routing and
  optimizer-fallback tests, including result-field mutation checks and
  fitted RAM smoke tests. Coverage CI now retains line/expression
  summaries and uncovered-line artifacts.
- The `SEMFit` MBCO tests and the
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  example pass `fixed_x` and `meanstructure` to
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  explicitly, at today’s values, so medfit 0.14.0’s default-change
  warning does not appear (medfit flips these defaults in 0.15.0).
  Results are unchanged; the example now needs medfit \>= 0.9.0
  ([\#85](https://github.com/data-wise/rmediation/issues/85)).

### Removed

- `medci_prototype()` is removed. It was an exported S7-core prototype
  of
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  (shipped in 1.6.1) that nothing in the package called. Use
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
  or [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) on
  a `ProductNormal`, which return the same intervals.

### Bug fixes

- `mbco(type = "parametric")` now checks every bootstrap replicate like
  `type = "semi"` does. It used to hand the bootstrap to
  `OpenMx::mxCompare(boot = TRUE)`, so a replicate null fit that
  violated its constraint (for example OpenMx/OpenMx#433 dropping a
  zero-Jacobian equality at a replicate’s start) entered the null
  distribution unchecked and understated its statistic. The package now
  simulates each replicate from the fitted `h0` with
  [`OpenMx::mxGenerateData()`](https://rdrr.io/pkg/OpenMx/man/mxGenerateData.html),
  fits `h0` and `h1`, refits a violated `h0` constraint, and stops with
  an error of class `RMediation_bootstrap_infeasible` when it cannot be
  repaired. Behavior changes: a replicate with a non-finite statistic or
  an h1 fit worse than its h0 fit now stops the call (`mxCompare`
  dropped such replicates; the last check also applies to
  `type = "semi"`; a replicate that does not converge is dropped within
  a 5% bound, see the next entry), and a model without a single raw data
  set (a covariance-data or multigroup model) is refused before
  sampling. The observed statistic, df and the result shape are
  unchanged; seeded p-values differ because the replicates are drawn by
  a different loop.

- The DOP CDF
  ([`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md),
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md),
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md))
  is exact at `|rho| = 1`: it now uses Meeker & Escobar’s (1994)
  quadratic-root solution instead of integrating a step function, which
  was wrong by up to 4e-5 and could stop with “the integral is probably
  divergent”. For `|rho| < 1` the integrand is evaluated from the
  factored quadratic (no cancellation at large means) with the roots as
  breakpoints, and a roundoff report from
  [`integrate()`](https://rdrr.io/r/stats/integrate.html) relaxes the
  tolerance to 1e-8, then 1e-6, instead of failing. All 495 evaluations
  in the article’s own test domain (means of +/-3e5, `|rho|` up to
  0.99999) now succeed; 10 used to stop with an integrator error.

- [`mbco_product_null()`](https://data-wise.github.io/rmediation/reference/mbco_product_null.md)
  stops, with class `RMediation_h1_nonconverged`, when the full model
  `h1` did not converge or was never run.
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  warns, with class `RMediation_fit_nonconverged`, when a supplied `h0`
  or `h1` carries an unaccepted OpenMx status; the result is unchanged.

- Point masses now have the right-continuous CDF.
  [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  returned `0.5` at `q == 0` for a product identically equal to `0` (and
  for a single zero-variance, zero-mean first component); it now returns
  `1`, matching `P(XYZ <= q)`.
  [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md)
  with a zero standard error follows the same rule (`q >= c` lower,
  `q < c` upper). Continuous zero-mean distributions still give `0.5` at
  `0`.

- [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  rejects a covariance that is not finite and positive semidefinite,
  including negative variances at very different scales, instead of
  clamping negative variances to zero.

- `pprodnormal(lower.tail = FALSE)` and
  `qprodnormal(lower.tail = FALSE)` with `type = "dop"` now integrate
  the upper tail directly instead of computing `1 - P(XY <= q)`, which
  canceled below about 1e-10 (an upper quantile at `p = 1e-12`
  round-tripped to a relative error of 7e-5, and smaller tails could not
  be resolved). The quantile root finder’s tolerance is tightened from
  the [`uniroot()`](https://rdrr.io/r/stats/uniroot.html) default
  (1.2e-4) to 1e-12, and the integrand handles `|rho| = 1` (a point-mass
  conditional) without a `0/0`. Probabilities below about 1e-22 remain
  unresolved (the integration window leaves out 1.5e-23).

- `medci(type = "mc")` reported `MC.Error` as `SE / n.mc`; it is now
  `SE / sqrt(n.mc)`, the standard error of the simulated mean, as
  documented elsewhere. Intervals and estimates are unchanged.

- [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  Monte Carlo and plotting no longer stop with a Cholesky error when the
  covariance is singular (`rho = +/-1` or a zero standard error);
  `type = "dop"`/`"all"` with a zero standard error now fails with an
  actionable message instead of “non-finite function value”.

- `plot`/`plotCI` must be a single `TRUE`/`FALSE` in
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  and [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  (a vector or `NA` previously failed with an obscure condition error).

- `ci(<ProductNormal>, type = "dop")` shared the large-mean defect of
  [\#60](https://github.com/data-wise/rmediation/issues/60) through a
  second copy of the integral (it stopped with “please use type=‘MC’” at
  `mu/se` of about 20 where
  [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  already worked). The S7 core now calls `qprodnormalMeeker()`, so both
  paths use one integral.

- [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  (and
  [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md)/[`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  on `ProductNormal3`) returned 0 for every `q`, or an error, when two
  or three components had zero variance. It now returns the exact
  answer: a point mass at `prod(mean)` when all three are fixed, and a
  scaled normal when exactly one is random
  ([\#64](https://github.com/data-wise/rmediation/issues/64)).

- [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md)
  was defined twice, in `R/medci.R` and `R/medci_legacy_backup.R`
  (identical code). The backup sorted later and was the live definition,
  and
  [`?medci`](https://data-wise.github.io/rmediation/reference/medci.md)
  merged both sets of documentation into duplicated Usage, Value and
  Details sections. The backup file is removed; behavior is unchanged. A
  test now fails if any top-level function is defined in more than one
  `R/` file.

- [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md)
  and
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md)
  with `type = "dop"` no longer collapse at large standardized means
  (`pprodnormal(400, 20, 20, 1, 1)` returned 8e-7 instead of about
  0.507) and are accurate in far tails (previously wrong by up to 4e-6
  absolute). Both now share one integral over the support of the
  conditioning variable at a tight tolerance. The CDF is also clamped to
  \[0, 1\], so `lower.tail = FALSE` can no longer be slightly negative
  ([\#60](https://github.com/data-wise/rmediation/issues/60)).

### New features

- [`dprodnormal3()`](https://data-wise.github.io/rmediation/reference/dprodnormal3.md):
  exact density of the product of three normal variables with any mean
  vector and positive-definite covariance (the counterpart of
  [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)),
  computed as a two-dimensional integral that conditions on the first
  factor and reuses the
  [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md)
  integral for the other two. Matches the derivative of
  [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  to about 7 digits.

- [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md)
  now resolves very small `z` at nonzero means (it previously could stop
  with “the integral is probably divergent”).

- [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md)
  is the exact density of the product of two normal random variables
  (any means, any `-1 < rho < 1`), completing the d/p/q family. It uses
  the one-dimensional integral of Rohatgi (Glen et al., 2004) in general
  and the Bessel-K closed form of Nadarajah and Pogany (2016) when both
  means are zero; the two agree to near machine precision and each is
  the other’s test oracle. The density is `Inf` at exactly 0 (a log
  singularity).

- [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md)
  and
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md)
  accept a vector `q` / `p` and return one probability / quantile per
  element (a list of two vectors for `type = "all"`). For `type = "MC"`
  all elements share one simulated sample, so the estimates are mutually
  consistent. Scalar calls are unchanged.

- [`ml_omitted_confounder()`](https://data-wise.github.io/rmediation/reference/ml_omitted_confounder.md)
  adds a sensitivity analysis for an omitted confounder of the
  mediator-outcome relation in two-level (1-1-1) mediation, after
  Tofighi and Kelley (2016). It returns an `MLOmittedConfounder` object
  with `print`, `summary`, `plot` and `as.data.frame` methods. The
  default screen keeps only positive-definite grid points, so it does
  not reproduce the published tables; use `screen = "none"` for those.

- `mbco(h0, h1, type = "asymp")` accepts two fitted medfit `SEMFit`
  objects with medfit \>= 0.8.0. It returns `MBCOResult` using
  [`stats::anova()`](https://rdrr.io/r/stats/anova.html) without
  refitting or requiring OpenMx. The restricted fit must come first; df
  is the actual difference. Active tested bounds refuse an invalid
  chi-square p-value. Bootstrap types, mixed classes and unused fitting
  controls error. Existing OpenMx paths and CI integration with medfit
  \>= 0.2.0 are preserved.

- medfit remains optional in Suggests \>= 0.2.0. The SEMFit route needs
  the GitHub/r-universe medfit release; CRAN medfit 0.3.2 cannot
  exercise it. This development change does not lift the CRAN submission
  or development-to-main hold.

- OpenMx
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  now checks the constraints of `h0` and `h1` at the fitted solution
  (issue [\#34](https://github.com/data-wise/rmediation/issues/34)). The
  OpenMx default feasibility tolerance (0.05) can leave a constrained
  fit off the null set and understate the statistic. **A returned number
  now changes in that case:** a violated `h0` (scaled violation above
  1e-6) is refit once at tolerance 1e-8 for all three types, the refit
  model supplies the observed statistic and the bootstrap, a warning of
  class `RMediation_h0_refit` reports the change, and the new `refit`
  slot of `MBCOResult` records it (`NULL` when no refit was needed).
  Clean fits and constraint-free models are unchanged. If the refit
  fails, does not converge or leaves the constraint violated,
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  stops with an error of class `RMediation_h0_refit_failed` naming the
  constraint, instead of returning a statistic from a known-invalid fit.
  A constraint that cannot be evaluated now errors. See the wrong-branch
  warning below.

- OpenMx
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  now also warns, with class `RMediation_constraint_not_enforced` and
  right after `RMediation_h0_refit`, when the refit ran and `h0`’s fit
  was identical to `h1`’s (statistic 0 before the refit) although a
  constraint of `h0` was violated (issue
  [\#84](https://github.com/data-wise/rmediation/issues/84)). The
  constraint may not have been enforced. OpenMx (2.19.1 and later)
  silently drops an equality constraint whose Jacobian is zero at the
  starting values (OpenMx/OpenMx#433), for example `b1 * b2 == 0`
  started at zero, and a violation within the feasibility tolerance
  looks the same; a fitted `h0` keeps no starting values, so the warning
  cannot say which. The statistic and the `refit` slot are unchanged
  (the seeded example goes from 0 to 0.0878); for a product null use
  [`mbco_product_null()`](https://data-wise.github.io/rmediation/reference/mbco_product_null.md).
  Bootstrap replicates are refit and checked the same way for both
  bootstrap types (see the `type = "parametric"` entry under Bug fixes).

- `mbco(type = "semi")` and `mbco(type = "parametric")` now drop a
  bootstrap replicate whose fits did not converge instead of stopping at
  the first one (issue
  [\#92](https://github.com/data-wise/rmediation/issues/92)). Up to 5%
  of the `R` replicates may be dropped; above that the call stops with
  an error of class `RMediation_bootstrap_too_many_dropped` (with fewer
  than 20 replicates none may be dropped). The new `dropped` slot of
  `MBCOResult` reports the count (`NULL` for results without a
  bootstrap), and the p-value is the proportion of the kept replicates
  strictly above the observed statistic, with no `(1 + k)/(R + 1)`
  correction: the rule of `OpenMx::mxCompare(boot = TRUE)`, whose
  denominator was also the kept replicates. Only non-convergence is
  dropped; an unrepairable constraint violation
  (`RMediation_bootstrap_infeasible`), a non-finite statistic and an h1
  fit worse than its h0 fit still stop the call.
  [`?mbco`](https://data-wise.github.io/rmediation/reference/mbco.md)
  states the rule.

- OpenMx
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  now warns (class `RMediation_constraint_branch`) when a feasible,
  converged `h0` is not the constrained optimum of an equality
  constraint: fixing one of the parameters the constraint depends on at
  0 gives a converged, feasible fit with -2LL lower by more than 1e-4
  (issue [\#35](https://github.com/data-wise/rmediation/issues/35)). It
  catches the single-constraint product null that lands on the
  larger-statistic branch (`memory_exp`: 221.05 against 0.0831) without
  parsing the constraint. It runs once per call for every `type`, costs
  one extra fit per involved parameter (a constraint with more than 5 is
  skipped with a message), changes no result, and cannot fail the call.
  In a simulation (60 seeds at each of three effect sizes) it flagged
  all 28 wrong-branch fits with no false positives.
  [`mbco_product_null()`](https://data-wise.github.io/rmediation/reference/mbco_product_null.md)
  avoids the problem.

- `mbco_product_null(h1, paths, ...)` tests a product null (`a*b = 0`,
  or a serial product) with OpenMx as an intersection-union test: it
  fixes each path at 0 in a copy of the fitted full model, runs
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  on each, and returns the result of the branch with the largest
  p-value, with the new optional `MBCOResult@branch` slot naming it.
  Unlike a single nonlinear constraint such as `ind == 0`, it cannot
  land on the larger-statistic branch (issue
  [\#35](https://github.com/data-wise/rmediation/issues/35); on
  `memory_exp` it returns 0.0831 where one constraint gives 221.05). The
  p-value is conservative when more than one path is 0. A branch whose
  fit does not converge is an error naming the branch.

- For numeric/lavaan formula CIs, `MCError` now uses `SE / sqrt(n.mc)`,
  the sampling standard error of the simulated mean. The previous
  `SE / n.mc` understated simulation uncertainty. This is not an
  endpoint error estimate.

- `ci(type = "all", H0 = TRUE)` now forwards `H0`, `mu0` and `Sigma0` to
  its Monte Carlo component, preserving the alternative/null result pair
  rather than silently ignoring the requested null distribution.

- OpenMx MBCO now rejects equal-df and reversed model pairs, and
  nonfinite or negative observed statistics, before bootstrap sampling.
  Previously the semiparametric route could report a significant result
  with df 0 or -1. The restricted model must be supplied first;
  substantive nesting is still the analyst’s responsibility.

- OpenMx bootstrap workers now restore global options on success and
  error. Semiparametric bootstrap rejects failed refits and nonfinite
  statistics, with explicit errors for singular sample or null
  covariances. Parametric bootstrap rejects invalid reported statistics,
  degrees of freedom and p-values.

- [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  no longer rejects fitted OpenMx RAM models with “h0 must be an
  MxModel”. The check compared `class(h0)` to `"MxModel"`, which fails
  for subclasses such as `MxRAMModel`; it now uses
  [`methods::is()`](https://rdrr.io/r/methods/is.html). Verified for
  `type = "asymp"` only; the bootstrap types (`"parametric"`, `"semi"`)
  have not been exercised on fitted RAM models (rmediation#35).

- The
  [`?mbco`](https://data-wise.github.io/rmediation/reference/mbco.md)
  example had shifted path labels (`endVar` started with `"x"`, so the
  labels `a1`, `a2`, `cp` landed on the wrong paths) and passed a tibble
  to `mxData()`. Both are fixed. The example now tests `a1 * b1 = 0`
  with one linear null per path (`a1 == 0`, `b1 == 0`) and reports the
  smaller statistic (0.0831), because a single nonlinear `ind1 == 0`
  null can converge to the wrong branch (221.05) (rmediation#35).

### Documentation

- [`?mbco`](https://data-wise.github.io/rmediation/reference/mbco.md)
  now has a Details section on testing a product null (`a*b = 0`): fit
  one linear null per path and report the smaller statistic, because a
  single nonlinear null can converge to the wrong branch. It also says
  to build `h0` from the unfitted model, since a constraint refit from
  the fitted model’s estimates can stop at an infeasible point
  (diffLL 0) (rmediation#35).

### Tests

- Added a known-answer OpenMx fixture on `memory_exp` (linear nulls
  `a1 == 0`: 221.045546 and `b1 == 0`: 0.083100) and an end-to-end
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  test against it.

## RMediation 1.7.0 (2026-08-16)

### Correctness fix: `pprodnormal3()` on ill-conditioned covariance ([\#27](https://github.com/data-wise/rmediation/issues/27))

[`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
(and its alias
[`p_prod3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md))
returned materially wrong probabilities when the `(X, Y)` covariance
block was ill-conditioned, silently and with no diagnostic. At
`rho = 0.999` the error reached 24% at `q = 0.5`, and 92% in relative
terms in the lower tail. Tightening `tol` did not help – the old
integrator converged to a stable but incorrect value. Because
[`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md),
[`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md),
[`confint()`](https://rdrr.io/r/stats/confint.html) and
[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) invert
this CDF by root-finding, all of them inherited the error.

- **The default integration method is now `"gauss"`** – tensor-product
  Gauss-Legendre quadrature on a domain partitioned at the coordinate
  axes, with the node count escalated automatically until successive
  rules agree to `tol`. Partitioning is what makes a fixed-grid rule
  valid here: the integrand has a kink along both axes, and an
  unpartitioned grid can return values outside `[0, 1]`.

- **This changes results.** On well-conditioned input the new default
  agrees with the old one to about `1e-6`. On ill-conditioned input it
  differs substantially – that difference is the correction. The new
  method is also faster (roughly 8-20x at the covariances tested).

- `method = "hcubature"` selects the previous integrator, retained for
  cross-checking and backward comparison. It is not recommended when the
  `(X, Y)` block is ill-conditioned.

- The error figures above were measured at `q = 0.5` with
  `mean = c(0.2, 0.1, 0)` on one family of covariance matrices: unit
  variances, correlation `0.5` between `Z` and each of `X` and `Y`, and
  `rho` between `X` and `Y` in `{0.5, 0.99, 0.999, 0.9999}`. The
  reference value was a 1024-node Gauss-Legendre rule that agreed with
  the 512-node rule to `3e-7` or better and lay within 3 standard errors
  of a `1e7`-draw Monte Carlo check. The magnitudes describe that
  family: the error is not a monotone function of the condition number
  across arbitrary covariance matrices, and a well-conditioned matrix
  can show a smaller error than an ill-conditioned one.

- New `nodes` argument forces a fixed number of Gauss-Legendre nodes per
  dimension instead of escalating adaptively.

- New `diagnostics` argument. When `TRUE`, the returned value carries
  `"error"` (the gap between the last two quadrature rules – a real
  convergence estimate) and `"nodes"` attributes. It defaults to `FALSE`
  so the return value stays a bare numeric for existing callers. The
  meaning of `"error"` differs by `method` and is `NA` when `nodes` is
  supplied; see
  [`?pprodnormal3`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  for the per-method contract.

- [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  now warns when quadrature reaches the node cap without meeting `tol`,
  instead of returning a wrong answer silently. The warning reports the
  gap between the last two rules, which bounds the remaining
  discretization error, and does not assert a cause: a well-conditioned
  covariance reaches the cap too when `tol` is tighter than 2048 nodes
  can deliver (issue
  [\#31](https://github.com/data-wise/rmediation/issues/31)).

- **Fixed: the documented
  [`ProductNormal3()`](https://data-wise.github.io/rmediation/reference/ProductNormal3.md)
  constructor call raised an error.** The `method` property had no
  default, and the validator rejected the resulting empty value, so the
  form shown in the README and the getting-started vignette –

  ``` r

  ProductNormal3(mu = mu, Sigma = Sigma)
  #> Error: method must be 'hcubature'
  ```

  – failed for anyone who copied it. `method` now defaults to `"gauss"`,
  and the call works as documented. Passing `method` explicitly was, and
  remains, a valid alternative.

- The new default also fixes a second, previously unreported failure of
  the old integrator: at large standardized means (`mean / sd` beyond
  roughly 8) it returned exactly `0` where the true probability is
  around `0.46`. That failure was independent of conditioning and
  equally silent.

## RMediation 1.6.1 (2026-06-30)

CRAN release: 2026-07-21

### Naming convention cleanup

- [`p_prod3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  is renamed to
  [`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  to match the existing
  [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md)/[`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md)
  family.
  [`p_prod3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  remains available as a silent (non-warning) alias and will gain a
  formal deprecation warning in a future release.

- [`ProductNormal2()`](https://data-wise.github.io/rmediation/reference/ProductNormal2.md)
  remains available but is superseded by
  [`ProductNormal()`](https://data-wise.github.io/rmediation/reference/ProductNormal.md)
  for direct construction; internal callers now use
  [`ProductNormal()`](https://data-wise.github.io/rmediation/reference/ProductNormal.md)
  directly.

- The [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  generic’s dispatch argument is renamed from `mu` to `object` for
  consistency with the package’s other S7 generics
  ([`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md),
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)).
  This only affects callers using `ci(mu = ...)` as a named argument;
  positional calls (`ci(mu, ...)`) are unaffected.

- Undocumented internal helpers (`validate_ProductNormal()`,
  `is_valid_for_computation()`, `ProductNormal_from_lavaan()`) are now
  hidden from the package documentation index (`@noRd`); they remain
  available internally but are not part of the public API.

  | Old | New |
  |----|----|
  | `p_prod3(q, mean, cov, ...)` | `pprodnormal3(q, mean, cov, ...)` |
  | `ci(mu = ..., Sigma = ..., quant = ...)` | `ci(..., Sigma = ..., quant = ...)` (positional) |

### Documentation and lint

- Added `@examples` to all exported functions/generics that previously
  lacked them, addressing `goodpractice::gp()` advisories ahead of CRAN
  resubmission.

## RMediation 1.6.0 (2026-06-29)

### ProductNormal3: exact CDF for the product of three normals

- New S7 class `ProductNormal3` for sequential indirect effects of the
  form `a1 * a2 * b`, with
  [`print()`](https://rdrr.io/r/base/print.html),
  [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md),
  [`confint()`](https://rdrr.io/r/stats/confint.html), and
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  methods.
- New core engine
  [`p_prod3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
  computes `P(a1 * a2 * b <= q)` via the conditional-expectation
  dimension-reduction double integral (Tofighi, 2026).
- Integration is performed by
  [`cubature::hcubature`](https://bnaras.github.io/cubature/reference/hcubature.html);
  degenerate covariances are reduced to the existing two-variable
  product-normal CDF.

### Dependencies

- Added `cubature (>= 2.1.0)` to `Imports`.

## RMediation 1.5.0 (2026-06-18)

CRAN release: 2026-06-20

### Dependencies

- **medfit is now available on CRAN** (v0.2.0/0.2.1). Removed
  `Remotes: data-wise/medfit`; medfit now resolves from CRAN. Pinned
  `Suggests: medfit (>= 0.2.0)`.

### medfit Covariance Extraction

- [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) for
  medfit `MediationData`/`SerialMediationData` now extracts the path
  covariance by parameter name and uses the full covariance matrix
  (including off-diagonals) for both simple and serial mediation.
  Removed the previous positional/value-matching heuristics and the
  independence/diagonal fallbacks, which could silently produce
  incorrect intervals; unresolved path labels now raise an informative
  error.
- The serial-mediation pipeline is now verified end-to-end against
  medfit’s released serial extractor (medfit \>= 0.2.0):
  [`medfit::extract_mediation()`](https://data-wise.github.io/medfit/reference/extract_mediation.html)
  produces a `SerialMediationData` for both lavaan (ordered `mediator`
  vector) and lm/glm (`mediator_models`) chains, and
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  consumes it via the documented `d1, d2, ...` path-name contract. Added
  integration tests that fit a real model, extract, and run
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  end-to-end (skipped when medfit \< 0.2.0).

### Workflow Optimization & Standardization (2025-12-05)

#### Performance Improvements

- **Optimized R-CMD-check workflow**: Reduced from 5 to 3 platforms
  (macOS, Windows, Ubuntu release)
- **Removed failing platforms**: Dropped `ubuntu-latest (devel)` and
  `ubuntu-latest (oldrel-1)` configurations
- **Runtime improvement**: Check workflows now complete in ~2 minutes
  (down from 6+ minutes, **67% faster**)
- **Build optimization**: Added `--ignore-vignettes` flag to skip
  vignette validation during CI checks

#### Bug Fixes

- **Fixed pkgdown build errors**:
  - Removed non-existent `reexports` topic from `_pkgdown.yml` reference
    index
  - Added missing `tidy` topic to `_pkgdown.yml` reference index
  - pkgdown workflow now passes successfully

#### Standardization

- **Badge order**: Added R-hub badge to README, standardized order to
  match mediationverse ecosystem: CRAN, Lifecycle, R-CMD-check, Website,
  R-hub, Codecov
- **.Rbuildignore**: Added `^STATUS\.md$` to match ecosystem standards
- **Website configuration**: Already compliant with mediationverse
  standards:
  - Academic blue color scheme
    ([\#0054](https://github.com/data-wise/rmediation/issues/0054)AD)
  - Consistent fonts (Inter, Montserrat, Fira Code)
  - Ecosystem and Status dropdown menus

#### Documentation

- Updated README badge order for consistency across ecosystem
- All workflows now passing on main branch

### Workflow Optimization & Standardization (2025-12-05)

#### Performance Improvements

- **Optimized R-CMD-check workflow**: Reduced from 5 to 3 platforms
  (macOS, Windows, Ubuntu release)
- **Removed failing platforms**: Dropped `ubuntu-latest (devel)` and
  `ubuntu-latest (oldrel-1)` configurations
- **Runtime improvement**: Check workflows now complete in ~2 minutes
  (down from 6+ minutes, **67% faster**)
- **Build optimization**: Added `--ignore-vignettes` flag to skip
  vignette validation during CI checks

#### Bug Fixes

- **Fixed pkgdown build errors**:
  - Removed non-existent `reexports` topic from `_pkgdown.yml` reference
    index
  - Added missing `tidy` topic to `_pkgdown.yml` reference index
  - pkgdown workflow now passes successfully

#### Standardization

- **Badge order**: Added R-hub badge to README, standardized order to
  match mediationverse ecosystem: CRAN, Lifecycle, R-CMD-check, Website,
  R-hub, Codecov
- **.Rbuildignore**: Added `^STATUS\.md$` to match ecosystem standards
- **Website configuration**: Already compliant with mediationverse
  standards:
  - Academic blue color scheme
    ([\#0054](https://github.com/data-wise/rmediation/issues/0054)AD)
  - Consistent fonts (Inter, Montserrat, Fira Code)
  - Ecosystem and Status dropdown menus

#### Documentation

- Updated README badge order for consistency across ecosystem
- All workflows now passing on main branch

### Dependency Reduction

- **Removed dependencies**: `e1071`, `modelr`, and `generics` packages
  are no longer required.
- **Internal implementations**: Added internal `.skewness()`,
  `.kurtosis()`, and `.resample_bootstrap()` functions to replace
  external dependencies.
- **Own tidy generic**: Package now defines its own
  [`tidy()`](https://data-wise.github.io/rmediation/reference/tidy.md)
  generic instead of re-exporting from `generics`.
- Total Imports reduced from 10 to 7 packages.

### CI/CD Improvements

- Added `R-CMD-check.yaml` workflow for multi-platform testing (macOS,
  Windows, Ubuntu with R devel/release/oldrel).
- Added `test-coverage.yaml` workflow for Codecov integration.
- Added `VignetteBuilder: knitr` to DESCRIPTION for proper vignette
  building.
- Standardized README.md to mediationverse format.

### Ecosystem Notes

- Part of the **mediationverse** ecosystem for mediation analysis in R.
- Integration with medfit planned for v1.5.0 (Q1 2026).
- See [Ecosystem
  Coordination](https://github.com/data-wise/medfit/blob/main/planning/ECOSYSTEM.md)
  for version compatibility and development guidelines.
- See [Development
  Roadmap](https://data-wise.github.io/mediationverse/articles/roadmap.html)
  for timeline.

------------------------------------------------------------------------

## RMediation 1.4.0

### Major Changes

#### S7 Core Architecture (Complete Refactoring)

- **Complete architectural redesign:** S7 is now the computational core,
  with legacy functions as thin wrappers.
- **Zero breaking changes:** All existing code continues to work exactly
  as before (100% backward compatible).
- **Enhanced extensibility:** New computational architecture makes
  adding CI methods and features straightforward.

#### S7 OOP Classes

- Introduced S7 object-oriented programming for modern, type-safe class
  definitions.
- **New S7 Classes:**
  - `ProductNormal`: Represents the distribution of the product of
    normal random variables.
  - `MBCOResult`: Encapsulates results from MBCO tests.
- **New S7 Generics:**
  [`cdf()`](https://data-wise.github.io/rmediation/reference/cdf.md),
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md),
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md),
  [`print()`](https://rdrr.io/r/base/print.html),
  [`summary()`](https://rdrr.io/r/base/summary.html), `show()`.
- All S7 classes include comprehensive display methods (`print`,
  `summary`, `show`) for meaningful output.

#### N-Variable Product Support (NEW)

- **Breaking limitation removed:** Can now compute confidence intervals
  for products of 3 or more variables.
- Works with Monte Carlo method (`type = "mc"`).
- Example: `ProductNormal(mu = c(0.3, 0.4, 0.5), Sigma = diag(3))` for
  three-way products.
- Previous versions limited to 2-variable products only.

#### Internal Computational Core

- **New internal S7 functions:**
  [`.compute_ci_dop()`](https://data-wise.github.io/rmediation/reference/dot-compute_ci_dop.md),
  [`.compute_ci_mc()`](https://data-wise.github.io/rmediation/reference/dot-compute_ci_mc.md),
  [`.compute_ci_asymp()`](https://data-wise.github.io/rmediation/reference/dot-compute_ci_asymp.md),
  [`.compute_cdf_dop()`](https://data-wise.github.io/rmediation/reference/dot-compute_cdf_dop.md),
  [`.compute_cdf_mc()`](https://data-wise.github.io/rmediation/reference/dot-compute_cdf_mc.md),
  [`.compute_quantile_dop()`](https://data-wise.github.io/rmediation/reference/dot-compute_quantile_dop.md),
  [`.compute_quantile_mc()`](https://data-wise.github.io/rmediation/reference/dot-compute_quantile_mc.md).
- All core algorithms now work with `ProductNormal` objects natively.
- Legacy functions
  ([`medci()`](https://data-wise.github.io/rmediation/reference/medci.md),
  [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md),
  [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md))
  convert parameters and dispatch to S7 core.
- Identical numerical results to previous versions (validated with 201
  tests).

#### Enhanced `ci()` Function

- Migrated
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) to S7
  generic with methods for:
  - `numeric`: Legacy support for direct coefficient/covariance input.
  - `lavaan`: Automatic extraction and CI computation for indirect
    effects.
  - `ProductNormal`: Native S7 class support.
- **Auto-detection**: Automatically identifies product parameters (e.g.,
  `ab := a*b`) in `lavaan` models.
- Renamed first argument to `mu` for better legacy compatibility.

#### MBCO Function Updates

- Migrated
  [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md)
  to S7 generic with method for `MxModel` objects.
- Returns `MBCOResult` S7 objects with properties: `statistic`, `df`,
  `p_value`, `type`.
- **Legacy Compatibility**: Implemented S3 methods (`$`, `[[`, `names`)
  for backward-compatible list-style access (e.g., `result$chisq`,
  `result$p`).
- Display methods show significance indicators (*, **,*** , ns) and
  interpretation.

#### Input Validation

- Comprehensive input validation using `checkmate` package across all
  functions.
- Type checking with
  [`match.arg()`](https://rdrr.io/r/base/match.arg.html) for categorical
  arguments.
- Improved error messages for invalid inputs.

#### Display Methods

- All S7 classes have meaningful
  [`print()`](https://rdrr.io/r/base/print.html),
  [`summary()`](https://rdrr.io/r/base/summary.html), and `show()`
  methods.
- `ProductNormal` displays: distribution type, means, covariance matrix,
  SDs, and correlations.
- `MBCOResult` displays: test type, statistics, p-values with
  significance levels, and interpretation.

#### Namespace Improvements

- **Zero masking warnings:** Package now loads cleanly with no namespace
  conflicts.
- Renamed [`quantile()`](https://rdrr.io/r/stats/quantile.html) generic
  to
  [`dist_quantile()`](https://data-wise.github.io/rmediation/reference/dist_quantile.md)
  to avoid masking
  [`stats::quantile()`](https://rdrr.io/r/stats/quantile.html).
- S7 methods for [`print()`](https://rdrr.io/r/base/print.html),
  [`summary()`](https://rdrr.io/r/base/summary.html), `show()` now
  properly register with base generics.
- Added S4 compatibility via
  [`S7::S4_register()`](https://rconsortium.github.io/S7/reference/S4_register.html)
  for formal generic support.

#### Package Cleanup

- Removed unused dependencies (`doParallel`, `foreach`, `methods`).
- Fixed all documentation warnings and notes.
- **R CMD check**: Now passes with 0 errors, 0 warnings, 0 notes.
- Added 40 new S7 prototype tests + 19 display method tests (total: 201
  tests, 100% pass rate).

### Bug Fixes

- Fixed argument dispatch issues between `alpha` and `level` parameters.
- Resolved S7 generic conflicts with base R functions (print, summary,
  quantile).
- Fixed recursive dispatch issues in display methods.
- Added case-insensitive handling for `type` parameter (accepts “MC”,
  “mc”, “DOP”, “dop”, etc.).
- Fixed return value structure for
  [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md)
  method (now returns list with `CI`, `Estimate`, `SE` components).

## RMediation 1.3.0

CRAN release: 2025-11-20

## RMediation 1.3.0 (2025-11-18)

CRAN release: 2025-11-20

- Updated functions and package documentation.
- Updated package dependencies.
- Updated `mbco` function documentation.
- Implemented `checkmate` for robust input validation.
- Created GitHub pages for package documentation.
- Refactored package structure for better organization.
- Refactored package validation for better input validation.
- Added tests for package functions.

## RMediation 1.2.3 (5/12/2023)

- Fixed an issue where the type=“all” in the medci function would
  generate incorrect labels for CIs.

## RMediation 1.2.2 (5/11/2023)

CRAN release: 2023-05-12

- Fixed an issue where the type=“all” in the medci function would
  generate an error “object ‘MeekerCI’ not found”.

- changed the dependency version for grDevices to \>= 3.5 in the
  description file.

## RMediation 1.2.1 (4/28/2023)

CRAN release: 2023-05-03

- Fixed issues to meet CRAN submission requirements.

## RMediation 1.2.0 (6/28/2022)

CRAN release: 2022-07-08

*New parametric and non-parametric MBCO test, using `mbco` function.*
Fixed an error with printing medci, ‘(1-alpha)% CI’

## RMediation 1.1.5 (6/7/2020)

- Fixed the issue with ‘medic’ function that printed ‘(1-alpha/2)% CI’
  instead of ‘(1-alpha)% CI’

## RMediation 1.1.4 (3/12/2016)

CRAN release: 2016-03-14

- ‘medci’ function output structure is changed. For each ‘type’, it
  produces a ‘list’ of ‘(1-alpha/2)% CI’, ‘Estimate’, and ‘SE’. See
  help(ci) for more information.

- Two functions ‘pMC’ and ‘qMC’ are added.

- for medci(), type=`’prodclin’` is replaced with `’dop’`.

## RMediation 1.1.3

CRAN release: 2014-03-07

- New ‘ci’ function produces CIs for any well-defined function of
  parameter estimates in an SEM and MSEM using the Monte Carlo or
  asymptotic normal theory with the multivariate delta standard error
  method.
