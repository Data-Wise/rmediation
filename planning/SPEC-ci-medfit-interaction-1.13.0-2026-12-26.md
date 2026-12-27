# SPEC: `ci()` for medfit interaction fits (1.13.0), and a fix that comes first

**Proposal:** `planning/PROPOSAL-ecosystem-integration-2026-12-26.md`
**Status:** draft for the maintainer's review. No R code written, no issue, no branch.
**Created:** 2026-12-26, against RMediation `dev` `5224e31` (1.12.1 plus #222) and medfit 0.28.0.9000 and 0.21.3.9000.

---

## Slice 0: a wrong answer in a released function

`ci_mediation_data()` never checks the class of its input. It reads `a` and `b`, which other medfit classes also have.
Same simulated data, both medfit versions, no warning or message:

| Call | Returns | What it is | Correct `nie` |
|---|---|---|---|
| `ci_mediation_data(<interaction fit>)` | 0.2804, CI [0.131, 0.462] | `a*b`, the pure indirect effect | 0.3679 |
| `ci_mediation_data(<serial fit>)` | 0.1446, CI [0.055, 0.260] | `a*b`, without the middle path `d` | 0.0609 |

- **Affected:** every release since 1.5.0, when the function was exported, including CRAN 1.11.3.
- **Not affected:** `ci(fit)`, which dispatches on the class (serial fits work, interaction fits stop).
- **Known callers:** missingmed and mediationverse, by reading their `dev` code, pass only simple fits.
- `ci_serial_mediation_data(<simple fit>)` already stops, with an unhelpful message about `@d_path`.

**Fix:** both functions check the class first.

1. `ci_mediation_data()` accepts `MediationData`. It passes a `SerialMediationData` to the serial method, whose result has the
   same `CI`, `Estimate` and `SE` elements. Until slice 1 exists, an interaction fit stops with a message that gives the
   working call (see "Messages").
2. `ci_serial_mediation_data()` accepts `SerialMediationData` only; for a simple fit the message names `ci()`.
3. Anything else stops and names the class it got.
4. NEWS tells users of the two calls above to rerun them.

**Recommendation:** ship this alone as 1.12.2. It is small, and it should not wait for a feature.

## Slice 1: `ci(<InteractionMediationData>)`

### Interface

```r
ci(fit)                                  # nie, exact
ci(fit, effect = "pie")                  # pure indirect effect, exact
ci(fit, type = "MC", n.mc = 1e5)         # nie by simulation
ci(fit, level = .90, type = "asymp")
```

- `effect`: `"nie"` (default) or `"pie"`.
- `type`: `"dop"` (default), `"MC"` or `"asymp"`, as for simple fits. `"all"` stops, because its result has another shape.
- No new export. `ci_mediation_data()` passes an interaction fit to the same internal function.

| `effect` | Definition | As a product of two normals |
|---|---|---|
| `nie` | `int_med + pie` | `a * (b + theta3)` |
| `pie` | `theta2 * beta1` | `a * b` |

The second factor of `nie` is a linear combination of normals, so the pair `(a, b + theta3)` is bivariate normal with
covariance `L V L'`, where `L` has rows `(1, 0, 0)` and `(0, 1, 1)`. `ProductNormal` and its exact routine then apply as they are.

### Scope change: `nde` and `total` are deferred

The proposal put them in this slice. They should wait. `nde = c_prime + theta3 * m_ref`, and `m_ref` needs the covariate
means and any offset, which medfit keeps only in undocumented attributes of `@data` (`medfit_covariate_means`). Reading those
would tie RMediation to medfit's internals. `effect = "nde"` and `effect = "total"` stop with a message that points to
`confint(fit, parm = "effects")`. They come back when medfit exposes the reference mean, which would need a request there.

### Result shape

Today's shapes differ: a simple fit gives `CI` (unnamed), `Estimate`, `SE`, and `MC.Error` for `"MC"`; a serial fit gives `CI`
(named), `Estimate`, `SE`, `type`, `level`, `n.mc`, `k`. New classes use one shape, a superset of the common part:

| Element | Content |
|---|---|
| `CI` | `c(lower = , upper = )` |
| `Estimate` | medfit's own value of the effect |
| `SE` | standard error from the method used |
| `effect` | `"nie"` or `"pie"` |
| `type` | the method used: `"dop"`, `"MC"` or `"asymp"` |
| `level` | confidence level |
| `n.mc`, `MC.Error` | for `"MC"` only |

- **Existing shapes do not change.** `?ci_mediation_data` promises a `type` element that simple fits do not return; correct
  the help page, not the result.
- **`Estimate` is medfit's number**, as agreed. The exact routine reports the mean of the product, `a*(b + theta3) + cov`,
  which differs when the paths are correlated: 0.3651 against 0.3679 for a lavaan fit with `estimator = "MLR"`. Simple fits keep
  their current definition; the help page states the difference.

### Checks

1. **Agreement with medfit.** Compute the effect from the named estimates and compare it with `@nie` or `@pie`; stop if they
   differ by more than `1e-8 * max(1, abs(value))`. Compare this plug-in value, not the exact routine's mean (shifted by the
   covariance) and not the Monte Carlo mean (random).
2. **`effect` is never ignored.** Simple and serial methods swallow unknown arguments today: `ci(simple_fit, effect = "nde")`
   returned the indirect effect, 0.396, where `nde` was 0.773. They now accept `effect = "nie"` and stop on anything else.
3. **`df` stops** for interaction fits. The degrees of freedom of `b + theta3` are a question of their own.

### Outcome scale

The proposal said that medfit refuses interactions with a non-Gaussian outcome. **That holds for its default engine only.**
`engine = "regmedint"` returns an `InteractionMediationData` for a logistic outcome, and check 1 passes there (0.4006 both ways),
so the scale has to be found separately.

| Class | Where the scale is recorded | medfit 0.21.3 | medfit 0.28 |
|---|---|---|---|
| `MediationData` | `@family_m`, `@family_y` | yes | yes |
| `SerialMediationData`, `InteractionMediationData` | `@equations` | no | yes |

- If a recorded link is not the identity: one warning that the effect is a product of link-scale coefficients, not a
  difference in means or probabilities. The numbers do not change.
- If nothing is recorded and `@source_package` is `"regmedint"`: warn that the scale is unknown.
- Otherwise say nothing, and document the gap: a serial logistic fit from medfit 0.21.3 cannot be detected.
- The warning has class `rmediation_link_scale_warning`. missingmed already gives its own (`.warn_link_scale()`) before it calls
  `ci_mediation_data()`, and needs a way to muffle this one.

### Classes that are not supported yet

`ci()` stops for `ParallelMediationData`, `JointMediationData`, `ClusterMediationData`, the two-level classes and `SEMFit`, as it does
now, but with a useful message. It is given in the existing fallback method, so nothing has to be registered for it.

### Messages

Each quoted snippet must run in a test. Verified on 2026-12-26:

```r
# parallel, two mediators (estimate equals medfit's nie)
k <- c("a1", "b1", "a2", "b2")
ci(fit@estimates[k], fit@vcov[k, k], quant = ~ a1 * b1 + a2 * b2)

# SEMFit has no @estimates
k <- c("a", "b")
ci(coef(fit)[k], vcov(fit)[k, k], quant = ~ a * b)

# interaction fit, for the slice 0 message
k <- c("a", "b", "theta3")
ci(fit@estimates[k], fit@vcov[k, k], quant = ~ a * (b + theta3))
```

For the joint, cluster and two-level classes, name the class and say it is not supported; give no formula until one is verified.

### Registration

Register each class on its own. One block registers them all today, so a class missing from an older medfit (Suggests allows
0.8.0) would also disable the ones after it. A missing class is skipped silently; a real failure still gives the startup message.

## Tests

| What | How | Planted defect it must catch |
|---|---|---|
| Slice 0 | Both wrong calls above give the correct value or stop | class check removed |
| Exact `nie`, `pie` | Against quantiles of simulated products, tolerance from the binomial error of the tail | `theta3` dropped from the second factor |
| Correlated paths | lavaan fit with `estimator = "MLR"` | covariance dropped; `var(theta3)` or `2 cov(b, theta3)` dropped |
| `Estimate` | Equals `@nie`, also when `cov != 0` | exact routine's mean returned |
| Agreement check | Replace the formula with a wrong one; `ci()` must stop | check removed |
| Fits that vary options | covariates, `m_star`, `X` coded 0/2, weights, sandwich covariance, `X:M` and product column in lavaan | names looked up by position |
| `effect`, `df`, `type = "all"` | stop where stated, for every method | argument swallowed by `...` |
| Scale warning | logistic simple fit, regmedint interaction, Gaussian fits silent; class of the condition | warning lost, or given for identity links |
| Older medfit | registration with one class hidden | later classes not registered |
| Messages | run each snippet | wrong parameter name |

What the evidence so far does not show: the simulated products were drawn from the same mean and covariance that the exact
routine uses. That verifies the arithmetic, not the coverage in real samples. A coverage claim would need a simulation that
refits the models.

## Tasks

- [ ] **S0** Class checks, message, tests, NEWS (own PR; 1.12.2 if approved)
- [ ] **S1** Tell the missingmed session about `effect`, the link-scale warning and its class, **before** merging S4 or S5
- [ ] **S2** Register each class on its own
- [ ] **S3** `ci()` for interaction fits: exact, MC, asymptotic, result shape, agreement check
- [ ] **S4** `effect =` on simple and serial fits
- [ ] **S5** Link-scale warning
- [ ] **S6** Messages for unsupported classes
- [ ] **S7** `?ci_mediation_data`, `?ci`, a cookbook recipe, the refcard row, README table, NEWS
- [ ] **S8** `scripts/check-local.sh`, adversarial review, release matrix

`R/ci*.R` is in `.github/risk-files.txt`, so each PR needs the evidence checklist.

## Not in this spec

- `nde`, `total`, `cde`, `int_ref`, `int_med`; parallel, joint, cluster and two-level fits; `SEMFit` with `quant =`.
- `df` for interaction fits, and the `kr_df` default with its simulation.
- Changing the shapes that simple, serial or `ProductNormal3` results have today.

## Upstream questions for medfit (nothing filed)

1. Could it expose the reference mean of the mediator? That unblocks `nde` and `total`.
2. A lavaan model with a product column (`XM`) and no `interaction = "XM"` becomes a plain `MediationData`, with no message, so
   `ci()` gives `a*b` only (0.270 where `nie` is 0.309). RMediation cannot detect this.
3. In lavaan, `X:M` and a product column give the same estimate and different intervals ([0.153, 0.489] and [0.145, 0.508]).
   RMediation uses medfit's covariance as it is.

## Decisions for the maintainer

1. **Ship slice 0 first as 1.12.2?** Recommended: yes.
2. **Defer `nde` and `total`?** Recommended: yes. This changes the agreed proposal.
3. **Accept the result shape above?** Recommended: yes. Every later class inherits it.
