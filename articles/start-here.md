# Where to Start

**Use this when** you have not used RMediation before, or you know what
you have and need the right function. **You get** one function and one
page to open next. **Time:** two minutes.

## 1. Install

CRAN serves RMediation 1.6.1. The latest release is 1.11.3, on GitHub:

``` r

pak::pak("Data-Wise/rmediation@v1.11.3")
```

The [README](https://github.com/Data-Wise/rmediation#installation) has
the other routes (r-universe, `remotes`). To skip R entirely, the [Shiny
apps](https://data-wise.github.io/mediation-apps/) run the core interval
methods in a browser.

## 2. Pick by what you have

| You have | Use | Open |
|----|----|----|
| Estimates and standard errors of `a` and `b` (for example from a published paper) | [`medci()`](https://data-wise.github.io/rmediation/reference/medci.md) | [CI methods comparison](https://data-wise.github.io/rmediation/articles/methods-comparison.md) |
| A fitted `lavaan` model with `:=` definitions | `ci(fit)` | [Indirect effects in a lavaan model](https://data-wise.github.io/rmediation/articles/indirect-effects-lavaan.md) |
| A serial chain `X -> M1 -> M2 -> Y` fit with lm, glm or lavaan | [`medfit::extract_mediation()`](https://data-wise.github.io/medfit/reference/extract_mediation.html), then [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) | [Serial mediation with medfit](https://data-wise.github.io/rmediation/articles/serial-mediation-with-medfit.md) |
| A mean vector and covariance for any function of parameters | [`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) with a formula, or [`qMC()`](https://data-wise.github.io/rmediation/reference/qMC.md) and [`pMC()`](https://data-wise.github.io/rmediation/reference/pMC.md) | [Cookbook](https://data-wise.github.io/rmediation/articles/cookbook.md) |
| Two nested OpenMx models, to test an indirect effect | [`mbco()`](https://data-wise.github.io/rmediation/reference/mbco.md), or [`mbco_product_null()`](https://data-wise.github.io/rmediation/reference/mbco_product_null.md) for `a*b = 0` | [Testing an indirect effect with MBCO](https://data-wise.github.io/rmediation/articles/mbco.md) |
| Two fitted medfit `SEMFit` objects | `mbco(h0, h1, type = "asymp")` | [MBCO on medfit SEM models](https://data-wise.github.io/rmediation/articles/mbco-semfit.md) |
| A two-level (1-1-1) model and a worry about an omitted confounder | [`ml_omitted_confounder()`](https://data-wise.github.io/rmediation/reference/ml_omitted_confounder.md) | [Omitted-confounder sensitivity](https://data-wise.github.io/rmediation/articles/omitted-confounder-sensitivity.md) |
| The CDF, quantile or density of a product of two or three normals | [`pprodnormal()`](https://data-wise.github.io/rmediation/reference/pprodnormal.md), [`qprodnormal()`](https://data-wise.github.io/rmediation/reference/qprodnormal.md), [`dprodnormal()`](https://data-wise.github.io/rmediation/reference/dprodnormal.md) and the `*3` versions | [Quick Reference](https://data-wise.github.io/rmediation/articles/refcard.md) |

## 3. Pick an interval method

| Method | Use when |
|----|----|
| **DOP** (distribution of the product) | The default for a product of two or three coefficients. Exact. |
| **Monte Carlo** | A flexible function of the estimates, or four or more factors. |
| **Asymptotic (delta method, Sobel)** | A quick approximation. Not recommended for inference. |

[CI methods
comparison](https://data-wise.github.io/rmediation/articles/methods-comparison.md)
runs all three on one example.

## 4. Where to go next

- A first runnable example: [Getting
  Started](https://data-wise.github.io/rmediation/articles/getting-started.md).
- Short recipes that run as written:
  [Cookbook](https://data-wise.github.io/rmediation/articles/cookbook.md).
- Which function answers which question: [Quick
  Reference](https://data-wise.github.io/rmediation/articles/refcard.md).
- Moving from the CRAN version: [What changed since CRAN
  1.6.1](https://data-wise.github.io/rmediation/articles/changes-since-cran.md).
- Writing it up: [Reporting RMediation in a
  paper](https://data-wise.github.io/rmediation/articles/reporting.md).
- Why the numbers behave as they do: [Technical
  Notes](https://data-wise.github.io/rmediation/articles/technical-notes.md).
- What is settled, on hold, and possible: [Status and
  Roadmap](https://data-wise.github.io/rmediation/articles/roadmap.md).
