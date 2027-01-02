#' One-row or tabular summary of an object
#'
#' @description
#' `tidy()` of the generics package, which RMediation re-exports. broom and
#' medfit use the same function, so these packages can be attached together, in
#' any order.
#'
#' RMediation adds a method for a log-likelihood, [tidy.logLik()]. Methods for
#' other objects come from their own packages; for an [lm()] fit, load broom.
#'
#' @param x An object.
#' @param ... Arguments for the method.
#' @return What the method returns, usually a data frame or a tibble.
#' @name tidy
#' @aliases tidy
#' @usage tidy(x, ...)
#' @importFrom generics tidy
#' @export tidy
#' @examples
#' tidy(logLik(lm(mpg ~ wt, data = mtcars)))
NULL
