# SPEC: `ci()` for medfit interaction fits (1.13.0)

**Proposal:** `planning/PROPOSAL-ecosystem-integration-2026-12-26.md`
**Status:** revised 2026-12-26 after an adverse review (Neon xhigh and Codex Sol high, 14 confirmed findings, all addressed here).
S0 to S8 are done; S9 is open. **1.13.0 waits for a medfit release** with the accessor for the mediator's reference mean: it is in medfit's
development version ([medfit#829](https://github.com/Data-Wise/medfit/pull/829)), but in no release (request below, filed as Data-Wise/medfit#820).
**Evidence:** RMediation 1.12.2; medfit 0.21.3.9000 and 0.28.0.9000. Numbers come from simulated data, one dataset each,
unless stated.

---

## Decisions (maintainer, 2026-12-26)

1. The `ci_mediation_data()` class check ships first. **Done** in 1.12.2 (#223, #224); see "History".
2. `nde` and `total` are part of 1.13.0; ask medfit first.
3. The result shape below is accepted.

## Interface

```r
ci(fit, level = 0.95, type = NULL, n.mc = 1e5, df = NULL, effect = "nie", ...)
```

for an `InteractionMediationData`. `ci_mediation_data(fit, ...)` gives the same result. No new export.

| `effect` | Definition (treatment from 0 to 1) | medfit's value | Default `type` | Other types |
|---|---|---|---|---|
| `"nie"` | `a * (b + theta3)` | `@nie` | `"dop"` | `"MC"`, `"asymp"` |
| `"pie"` | `a * b` | `@pie` | `"dop"` | `"MC"`, `"asymp"` |
| `"nde"` | `c_prime + theta3 * m_ref` | `@nde` | `"MC"` | none |
| `"total"` | `nde + nie` | `@total_effect` | `"MC"` | none |

Rules:

- **`type`:** `NULL` means the default in the table. Matching ignores case. `"prodclin"` means `"dop"`, as for simple fits. `"all"` stops,
  because its result has another shape. `"dop"` or `"asymp"` for `nde` or `total` stops and says why; it never switches silently.
- **`effect`:** one of the four, spelled exactly. Simple and serial fits accept `"nie"` and stop on anything else; today they ignore it,
  so `ci(simple_fit, effect = "nde")` returned the indirect effect (0.396 where `nde` was 0.773). `effect` comes last before `...`,
  so calls by position keep working.
- **`df`:** `NULL` only. Any other value stops, for every `type` and through both functions: the degrees of freedom of `b + theta3` are
  a question of their own.
- **`...`:** the interaction method stops on any extra argument, by name (for example `quant`, `alpha`, `effects`). It is new, so no
  existing call depends on them being ignored. Other methods keep their behavior.
- **`level`:** strictly between 0 and 1. **`n.mc`:** at least 2; with one draw, `SE` is `NA`.

**Treatment contrast.** medfit defines these effects for a change from 0 to 1, whatever the coding. For a treatment coded 0/2 they are
half of the observed contrast only without an interaction; with one, half of the observed `nie` is `a * (b + 2 * theta3)`.
The help page says so and advises 0/1 coding. RMediation does not rescale.

## Computation

**`nie` and `pie`.** With `(a, b, theta3)` jointly normal and `V` its covariance, `(a, b + theta3)` is bivariate normal with

- means `a` and `b + theta3`;
- variances `V[a,a]` and `V[b,b] + V[t,t] + 2 V[b,t]`, where `t` is `theta3`;
- covariance `V[a,b] + V[a,t]`.

`pie` uses `(a, b)`. The existing `ProductNormal` routines then apply. Checked on eleven fits (covariates, `m_star`, 0/2 coding, weights,
sandwich covariance, lavaan) and one with correlated paths: exact [0.1898, 0.5633], simulation [0.1899, 0.5636].

**`nde` and `total`.** Draw all coefficients once from their joint normal distribution. In each draw compute `m_ref` from medfit's weights
and constant, then `nde`, `nie` and their sum. Both effects must come from the same draw: separate draws gave `total` a standard
deviation of 0.137, the same draw 0.119, as in medfit's own standard error. The covariate means count as fixed, medfit's default.

**Zero variance.** If `a` or `b + theta3` has zero variance, `"dop"` stops with the existing message, which points to `"MC"`.

**`"asymp"`.** This is the existing routine: a normal interval centered on the mean of the product, `a * (b + theta3) + cov`, with the
second-order variance. It is not the first-order delta method (the help pages said so until 2026-12-26). When the paths are
correlated it is not centered on `Estimate` (for `a*b` = 0.200 and covariance 0.004, the midpoint is 0.204). Document that.

**What "exact" means.** `"dop"` gives equal-tail quantiles of the fitted product distribution. That is not exact coverage. With both true
paths 0 and known standard errors, the 95% interval covered 0 in 99.9% of 2,000 simulated cases. The help page says this.

## Result shape

Every new medfit class returns this list. Existing results do not change.

| Element | Content |
|---|---|
| `CI` | `c(lower = , upper = )` |
| `Estimate` | medfit's own value of the effect, for every `type` |
| `SE` | standard error from the method used |
| `effect` | `"nie"`, `"pie"`, `"nde"` or `"total"` |
| `type` | the method used: `"dop"`, `"MC"` or `"asymp"` |
| `level` | confidence level |
| `n.mc`, `MC.Error` | for `"MC"` only; `MC.Error` is the simulation error of the mean of the draws, not of `Estimate` or `CI` |

For comparison: a simple fit gives `CI` (unnamed), `Estimate`, `SE`, and `MC.Error` for `"MC"`; with `type = "all"`, a list of three such lists. A
serial fit gives `CI` (named), `Estimate`, `SE`, `type` (`"MC (serial mediation)"`), `level`, `n.mc`, `k`.

## Checks before computing

1. **Names.** Find every coefficient by a unique name in `estimates` and in both dimnames of `vcov`. Today the row positions are used for the
   columns too, so permuted columns give wrong entries silently. Stop if a name is missing.
2. **Agreement with medfit.** Compare `a`, `b` and `theta3` with `@a_path`, `@b_path` and `@interaction`, and the effect with medfit's
   value; stop if any differs by more than `1e-8 * abs(value)`, plus `1e-12` times the sum of the absolute terms for rounding. Use the formula's value, not the mean of the product or of the
   draws. Checking the paths also catches a wrong `theta3` when `a` is 0.
3. **Covariance.** Of the coefficients themselves, before any sum: finite entries, symmetric within rounding (1e-8 on the correlation
   scale) and positive semi-definite.

## Outcome scale

| Class | Recorded in | medfit 0.21.3 | medfit 0.28 |
|---|---|---|---|
| `MediationData` | `@family_m`, `@family_y` | yes | yes |
| `SerialMediationData`, `InteractionMediationData` | `@equations$<equation>$family` | no | yes |

medfit's default engine refuses non-Gaussian interactions; `engine = "regmedint"` allows a logistic outcome (`@source_package` is then exactly
`"regmedint"`). A family is a list with `family` and `link`. Read each property only if it exists.

- **`nie`, `pie`, and the indirect effect of simple and serial fits:** if a recorded link is not the identity, warn once per call that the
  effect is a product of link-scale coefficients. The numbers do not change. For a logistic regmedint fit, `a * (b + theta3)` equals `@nie`.
- **`nde`, `total`:** stop unless the model is linear. For a logistic regmedint fit the formula gives 1.003 where `@nde` is 1.245. medfit's
  accessor returns `NULL` there, and check 2 would stop too.
- **Nothing recorded, and `@source_package` is `"regmedint"`:** warn that the scale is unknown. With medfit 0.21.3 this also warns for linear
  regmedint fits; accepted.
- **Nothing recorded otherwise:** silent. A serial logistic fit from medfit 0.21.3 cannot be detected; document it.

Both warnings have class `rmediation_link_scale_warning`, so that missingmed, which gives its own, can muffle them.

For a recorded link other than the identity, the message for `nde` and `total` points to medfit's own `confint(fit, parm = "effects")`.

## Classes that are not supported yet

`ParallelMediationData`, `JointMediationData`, `ClusterMediationData`, `TwoLevelMediationData`, `TwoLevelParallelMediationData` and `SEMFit` reach the fallback
method. It must look at the class before it matches `type`: today `ci(<parallel fit>, type = "mc")` complains about `type`. The message names
the class. Examples, labeled as such, run on 2026-12-26:

```r
# parallel fit with two mediators; add a3, b3, ... for more
k <- c("a1", "b1", "a2", "b2")
ci(fit@estimates[k], fit@vcov[k, k], quant = ~ a1 * b1 + a2 * b2)

# SEMFit whose paths are labeled a and b
k <- c("a", "b")
ci(coef(fit)[k], vcov(fit)[k, k], quant = ~ a * b)
```

For the joint, cluster and two-level classes, give no formula until one is verified.

**Registration.** Register each class, and the `SEMFit` route of `mbco()`, on its own. One `tryCatch()` holds them all today, so one missing class
stops the ones after it. medfit 0.8.0, the oldest version allowed, lacks only the two-level classes. A missing class is skipped
silently; a real failure still gives the startup message.

## Tests

Each row must fail when its defect is planted.

| What | How | Planted defect |
|---|---|---|
| Transformed covariance | A constructed object with large, different `V[a,b]`, `V[a,t]`, `V[b,t]`; compare with quantiles of effects computed from draws of the original `(a, b, theta3)`, on the probability scale | each of `V[a,b]`, `V[a,t]`, `V[t,t]`, `2 V[b,t]` dropped in turn; `theta3` dropped from the mean |
| `nde`, `total` | medfit's value; interval against `confint(parm = "effects")` within a stated tolerance | the two effects drawn separately; constant ignored |
| `Estimate` | equals medfit's value with a nonzero covariance, for all types | mean of the product returned |
| Agreement check | set `@estimates["theta3"]` to a wrong value on a valid object (medfit accepts it), also with `a = 0` | check deleted |
| Lookup by name | permute `estimates`, and rows and columns of `vcov`, separately | lookup by position |
| `type` | every effect and type pair; case; `"prodclin"`; `"all"` | silent switch of method |
| `effect`, `df`, extra arguments | stop where stated, through `ci()` and `ci_mediation_data()`, for all three classes | argument swallowed by `...` |
| `level`, `n.mc`, shape | `level = .90`; names of the list for each type | `level` dropped; missing element |
| Scale | linear and logistic fits of each class and engine; `gaussian(link = "log")`; non-Gaussian mediator; muffling by class | warning lost, or given for identity links; `nde` computed for a logistic fit |
| Fits that vary options | covariates, `m_star`, 0/2 coding, weights, offset, sandwich covariance, no intercept, lavaan | wrong name or weight |
| Older medfit | registration with one class hidden, then `ci(<simple fit>)` | later classes not registered |
| Messages | run each example; each unsupported class with `type = "mc"` | class hidden by the `type` error |

**Tried in a prototype (2026-12-26, medfit 0.28.0.9000, one linear fit with a covariate and an offset).** For the first five rows, the correct
computation passed and every planted defect was caught: each of the four covariance terms, `theta3` left out of the mean, separate draws,
a missing constant, the product mean as `Estimate`, no agreement check, lookup by position. The case `a = 0` and the other rows were not tried.
For the covariance row, choose a `V` that stays valid when a term is dropped, or the test only sees an error.

These verify arithmetic and rules. **Coverage in real samples is not shown** and would need a simulation that refits the models.

## Tasks

- [x] **S0** Class check in `ci_mediation_data()` (1.12.2)
- [x] **S1** (2026-12-27) medfit: request filed (Data-Wise/medfit#820); accessor `mediator_reference_mean()` added ([medfit#829](https://github.com/Data-Wise/medfit/pull/829));
      `nde` and `total` need a medfit later than 0.28.0
- [x] **S2** (2026-12-26) Tell the missingmed session about `effect`, the link-scale warning and its class, **before** merging S4 to S6
- [x] **S3** Register each class on its own
- [x] **S4** `ci()` for interaction fits: all four effects, checks, result shape; `ci_mediation_data()` passes them on, and its messages
      for other classes list the interaction class as supported
- [x] **S5** `effect` on simple and serial fits
- [x] **S6** Outcome scale
- [x] **S7** Fallback messages
- [x] **S8** Help pages for the interaction method, a cookbook recipe, the refcard, README, NEWS
- [ ] **S9** `scripts/check-local.sh`, adversarial review, release matrix

`R/ci*.R` is in `.github/risk-files.txt`, so each PR needs the evidence checklist. With a medfit that has no accessor, `nde` and `total` stop and name
the version needed; `nie` and `pie` work.

## Not in this spec

- `cde`, `int_ref`, `int_med`; parallel, joint, cluster and two-level fits; `SEMFit` with `quant =`.
- `df` for interaction fits, and the `kr_df` default with its simulation.
- The variance of the covariate means.
- Changes to the results of simple, serial or `ProductNormal3` objects.

## Request to medfit (filed 2026-12-26: Data-Wise/medfit#820)

**Title:** Public access to the mediator's reference mean for linear `InteractionMediationData` fits

RMediation plans intervals for the effects of an `InteractionMediationData`. `nie` and `pie` need only `a`, `b` and `theta3`. For a linear mediator and outcome model, with the treatment going from 0 to 1, the other two also need the mean of the mediator at treatment 0, `m_ref`:

    nde   = c_prime + theta3 * m_ref
    total = nde + a * (b + theta3)

`m_ref` is the mediator intercept, plus the covariate coefficients times the covariate means, plus the mean offset. medfit computes it, but the covariate means are only in undocumented attributes of `@data`.

**Request:** a documented accessor that returns `m_ref` as

- `weights`: a named numeric vector. Every name is found once in `names(estimates)` and in both dimnames of `vcov`. It is empty when the model has no intercept and no covariates.
- `constant`: one number, the mean offset (0 without one).

It returns `NULL` when this is not possible: a non-linear model, such as a logistic outcome with `engine = "regmedint"`, where the formula above does not give medfit's `nde`, or a fit that no longer holds what is needed.

**Why weights and not the value alone:** the uncertainty of `m_ref` and its covariance with the other coefficients come from `vcov`. With weights, RMediation can draw all coefficients together and compute `nde` and `total` from the same draw.

**Checked** on one simulated linear fit (n = 250, one covariate, medfit 0.28.0.9000): the weights reproduce `nde` exactly (0.6332012), and 1e6 draws give [0.3777, 0.8879], next to [0.3790, 0.8874] from `confint(parm = "effects")`.

**Scope:** covariate means treated as fixed, as medfit's standard errors do by default. The extra variance from `options(medfit.covariate_mean_variance = TRUE)` is not part of this request.

## Other observations about medfit (nothing filed)

1. A lavaan model with a product column (`XM`) and no `interaction = "XM"` becomes a plain `MediationData` without a message, so `ci()` gives `a*b`
   only (0.270 where `nie` is 0.309). RMediation has no sign of it in the object's paths.
2. In lavaan, `X:M` and a product column give the same estimate and different intervals ([0.153, 0.489] and [0.145, 0.508]). RMediation uses
   medfit's covariance as it is.

## History

Before 1.12.2, `ci_mediation_data()` did not check the class. In every release from 1.5.0 to 1.12.1 it returned `a * b` for a serial fit (0.1446
where the chain is 0.0609) and for an interaction fit (0.2804 where `nie` is 0.3679), without a warning. `ci()` was not affected. The first
draft of this spec deferred `nde` and `total`; decision 2 replaced that.
