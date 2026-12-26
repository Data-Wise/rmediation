# Getting Started with RMediation

## Introduction

The RMediation package provides rigorous statistical methods for
mediation analysis in observational and experimental designs. It
addresses the known limitations of normal-theory confidence intervals
(e.g., Sobel test) by implementing advanced methods that account for the
non-normal distribution of the indirect effect.

## Basic Usage

### Single Mediator Analysis

To compute a confidence interval for a single mediator using summary
statistics:

``` r

# Example: Single mediator with known coefficients and standard errors
result <- medci(
  mu.x = 0.5, # Effect of X on M
  mu.y = 0.6, # Effect of M on Y (controlling for X)
  se.x = 0.08, # Standard error of a path
  se.y = 0.04, # Standard error of b path
  rho = 0, # Correlation between a and b (often 0 for experimental X)
  type = "dop" # Distribution of the product method
)

# Display the structure of the result
str(result)
#> List of 3
#>  $ 95% CI  : num [1:2] 0.201 0.405
#>  $ Estimate: num 0.3
#>  $ SE      : num 0.0521

# Or access specific components
cat("Confidence Interval:", result$`95% CI`, "\n")
#> Confidence Interval: 0.2010806 0.405362
cat("Estimate:", result$Estimate, "\n")
#> Estimate: 0.3
cat("Standard Error:", result$SE, "\n")
#> Standard Error: 0.05209837
```

### Multiple Mediators

For more complex mediation models with multiple mediators:

``` r

# Example: Two sequential mediators
result2 <- ci(
  c(b1 = 1, b2 = .7, b3 = .6, b4 = .45),
  Sigma = c(.05, 0, 0, 0, .05, 0, 0, .03, 0, .03),
  quant = ~ b1 * b2 * b3 * b4,
  type = "MC",
  plot = FALSE # Set to TRUE to see visualization
)

str(result2)
#> List of 5
#>  $         : Named num [1:2] 0.0231 0.5007
#>   ..- attr(*, "names")= chr [1:2] "2.5 %" "97.5 %"
#>  $ Estimate: num 0.189
#>  $ SE      : num 0.125
#>  $ MCError : num 0.000395
#>  $ p       : num 0.0121
#>  - attr(*, "quant")=Class 'formula'  language ~b1 * b2 * b3 * b4
#>   .. ..- attr(*, ".Environment")=<environment: R_GlobalEnv>
```

### Three-Variable Indirect Effects (ProductNormal3)

For sequential indirect effects of the form `a1 * a2 * b` (e.g., X → M1
→ M2 → Y), use the `ProductNormal3` S7 class and its exact
[`pprodnormal3()`](https://data-wise.github.io/rmediation/reference/pprodnormal3.md)
CDF engine:

``` r

# Path coefficients (a1, a2, b) and their joint covariance
mu3 <- c(a1 = 0.5, a2 = 0.4, b = 0.6)
Sigma3 <- diag(c(0.01, 0.01, 0.01)) # independent paths

# Create the distribution object and compute 95% CI
pn3 <- ProductNormal3(mu = mu3, Sigma = Sigma3)
ci(pn3, level = 0.95)
#>      lower      upper 
#> 0.04797581 0.21980280

# Direct CDF query: P(a1*a2*b <= 0)
pprodnormal3(q = 0, mean = mu3, cov = Sigma3)
#> [1] 3.195689e-05
```

### Using S7 Classes

The package includes modern S7 object-oriented classes:

``` r

# Create a ProductNormal distribution object
pn <- ProductNormal(
  mu = c(0.5, 0.3), # Means of the two normal variables
  Sigma = matrix(c(0.01, 0.002, 0.002, 0.01), 2, 2) # Covariance matrix
)

# Compute confidence interval
ci_result <- ci(pn, level = 0.95)

print(pn)
#> ProductNormal Distribution
#> Number of variables: 2 
#> Means: 0.5, 0.3 
#> Covariance matrix:
#>       [,1]  [,2]
#> [1,] 0.010 0.002
#> [2,] 0.002 0.010
str(ci_result) # Use str to show structure
#> List of 3
#>  $ CI      : num [1:2] 0.043 0.293
#>  $ Estimate: num 0.152
#>  $ SE      : num 0.0641
```

## Available Methods

RMediation offers several methods for computing confidence intervals:

- `"dop"`: Distribution of the product (default for medci)
- `"MC"`: Monte Carlo method
- `"asymp"`: Asymptotic normal approach
- `"all"`: All methods

``` r

# Compare different methods
comparison <- medci(
  mu.x = 0.5,
  mu.y = 0.6,
  se.x = 0.08,
  se.y = 0.04,
  rho = 0,
  type = "all",
  plot = FALSE
)

# Show comparison
str(comparison)
#> List of 3
#>  $ Distribution of Product:List of 3
#>   ..$ 95% CI  : num [1:2] 0.201 0.405
#>   ..$ Estimate: num 0.3
#>   ..$ SE      : num 0.0521
#>  $ Monte Carlo            :List of 4
#>   ..$ 95% CI  : num [1:2] 0.201 0.405
#>   ..$ Estimate: num 0.3
#>   ..$ SE      : num 0.0521
#>   ..$ MC.Error: num 0.000165
#>  $ Asymptotic Normal      :List of 3
#>   ..$ 95% CI  : num [1:2] 0.198 0.402
#>   ..$ Estimate: num 0.3
#>   ..$ SE      : num 0.0521
```

## Integration with Structural Equation Modeling

[`ci()`](https://data-wise.github.io/rmediation/reference/ci.md) accepts
a fitted `lavaan` model and returns one interval for each defined
parameter (`:=`), named by its label:

``` r

library(lavaan)
#> This is lavaan 0.7-4
#> lavaan is FREE software! Please report any bugs.

# Define a simple mediation model
model <- "
  # Direct effect
  Y ~ c*X

  # Mediator
  M ~ a*X
  Y ~ b*M

  # Indirect effect
  ab := a*b
  # Total effect
  total := c + (a*b)
"
# Simulate data
set.seed(123)
n <- 1000
X <- rnorm(n)
M <- 0.5 * X + rnorm(n)
Y <- 0.3 * M + 0.2 * X + rnorm(n)
df <- data.frame(X, M, Y)

fit <- sem(model, data = df)

# One interval per defined parameter
set.seed(1)
res <- ci(fit)
names(res)
#> [1] "ab"    "total"

# A product of two coefficients: the distribution of the product (type = "dop")
res$ab
#> $CI
#> [1] 0.1527905 0.2348190
#> 
#> $Estimate
#> [1] 0.1925895
#> 
#> $SE
#> [1] 0.02093011

# Not a product (a sum): a Monte Carlo interval
res$total[c("Estimate", "SE")]
#> $Estimate
#> [1] 0.3573144
#> 
#> $SE
#> [1] 0.03295348
```

How each definition is handled:

- A product of **two** coefficients (`ab := a*b`) gets the interval you
  ask for with `type`.
- A product of exactly **three** (`a*b*c`, a serial indirect effect)
  gets the exact three-factor interval, whatever `type` is. Four or more
  get a Monte Carlo interval.
- Anything else, such as the sum `total := c + (a*b)`, gets a Monte
  Carlo interval. When you set `type` yourself, a warning says so.
- A definition may use another one (`abc := ab*c`). One that cannot be
  resolved gets a warning and a `NULL` entry, and the other intervals
  are still returned.

The result names differ between these cases, so index them by name. The
[Technical
Notes](https://data-wise.github.io/rmediation/articles/technical-notes.html)
give the details.

## Validation and Error Handling

Invalid input stops with a message that names the problem. Two examples,
a negative standard error and a formula that uses a name the estimates
do not have:

``` r

medci(mu.x = 0.5, mu.y = 0.6, se.x = -0.1, se.y = 0.04)
#> Error in `medci()`:
#> ! Assertion on 'se.x' failed: Element 1 is not >= 0.
ci(c(a = 0.5, b = 0.6), Sigma = diag(c(0.08, 0.04)^2), quant = ~ a * d)
#> Error in `.ci_core()`:
#> ! The parameters names in formula 'quant' must match the parameters names provided in 'mu' .
```

The
[Cookbook](https://data-wise.github.io/rmediation/articles/cookbook.html)
lists the common messages and what to change.

## Conclusion

RMediation provides a comprehensive solution for mediation analysis with
proper statistical inference. The package offers multiple methods for
computing confidence intervals, seamless SEM integration, and robust
error handling.

For more advanced usage and method comparisons, see our other vignettes.
