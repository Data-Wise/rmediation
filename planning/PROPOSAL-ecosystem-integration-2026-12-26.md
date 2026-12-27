# Proposal: `ci()` works on every medfit fit

Date: 2026-12-26 | Status: direction agreed in a grilling session; no code written; 1.13.0 SPEC drafted: `planning/SPEC-ci-medfit-interaction-1.13.0-2026-12-26.md`. Corrected the same day where that work showed this file wrong (marked below).

## Problem statement

How might we let an applied analyst who has fitted a mediation model in medfit get a trustworthy interval for the
indirect effect from `RMediation::ci()`, whatever kind of model it is, and a clear reason when that is not possible?

## What is true today

Probed on 2026-12-26 with RMediation 1.12.1 and medfit's `dev` (0.27 and 0.28), in scratch copies.

| medfit object | `RMediation::ci()` | medfit's own effect interval |
|---|---|---|
| `MediationData`, `SerialMediationData` | works | delta method |
| `InteractionMediationData`, `ParallelMediationData` | error: "No method defined for class" | delta method |
| `JointMediationData`, `ClusterMediationData`, two-level classes | no method registered (read in the code, not run) | delta method |
| `SEMFit` | error: "No method defined for class" | labeled parameters only |

- **The gap is a good interval, not any interval.** medfit warns that its delta interval "may be inaccurate" for parallel
  and joint fits, and calls it an approximation for interaction fits.
- **The engine already exists.** For an interaction fit, `nie = a * (b + theta3)` is a product of two normals, so the exact
  method applies. One simulated dataset (n = 400, estimate 0.3854): exact [0.2355, 0.5564], Monte Carlo with 2 million
  draws [0.2354, 0.5563], medfit's delta method [0.2255, 0.5454].
- **Few clusters:** `ClusterMediationData` stores Kenward-Roger df (`kr_df`). medfit uses them for the paths but not for the
  indirect effect. RMediation's `df` argument (1.12.0) can.
- **Other links:** probmed reads medfit objects and shares nothing with RMediation. missingmed imports both. medrobust
  has no code link to any of them.

## Recommended direction

Give `ci()` a method for each medfit class. A method does one thing: state the effect as a product or a sum of the named
paths, then call the routines that already exist. No new statistics, no new package, no wrapper object. That keeps the
November decision against a `mediate()` pipeline (`mediationverse/planning/DESIGN-mediate-pipeline-2026-11-17.md`).

RMediation owns the small table of effect formulas for now, because medfit releases often. Each call compares its point
estimate with medfit's own value and stops if they differ, so a change in medfit shows up as an error and not as a
wrong interval. If the table proves stable, medfit can publish the formulas later and the other packages can read them.

Siblings change very little: one line of warning text in medfit, and worked examples. Each needs its own go-ahead.

## Decisions

| Question | Decision |
|---|---|
| Who it is for | Applied analysts who fit in medfit |
| Success | Every medfit class gives an interval or a clear reason why not |
| Repos | RMediation first; sibling changes are small and approved one by one |
| Formula owner | RMediation, checked against medfit's value on every call |
| Plain `ci(fit)` | The indirect effect that medfit's `nie()` reports; `effect =` for others (`"nde"`, `"total"`, `"pie"`, one mediator) |
| Method | Exact when the effect is a product of two or three normals, Monte Carlo when it is a sum; the result names the method |
| Nonlinear outcome | Same numbers as now, plus one warning that `a*b` is on the link scale |
| Stored `kr_df` | Used by default through t draws, with the df shown; `df = Inf` turns it off. **Gated on the simulation below** |
| `SEMFit` | Accepts `quant = ~ a*b`, like a lavaan fit; without it, an error that shows both ways forward |
| medfit's `confint()` | Unchanged; its warning also names `RMediation::ci()` |
| medrobust | One worked example on 0/1 data |
| probmed | One worked example: one fit, its interval and its P_med |
| MBCO | Not merged; a table says which function fits which object |

## MVP scope: 1.13.0

In:

1. `ci()` for `InteractionMediationData`: exact for `nie` and `pie`, through `effect =`; `nde` and
   `total` by Monte Carlo. **Decided:** 1.13.0 waits until medfit exposes the mediator's reference mean, which they need.
2. The check against medfit's own value.
3. The link-scale warning. **Corrected:** interaction fits need it too, because `engine = "regmedint"` allows a logistic outcome.
4. A specific error for every class not supported yet, naming the `quant =` workaround.
5. Method registration one class at a time. Today one block registers them all, so a class missing from an older medfit
   (Suggests allows 0.8.0) would also disable the ones after it.

Out: everything in the later slices.

| Slice | Content | Gate |
|---|---|---|
| 1.12.2 | **Added:** `ci_mediation_data()` returns a wrong effect for serial and interaction fits | Shipped 2026-12-26 |
| 1.13.0 | Interaction fits, as above | Known-answer tests against simulation; planted defects caught |
| 1.14.0 | Parallel and joint fits; `SEMFit` with `quant =` | 1.13.0 result shape unchanged after use |
| 1.15.0 | Cluster and two-level fits; `kr_df` default | Coverage simulation passes |
| Alongside | medfit warning text; probmed and medrobust examples; MBCO table | Your OK per repo |

Version numbers are placeholders. All are GitHub releases while the CRAN hold stands.

## Key assumptions to validate

**Must be true**

- [ ] medfit's path names and `vcov` stay stable across releases. *Test:* a contract test on the names each formula needs,
      run against CRAN medfit and medfit `dev`.
- [ ] The formulas match medfit's definitions for every option, such as `m_star`, exposure coding and covariates. *Test:*
      compare with `nie()`, `nde()` and `te()` on fits that vary each option, not only on defaults.

**Should be true**

- [ ] t draws with `kr_df` improve coverage with few clusters. **Not shown yet**, and the main statistical risk: the copula
      treats the paths' t distributions as linked through the normal scores. *Test:* a small coverage simulation (10, 20
      and 40 clusters; normal draws against t draws) before the default ships. If it does not help, `df` stays opt-in.
- [ ] One default effect is enough for interaction and parallel fits. *Test:* write the example article first and see
      whether it needs `effect =` in the first call.

**Might be true**

- [ ] missingmed can later pass its pooled interaction fit straight to `ci()` and drop its own formula.

What could kill this: medfit changes its classes faster than RMediation can follow. The check against medfit's value limits
the harm to an error message, but frequent errors would still make `ci()` feel broken.

## Not doing (and why)

- **A `mediate()` pipeline or combined report:** rejected in November; `medfit::med()` is already the entry point.
- **`confint()` in medfit calling RMediation:** the same script could give different numbers on two machines.
- **A medrobust helper:** `bound_ne()` needs 0/1 variables and a misclassification region only the analyst can choose, so a
  helper would reject most fits or hide that choice.
- **A combined interval and P_med table:** it needs an owner, and an example gives the same value.
- **Merging the MBCO functions:** they serve different fitted objects, and manuscripts depend on them.
- **New CRAN dependencies:** medfit stays in Suggests.
- **All classes in one release:** interaction fits test the whole design at a fraction of the review.

## Open questions

- Result shape (the SPEC proposes one): keep the list that `ci(<ProductNormal>)` returns, with `effect` and `method` added, or the richer list that
  serial fits return? The two already differ.
- Two-level fits: medfit reports within, between and combined effects. Which one is the default?
- Covariates: **answered.** medfit treats the covariate means as fixed unless `medfit.covariate_mean_variance` is set.
- FIML fits: medfit marks some indirect-effect inference as unavailable. Should `ci()` refuse in the same cases?

## Next step

A SPEC for the 1.13.0 slice that settles the result shape first, since every later class inherits it.
