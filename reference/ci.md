# Confidence Interval

Generic function for computing confidence intervals.

## Usage

``` r
ci(object, ...)
```

## Arguments

- object:

  A distribution object or numeric vector of means.

- ...:

  Additional arguments passed to methods.

## Value

A confidence interval (numeric vector of lower/upper bounds, or a list)
as returned by the dispatched method.

## Details

For numeric estimates, pass them as the first argument by position,
followed by their covariance matrix:
`ci(c(a = .5, b = .4), Sigma, quant = ~ a * b)`. The estimates cannot be
named `mu`, because the generic dispatches on its first argument,
`object`. The other arguments are `Sigma` (a covariance matrix, or its
lower triangle by column), `quant` (a one-sided formula in the names of
the estimates), `alpha` (default 0.05), `type` (`"MC"`, `"asymp"` or
`"all"`), `n.mc`, `plot`, `plotCI`, `H0`, `mu0` and `Sigma0`.

For numeric vectors or lavaan fits with a formula quantity, the Monte
Carlo component reports MCError as the sampling standard error of the
simulated mean (SE / sqrt(n.mc)); this is not the error of the interval
endpoints. With H0 = TRUE, the Monte Carlo result contains the
alternative and null results. The type = "all" route preserves H0, mu0
and Sigma0 for its MC component; the asymptotic component remains the
interval at the supplied estimates.

## Monte Carlo intervals with t draws

With `type = "MC"`, the argument `df` gives each coefficient its own
degrees of freedom, and the coefficients are drawn from t distributions
instead of normal ones:
`ci(c(a = .5, b = .4), Sigma, quant = ~ a * b, df = c(a = 8, b = 12))`.
Give one positive number per coefficient; `Inf` keeps that coefficient
normal. Named values are matched by name, and need names on the
estimates too; unnamed values follow the order of the estimates, or, for
a lavaan fit, the order in which the coefficients first appear in
`quant`. `df` works for numeric estimates,
[`ProductNormal`](https://data-wise.github.io/rmediation/reference/ProductNormal.md)
objects, simple and serial medfit fits, and lavaan fits with a `quant`
formula. The default, `NULL`, gives normal draws.

It is meant for estimates whose standard errors have few degrees of
freedom, such as estimates pooled over a few imputed datasets with
Rubin's rules (Barnard & Rubin, 1999). For a single coefficient the
interval is the usual t interval. For several, correlated normal scores
with the correlation in `Sigma` are each converted to the t value with
the same probability (a Gaussian copula). We know of no published study
of this construction for indirect effects.

When a factor is itself a sum, such as `b + theta3 * x` in a model with
a treatment-by-mediator interaction, pass the sum as one coefficient,
with its own variance and degrees of freedom. The separate terms have
different degrees of freedom, and the result would depend on how the
treatment is coded.

`Estimate`, `SE` and the Monte Carlo error still describe normal draws,
because a t distribution with 2 or fewer degrees of freedom has no
variance. Only the interval, and `p` where it is returned, use the t
draws.

## References

Barnard, J., & Rubin, D. B. (1999). Small-sample degrees of freedom with
multiple imputation. *Biometrika*, **86**(4), 948–955.
[doi:10.1093/biomet/86.4.948](https://doi.org/10.1093/biomet/86.4.948)

## Examples

``` r
pn <- ProductNormal(mu = c(0.5, 0.3), Sigma = diag(2) * 0.1)
ci(pn)
#> $CI
#> [1] -0.1842979  0.6573154
#> 
#> $Estimate
#> [1] 0.15
#> 
#> $SE
#> [1] 0.2097618
#> 
```
