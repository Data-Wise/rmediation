<!-- DRAFT: the maintainer reviews and uploads. Hold lifted 2026-11-30. Remaining PENDING: confirm CRAN's medfit is still >= 0.8.0 on submission day. -->

## Submission summary

This is an update of **RMediation** from 1.6.1 (CRAN) to **1.11.3**.
It spans 1.7.0 to 1.11.3; NEWS.md carries every section.

- **Correctness fix:** `pprodnormal3()` (CDF of the product of three normals, used for serial indirect effects) returned
  materially wrong probabilities when the covariance of the first two components was ill-conditioned (24% error at a
  correlation of 0.999). The default integrator is now `method = "gauss"`; the previous `"hcubature"` method stays
  available for cross-checking. This changes returned values for ill-conditioned input (see NEWS 1.7.0).
- New: exact densities (`dprodnormal()`, `dprodnormal3()`), `qprodnormal3()`, `mbco_product_null()`,
  `ml_omitted_confounder()`, vector-valued `dist_quantile()`, and S7 distribution classes.
- New: `mbco(h0, h1, type = "asymp")` for two fitted medfit `SEMFit` objects (medfit in Suggests, `>= 0.8.0`, on CRAN; the OpenMx paths are unchanged).
- Registers the nullable property unions of `MBCOResult` with S4, so the package installs and loads with S7 1.0.0 (1.11.2).

## Test environments

- Local, macOS arm64, R 4.6.2, on the 1.11.3 source tarball (904 KB): `R CMD check --as-cran` Status OK (0 errors, 0 warnings, 0 notes), CRAN incoming feasibility OK (online); `_R_CHECK_DEPENDS_ONLY_=true R CMD check --as-cran --ignore-vignettes`: no errors or warnings; one transient NOTE (HTTP 503 from GitHub for a URL in NEWS.md, which returns 200 now and passed in the first run above).
- win-builder (2026-11-30, tarball `RMediation_1.11.3.tar.gz`): R-devel (r90926), R 4.6.2 (release) and R 4.5.3 (oldrelease), all Status OK.
- R-universe (data-wise.r-universe.dev, 1.11.3 at commit 29b65ce): linux R-devel and R-release, macOS R-release and R-oldrel, Windows R-devel, R-release and R-oldrel, wasm, source: all OK.
- GitHub Actions `R-CMD-check` (Ubuntu, R-release) on `main` at the release commit: success.

## R CMD check results

0 errors | 0 warnings | 0 notes (local and win-builder, all three R versions).

## Downstream dependencies

One CRAN reverse dependency, **medfit** (Suggests; checked 2026-11-30 with `tools::package_dependencies(reverse = TRUE)`). medfit 0.21.3 (CRAN) was checked with `R CMD check --as-cran` against the 1.11.3 tarball installed in a private library, `NOT_CRAN=false`: tests [ FAIL 0 | WARN 0 | SKIP 216 | PASS 5023 ]. The only finding was the expected "insufficient package version (0.21.3 already on CRAN)" warning from re-checking a published tarball. Not run: `NOT_CRAN=true` (the full medfit suite).

## Other notes

- Suggests: medfit (`>= 0.8.0`, on CRAN, 0.21.3) is used only behind `requireNamespace()` and a version gate; OpenMx tests and examples are guarded.
- The jump from 1.6.1 to 1.11.3 is large; NEWS.md carries every section, and `?changes-since-cran` style summary is in the site article "Changes since CRAN".
- No `Remotes`, no compiled code, no non-API entry points.
