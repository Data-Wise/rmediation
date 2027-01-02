# CLAUDE.md for RMediation Package

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository. For global workflow rules — git, branch guards, worktrees, pre-PR/release checklists, hooks, and tooling notes — see `~/.config/opencode/AGENTS.md`.

---

## About This Package

**RMediation** provides confidence intervals for nonlinear functions of model parameters (e.g., indirect effects) in mediation analysis. It implements parametric, semiparametric, and non-parametric methods with emphasis on exact distribution theory and robust bootstrap procedures.

### Core Mission

Provide statistically rigorous tools for quantifying mediation mechanisms through Distribution of Product (DOP), Model-Based Constrained Optimization (MBCO), and Monte Carlo methods.

### Key Methods

| Method | Description | Use When |
|--------|-------------|----------|
| **DOP** | Exact distribution of product | Accuracy matters, two-variable product |
| **MC** | Monte Carlo sampling | Flexibility needed, complex functions |
| **MBCO** | Bootstrap chi-squared tests | Hypothesis testing for indirect effects |
| **Asymptotic** | Delta method (Sobel) | Quick approximation (not recommended for inference) |

---

## Common Development Commands

```r
# Install dependencies and check package
remotes::install_deps(dependencies = TRUE)
rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")

# Development workflow
devtools::load_all()
devtools::document()
devtools::test()
```

---

## Coding Standards

### R Version and Style

- **Minimum R version**: 3.5.0
- **Style**: Mixed camelCase and snake_case (legacy codebase)
- **Functional approach**: Vectorize operations, avoid loops
- **Namespacing**: Use explicit `package::function()` for non-base functions

### Naming Conventions (Current Codebase)

| Type | Convention | Examples |
|------|------------|----------|
| Main functions | camelCase | `medci()`, `qprodnormal()`, `pprodnormal()` |
| Internal helpers | camelCase lowercase | `medciMeeker()`, `medciMC()` |
| Arguments | dot.case | `mu.x`, `mu.y`, `se.x`, `se.y`, `rho` |

**Note**: When adding new functions, maintain consistency with existing patterns.

---

## Code Architecture

### Core Functions

| Function | Purpose | Use For |
|----------|---------|---------|
| `medci()` | Product a*b CIs | Two-variable indirect effects |
| `ci()` | General nonlinear function CIs | Complex mediation models, formulas |
| `mbco()` | Chi-squared tests: OpenMx (bootstrap or asymptotic) or two medfit `SEMFit` fits (asymptotic only) | Hypothesis testing H₀: indirect = 0 |
| `mbco_product_null()` | OpenMx product-null test: one fixed-at-zero null per path, result of the largest-p branch (`@branch`); exact, no wrong branch (issue #35) | Testing `a*b = 0` with OpenMx |
| `ml_omitted_confounder()` | Omitted-confounder sensitivity grid for 1-1-1 multilevel mediation (Tofighi & Kelley, 2016); default screen keeps positive-definite points only, `screen = "none"` reproduces the paper's tables (PR #48, merged to dev) | Sensitivity of indirect effects |

### Distribution Functions

- `pprodnormal()` / `qprodnormal()`: CDF and quantile for product of two normals
- `pprodnormal3()`: CDF for the product of **three** normals (serial indirect
  effects `a1 * a2 * b`); takes a vector of `q` (a single `q` runs the scalar path
  `.pprodnormal3_one()`); `lower.tail = FALSE` integrates the upper tail directly;
  `p_prod3()` is a superseded alias
- `qprodnormal3()`: quantile of the product of three normals; inverts `pprodnormal3()` (both
  tails) and shares `.qprodnormal3_one()` with `dist_quantile()` on a `ProductNormal3`
- `pMC()` / `qMC()`: Monte Carlo-based for arbitrary functions
- `dprodnormal()` / `dprodnormal3()`: exact densities of the product of two / three normals
  (Bessel K0 for zero-mean K = 2; Rohatgi/Glen integral otherwise; K = 3 is a 1-D integral of
  the K = 2 density conditioned on the first factor). Log singularity at exactly 0 (`Inf`).
- Point masses (zero variance) have the right-continuous CDF everywhere; `|rho| = 1` in
  `.dop_cdf()` uses Meeker & Escobar's (1994) quadratic-root closed form, not a step integral.

**`pprodnormal3()` integrator (v1.7.0+):** the default is `method = "gauss"` —
tensor-product Gauss-Legendre on a domain partitioned at the coordinate axes,
with node count escalated until successive rules agree to `tol`. Do **not**
switch the default back to `"hcubature"`: it returns silently wrong values on
ill-conditioned covariance (24% error at rho = 0.999, up to 92% relative in the
lower tail) and exactly `0` at large standardized means. It is retained only for
cross-checking. See `SPEC-27-prod3-integrator.md` and issue #27.

Two invariants in `R/prod3_core.R` that look like bugs and are not — both carry
explanatory comments and regression tests, so read those before "fixing" either:

- The truncation bound is **derived** from a tail-mass argument
  (`.prod3_bound()`), never tuned. Truncation error is a bias, and bias is
  invisible to the self-consistency check.
- The domain splits at 0 even when `|m| > bound`, which gives one cell reversed
  limits and negative weights. The two cells telescope to the intended box.

### Key Dependencies

- **lavaan**: SEM parameter extraction
- **OpenMx**: For MBCO model-based tests (Suggests)
- **MASS**: Multivariate normal sampling
- **checkmate**: Input validation
- **S7**: Object-oriented programming system

**Note**: Dependencies reduced in development version. Internal implementations replace `e1071` and `modelr`. `generics` is imported again since 1.13.1: `tidy()` has to be the function that broom and medfit use, never one of our own.

---

## Testing Strategy

### Coverage Targets

- **Target**: >80% overall
- Compare to published examples (MacKinnon et al. 2007, Tofighi & MacKinnon 2011)
- Test CI method consistency (DOP ≈ MC for large n.mc)
- Test edge cases: small n, high correlation rho, near-zero effects

---

## CI Policy

Code coverage and expensive GitHub checks (the R-CMD-check matrix, `semfit-mbco`, `test-coverage`, `pkgdown`, `lint`) run only
for merge to `main`, for releases and on `workflow_dispatch`. PRs to `dev` and pushes to `dev` start none of them; they
are gated locally with `scripts/check-local.sh` (workflow triggers, docs currency, lint, the issue #84 gate, tests, then
`R CMD check`) and rforge (`/rforge:r:cycle`). `main` requires the status check `ubuntu-latest (release)`: keep that
trigger and job name. `R-CMD-check` has one leg, `ubuntu-latest (release)`, the only automatic GitHub check; macOS, Windows and R-devel live in
`cross-platform-check.yaml` (dispatch only). Its R-devel leg runs with `_R_CHECK_DEPENDS_ONLY_=true` (hard dependencies
only), so an unguarded use of a Suggests package in an example or test fails there; `scripts/check-local.sh --depends-only`
is the local equivalent. The issue #84 gate (`scripts/verify-constraint-not-enforced.R`, about 2 s) is its own workflow and job,
`issue-84-gate.yaml`, not a step of `R-CMD-check`: a step there would fail `main`'s required check, so a red gate would block
the release. It runs for `main`, releases and dispatch, with no path filter and no `continue-on-error`; `check-local.sh`
runs it first. Plan and decisions:
`planning/PLAN-mechanical-checks-2026-10-30.md`. One cheap check does run on PRs to `dev`: `risk-tier` (a stdlib Python
script, no R install). A PR that changes a file listed in `.github/risk-files.txt` must carry the evidence checklist from
`.github/PULL_REQUEST_TEMPLATE.md` in its body; a release PR from `dev` skips the checklist but must carry a `Ships: #N, #M` body line naming the PRs it ships. It is advisory, not a required check. **Before a release, run `scripts/pre-release-matrix.sh`** on `dev` (after the last feature PR, before the version bump): it dispatches `R-CMD-check`, `cross-platform-check` (with the medfit tests on the newest medfit release), `lint` and `test-coverage` (the whole suite with medfit 0.8.0, the oldest supported; it failed on `main` after the 1.13.0 merge because nothing ran it before), waits, and prints each job's result (a workflow GitHub has not registered from `main` yet is reported `NOT RUN` and the run ends `PARTIAL`, exit 1, unless `--allow-partial`; `scripts/test-pre-release-matrix.sh` covers this), so the Linux and Windows runs happen before the release PR rather than on it. `check-local.sh` is single-platform (macOS here); the 1.11.0 rounding bug (#174) passed it and failed on Linux and Windows only on the release PR (#178).

**Releasing.** After the bump, merge the release PR (`dev` into `main`, merge commit) and use `scripts/release.sh`: `status` checks the tip of `main`
(six workflows green, no stale documents, the tag free) and changes nothing; `publish --notes FILE` does the same, and only with `--yes` tags,
publishes, waits for the site and checks its links; `verify` checks the live site again. **An agent never adds `--yes` without the maintainer's
explicit go-ahead for that version.** It never uploads to CRAN. The merge to `main` builds the site but does not deploy it: `scripts/site-deploy-ok.sh`
lets `pkgdown.yaml` deploy only from the tip of `main` once the tag `v<Version>` is part of it, so the push of the tag deploys.
`scripts/check-release-docs.py` (in `check-local.sh`) finds stale versions in the README, the articles, CITATION.cff and this file, wording such as
"new after 1.12.2" once it is released, medfit versions that the code does not name, and exported functions that no article names.

---

## Ecosystem Coordination

RMediation is an **application package** in the mediationverse ecosystem.

### Ecosystem Resources

| Resource | URL |
|----------|-----|
| Ecosystem Coordination | https://github.com/data-wise/medfit/blob/main/planning/ECOSYSTEM.md |
| Development Roadmap | https://data-wise.github.io/mediationverse/articles/roadmap.html |
| Package Status Dashboard | https://github.com/data-wise/mediationverse/blob/main/STATUS.md |

### Related Packages

| Package | Purpose | Role | Website |
|---------|---------|------|---------|
| mediationverse | Meta-package (loads all) | Umbrella | https://data-wise.github.io/mediationverse/ |
| medfit | Model fitting, extraction, bootstrap | Foundation | https://data-wise.github.io/medfit/ |
| probmed | Probabilistic effect size (P_med) | Application | https://data-wise.github.io/probmed/ |
| RMediation | Confidence intervals (DOP, MBCO) | Application | https://data-wise.github.io/rmediation/ |
| medrobust | Sensitivity analysis | Application | https://data-wise.github.io/medrobust/ |
| medsim | Simulation infrastructure | Support | https://data-wise.github.io/medsim/ |

### Integration with medfit (v1.5.0)

medfit integration is **implemented** as of 2026-06: `ci()` consumes medfit
`MediationData`/`SerialMediationData` objects, extracting the path covariance by
parameter name (the `a, d1, ..., b, c_prime` contract). The serial-mediation
pipeline (`ci_serial_mediation_data()`) is verified end-to-end against medfit's
released serial extractor (medfit >= 0.2.0), for both lavaan and lm/glm chains.

**v1.5.0 shipped (2026-06-18):** medfit is on CRAN (v0.2.0+). `Remotes:
data-wise/medfit` was removed from DESCRIPTION; medfit is pinned in **Suggests**
at `>= 0.2.0` and intentionally kept there — all usage in `R/ci_medfit.R` is
guarded by `requireNamespace()`, satisfying the Suggests contract. Do NOT promote
to Imports.

### SEMFit MBCO route and release status (2026-10-13)

`mbco(h0, h1, type = "asymp")` accepts two fitted medfit `SEMFit` objects
(`R/mbco_semfit.R`, added in PR #41). It calls `stats::anova(h1, h0)`, never
refits, requires medfit >= 0.8.0 (version-gated; older medfit gets a clear
error), and does not need OpenMx. The OpenMx paths are unchanged.

**RMediation 1.11.3 was submitted to CRAN by the maintainer on 2026-11-30 and published on 2026-12-01 (the hold was lifted on the submission day)** (win-builder devel, release and oldrelease passed clean on the 1.11.3 tarball); uploads are the maintainer's step, so never start one without an explicit instruction. CRAN serves 1.11.3. The
latest GitHub release is 1.13.0 (intervals for medfit interaction fits; `nde` and `total` need medfit 0.29.0 or later; GitHub only, CRAN releases on hold since 2026-12-26), cut from `dev` with the SEMFit route included; the earlier 1.7.1 candidate on
`release/1.7.1` (draft PR #46, route removed) is superseded and closed. A CRAN candidate keeps the route (decision 2026-11-30: Suggests `medfit (>= 0.8.0)`, candidate version 1.11.3,
win-builder clean first). Never start `devtools::submit_cran()` without an explicit
instruction. The route is no longer labeled experimental (maintainer decision 2026-10-31: medfit dropped the label
in 0.11.0). The medfit condition (a release with `fixed_x` and observed mean structure on CRAN) is met: medfit 0.21.3 is on CRAN
(2026-11-28) and Suggests is now `medfit (>= 0.8.0)`. The maintainer lifted the hold on 2026-11-30. Criteria:
`.STATUS`, 2026-10-31 entries. Decisions and
reasons: `planning/GRILL-semfit-dependency-policy-2026-10-12.md` (gitignored but
force-tracked), `.STATUS`.

---

## Key References

- Craig (1936): Frequency function of product of two normals
- MacKinnon et al. (2007): PRODCLIN distribution of product
- Meeker & Escobar (1994): CDF computation algorithm
- Tofighi & MacKinnon (2011): RMediation R package
- Tofighi (2020): MBCO bootstrap methods

---

**Last Updated**: 2026-11-09
