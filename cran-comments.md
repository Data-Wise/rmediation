<!-- DRAFT for 1.12.2, 2026-12-26. CRAN RELEASES ARE ON HOLD (user decision, 2026-12-26): this file does not lift the hold.
     The maintainer reviews and uploads. Remove this banner before building the tarball.
     PENDING before any submission:
     1. The maintainer lifts the hold.
     2. win-builder (devel, release, oldrelease) on the 1.12.2 tarball: a maintainer step.
     3. On the day: CRAN accepts submissions, its medfit is still >= 0.8.0, and the time since 1.11.3 (2026-12-01) is
        acceptable under the CRAN policy on update frequency. -->

## Submission summary

This is an update of **RMediation** from 1.11.3 (on CRAN since 2026-12-01) to **1.12.2**.

**Reason for an update this soon:** 1.11.3 returns a wrong result without a warning. `ci_mediation_data()` did not check
which class of medfit object it was given. For a serial mediation fit it left out the paths between the mediators, and for
a fit with a treatment-by-mediator interaction it left out the interaction. The first case now gives the correct effect;
the second stops with an explanation.

Other changes, all in NEWS.md:

- `ci()`, `ci_mediation_data()` and `ci_serial_mediation_data()` take `df`, for Monte Carlo intervals with t draws. Without
  `df`, the draws are as before.
- `ci()` on a lavaan fit with a formula now uses `type` and `n.mc`, which it ignored. Calls that set them can give
  different results.
- `citation("RMediation")` works, and `summary()` of a `ProductNormal` prints tables.

## Test environments

- GitHub Actions (2026-12-26), on the source of the release: Ubuntu, macOS (arm64) and Windows with R 4.6.2, and Ubuntu with
  R-devel (2026-12-25 r91158) and hard dependencies only. All `Status: OK`, tests included.
- Local, macOS (arm64), R 4.6.2: `R CMD check --as-cran` on the tarball built from the release tag, with tests, vignettes and the PDF
  manual: `Status: OK`, CRAN incoming feasibility OK.
- win-builder: PENDING.

## R CMD check results

0 errors | 0 warnings | 0 notes on the platforms above. PENDING: win-builder.

## Downstream dependencies

One CRAN reverse dependency, **medfit** (Suggests; read from the CRAN package database on 2026-12-26). medfit
0.21.3 from CRAN was checked with `R CMD check --as-cran --no-manual` against RMediation 1.12.2: tests [ FAIL 0 | WARN 0 | SKIP 216 |
PASS 5023 ]. The only finding was the expected "insufficient package version" warning from re-checking a published version.

## Other notes

- Suggests: medfit (`>= 0.8.0`; CRAN has 0.21.3) is used only behind `requireNamespace()`; OpenMx tests and examples are guarded.
- No change in dependencies, `NAMESPACE` or minimum R version since 1.11.3. No `Remotes`, no compiled code.
