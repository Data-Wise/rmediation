# ---- internal name-based covariance resolvers --------------------------------

#' Resolve path parameter labels to indices in a medfit object
#'
#' Locates each requested path label by NAME in the covariance matrix
#' (\code{mu@vcov}), falling back to \code{names(mu@estimates)} when the
#' covariance matrix carries no dimnames. There is no positional or
#' value-based matching: if any label cannot be resolved by name the function
#' stops with an informative error. This guarantees that path parameters are
#' never silently mismatched or assumed independent.
#'
#' @param mu A medfit \code{MediationData} or \code{SerialMediationData} object.
#' @param path_labels Ordered character vector of parameter labels to resolve
#'   (e.g. \code{c("a", "b")} or \code{c("a", "d1", "b")}).
#'
#' @return Integer index vector in the same order as \code{path_labels}.
#' @keywords internal
#' @noRd
.resolve_path_indices <- function(mu, path_labels) {
  vcov_mat <- mu@vcov
  estimates <- mu@estimates

  # Prefer the covariance matrix's own labels; fall back to estimate names.
  lookup <- rownames(vcov_mat)
  if (is.null(lookup)) {
    lookup <- names(estimates)
  }

  if (is.null(lookup)) {
    stop(
      "Cannot resolve path parameters by name: the covariance matrix has no ",
      "dimnames and the estimates are unnamed. medfit must supply named ",
      "estimates/vcov so that path labels (",
      paste(path_labels, collapse = ", "),
      ") can be located.",
      call. = FALSE
    )
  }

  idx <- match(path_labels, lookup)
  if (anyNA(idx)) {
    missing_labels <- path_labels[is.na(idx)]
    stop(
      "Could not resolve path label(s): ",
      paste(missing_labels, collapse = ", "),
      ". Available names: ",
      paste(lookup, collapse = ", "),
      ". medfit must supply named estimates/vcov whose names include the ",
      "required path labels.",
      call. = FALSE
    )
  }

  as.integer(idx)
}

#' Extract the named covariance sub-matrix for a set of path parameters
#'
#' Returns the full square sub-matrix of \code{mu@vcov} for the requested
#' path labels, preserving off-diagonal covariances. This is correct whether
#' the off-diagonals are zero or non-zero.
#'
#' @inheritParams .resolve_path_indices
#'
#' @return A square numeric matrix of dimension
#'   \code{length(path_labels)} by \code{length(path_labels)}.
#' @keywords internal
#' @noRd
.extract_path_vcov <- function(mu, path_labels) {
  rows <- .resolve_path_indices(mu, path_labels)
  # The columns have names of their own; the row positions are right only when both are in the same order.
  cols <- if (is.null(colnames(mu@vcov))) rows else match(path_labels, colnames(mu@vcov))
  if (anyNA(cols)) {
    stop("The columns of the covariance matrix do not have the path label(s): ",
      paste(path_labels[is.na(cols)], collapse = ", "), ".",
      call. = FALSE
    )
  }
  mu@vcov[rows, cols, drop = FALSE]
}

# Point estimates by name, each name found once in the estimates and on both sides of the covariance matrix.
.extract_path_estimates <- function(mu, path_labels) {
  for (nms in list(names(mu@estimates), rownames(mu@vcov), colnames(mu@vcov))) {
    if (!all(vapply(path_labels, function(p) sum(nms %in% p), 1L) == 1L)) {
      stop("The estimates and the covariance matrix must each have the names ",
        paste(path_labels, collapse = ", "), " exactly once.",
        call. = FALSE
      )
    }
  }
  unname(mu@estimates[path_labels])
}

# ---- public ci methods -------------------------------------------------------

#' Confidence Interval for MediationData Objects
#'
#' @description
#' Computes confidence intervals for the indirect effect from a medfit
#' fit using RMediation's methods (DOP, Monte Carlo, etc.). For a fit with a treatment-by-mediator interaction, the
#' direct and total effects are also available. `ci()` gives the same result.
#'
#' @param object A `MediationData`, `SerialMediationData` or `InteractionMediationData` object from the medfit
#'   package. `ci_mediation_data()` passes a serial fit on to `ci_serial_mediation_data()`. Other classes stop with an
#'   error.
#' @param level Confidence level (default 0.95 for 95% CI)
#' @param type Type of CI method: "dop" (Distribution of Product),
#'   "MC" (Monte Carlo), or "asymp" (asymptotic normal). A serial fit has only the Monte Carlo interval, which
#'   is its default; another type gives a warning. The effects `"nde"` and `"total"` of an interaction fit also have
#'   only `"MC"`, which is their default; another type is an error.
#' @param n.mc Number of Monte Carlo samples (for type = "MC")
#' @param df Degrees of freedom of the paths, for type = "MC" only: one value per path, in the
#'   order a, b (or a, d1, d2, ..., b), or named by path. Each path is then drawn from a t
#'   distribution instead of a normal one; see the section on t draws in [ci()]. The default,
#'   `NULL`, gives normal draws. For an interaction fit only `NULL` is allowed.
#' @param effect The effect to compute. An interaction fit has `"nie"`, the indirect effect `a * (b + theta3)`, and
#'   `"pie"`, the pure indirect effect `a * b`. With medfit 0.29.0 or later it also has `"nde"`, the natural direct
#'   effect, and `"total"`, the total effect. Other fits have only `"nie"`.
#' @param ... Additional arguments passed to underlying methods. An interaction fit accepts none.
#'
#' @return A list with components:
#'   \item{CI}{The confidence interval (lower, upper)}
#'   \item{Estimate}{Point estimate of the effect. For a simple fit it is the mean of the product, `a * b` plus the
#'     covariance of a and b (simulated for `type = "MC"`). For a serial fit it is the product of all paths, and for an
#'     interaction fit medfit's own value of the effect.}
#'   \item{SE}{Standard error of the effect}
#'   \item{MC.Error}{For `type = "MC"` with a simple or interaction fit: the simulation standard error of the mean of
#'     the simulated effects. For an interaction fit `Estimate` is not that mean.}
#'   For a simple fit, `type = "all"` gives a list with one such list for each method.
#'
#'   A serial fit also has `type`, `level`, `n.mc` and `k`, the number of paths between mediators; it has no `MC.Error`,
#'   and `type = "all"` gives only the Monte Carlo result, with a warning. An interaction fit also has `effect`, `type`
#'   and `level`, and `n.mc` for `type = "MC"`; it has no `type = "all"`.
#'
#' @details
#' This method extracts the a and b path coefficients from the MediationData
#' object, along with their standard errors and covariance, and computes
#' confidence intervals using RMediation's methods.
#'
#' The effect is for a treatment change from 0 to 1, whatever the coding of the treatment, so code a two-group treatment
#' as 0 and 1. For a treatment coded 0 and 2, linear models without an interaction give half of the effect between the
#' groups. With an interaction this is not so: half of the indirect effect between the groups is `a * (b + 2 * theta3)`,
#' but the result is `a * (b + theta3)`.
#'
#' ## Treatment-by-mediator interaction
#'
#' With a treatment-by-mediator interaction `theta3`, the effects are those of medfit for a treatment change from 0
#' to 1. `Estimate` is medfit's own value. For `"asymp"` the interval is centered on the mean of the product
#' instead, so with correlated paths `Estimate` is not its midpoint.
#'
#' The natural direct effect is `c_prime + theta3 * m_ref`, where `m_ref` is the mean of the mediator at treatment 0,
#' and the total effect is `"nde"` plus `"nie"`. They are not products of two paths, so they have only the Monte Carlo
#' interval. Each draw takes all coefficients together, and the total effect uses the same draw for both of its parts.
#' The means of the covariates, and of an offset, count as fixed, as in medfit's standard errors by default.
#'
#' Both effects need linear models and medfit 0.29.0 or later, which gives `m_ref`; without it they stop. medfit
#' has a delta-method interval for them, `confint(fit, parm = "effects")`, but an older medfit can leave an offset of
#' the mediator model out of it.
#'
#' Center each covariate that has a product with the treatment or the mediator, such as `X:C`. The paths of medfit are
#' those where the covariate is 0, but `m_ref` uses its mean. Without centering, `"total"` mixes the two and is not an
#' average over the data; the same holds for `"nde"` when the outcome model has a product such as `X:C`.
#'
#' ## Outcomes that are not linear
#'
#' When a model of the fit has a link other than the identity, such as a logistic outcome model, the effect is a
#' product of coefficients on the link scale and not a change in the mean of the outcome. A warning of class
#' `rmediation_link_scale_warning` says so. The numbers do not depend on it. The effects `"nde"` and `"total"` stop
#' instead. The warning can only use what medfit
#' records:
#'
#' - A serial fit from medfit 0.21.3 does not record its link, and gives no warning.
#' - A lavaan model with an ordered outcome is probit, but medfit records it as linear, so it gives no warning.
#' - A regmedint fit from medfit 0.21.3 does not record its link, and gives the warning even if it is linear.
#'
#' ## What "exact" means
#'
#' `"dop"` gives the quantiles of the product of two normal variables without simulation error. The coverage of the
#' interval is still approximate: when both paths are 0, the 95% interval contains 0 much more often than 95%.
#'
#' ## Method Options
#'
#' - **"dop"**: Distribution of Product method. Uses the exact or approximate
#'   distribution of the product of two normal random variables. Recommended
#'   for most applications.
#'
#' - **"MC"**: Monte Carlo simulation. Samples from the joint distribution
#'   of a and b to estimate the CI, of a and `b + theta3` for the `"nie"` of an interaction fit, or of all coefficients
#'   of `"nde"` and `"total"`. Use `n.mc` to control precision.
#'
#' - **"asymp"**: Normal approximation with the mean and standard deviation of the product of two normals, so it is
#'   centered on a*b plus the covariance of a and b (with `b + theta3` for b in the `"nie"` of an interaction fit).
#'   It is close to the delta method but not the same; for that, use `ci()` with a formula and `type = "asymp"`.
#'   Fast but may be inaccurate for small samples or non-normal distributions.
#'
#' @examples
#' \dontrun{
#' library(medfit)
#' library(RMediation)
#'
#' # Fit mediation models
#' fit_m <- lm(M ~ X + C, data = mydata)
#' fit_y <- lm(Y ~ X + M + C, data = mydata)
#'
#' # Extract mediation structure
#' med_data <- extract_mediation(fit_m,
#'   model_y = fit_y,
#'   treatment = "X", mediator = "M"
#' )
#'
#' # Compute CI using Distribution of Product
#' ci(med_data, type = "dop")
#'
#' # Compute CI using Monte Carlo
#' ci(med_data, type = "MC", n.mc = 10000)
#'
#' # With a treatment-by-mediator interaction: the natural direct effect
#' fit_xm <- lm(Y ~ X * M + C, data = mydata)
#' int_data <- extract_mediation(fit_m, model_y = fit_xm, treatment = "X", mediator = "M")
#' ci(int_data, effect = "nde")
#' }
#'
#' @seealso
#' \code{\link{ci}} for the generic function,
#' \code{\link[medfit]{MediationData}} for the input class,
#' \code{\link{ProductNormal}} for the underlying distribution class
#'
#' @export
ci_mediation_data <- function(object, level = 0.95, type = "dop",
                              n.mc = 1e5, df = NULL, effect = "nie", ...) {
  if (!requireNamespace("medfit", quietly = TRUE)) {
    stop("Package 'medfit' is required for this method.", call. = FALSE)
  }

  # Other medfit classes also have `a` and `b`, so reading those from any object gave a wrong effect.
  if (S7::S7_inherits(object, medfit::SerialMediationData)) {
    if (missing(type)) type <- "MC"
    return(ci_serial_mediation_data(object, level = level, type = type, n.mc = n.mc, df = df, effect = effect, ...))
  }
  if (inherits(object, "medfit::InteractionMediationData")) {
    if (missing(type)) type <- NULL # the default depends on the effect
    return(.ci_interaction_mediation_data(object,
      level = level, type = type, n.mc = n.mc, df = df, effect = effect, ...
    ))
  }
  if (!S7::S7_inherits(object, medfit::MediationData)) {
    hint <- .medfit_class_hint(object)
    stop("`ci_mediation_data()` needs a medfit MediationData, SerialMediationData or InteractionMediationData, ",
      "not `", class(object)[1], "`.",
      if (nzchar(hint)) "\n", hint,
      call. = FALSE
    )
  }
  .check_only_nie(effect)

  # Locate the a- and b-paths by name and build the full 2x2 covariance.
  Sigma_2x2 <- .extract_path_vcov(object, c("a", "b"))

  # ProductNormal's validator requires a plain square numeric matrix; strip
  # dimnames so the named sub-matrix is accepted unconditionally.
  dimnames(Sigma_2x2) <- NULL

  pn <- ProductNormal(mu = c(object@a_path, object@b_path), Sigma = Sigma_2x2)
  df <- .check_mc_df(df, 2L, c("a", "b"), type)
  .warn_link_scale(object)
  ci(pn, level = level, type = type, n.mc = n.mc, df = df, ...)
}

#' @rdname ci_mediation_data
#' @export
ci_serial_mediation_data <- function(object, level = 0.95, type = "MC",
                                     n.mc = 1e5, df = NULL, effect = "nie", ...) {
  if (!requireNamespace("medfit", quietly = TRUE)) {
    stop("Package 'medfit' is required for this method.", call. = FALSE)
  }

  if (!S7::S7_inherits(object, medfit::SerialMediationData)) {
    stop("`ci_serial_mediation_data()` needs a medfit SerialMediationData, not `", class(object)[1],
      "`; use `ci()`, which picks the method for the class.",
      call. = FALSE
    )
  }

  .check_only_nie(effect)
  checkmate::assert_count(n.mc, positive = TRUE)
  checkmate::assert_number(level, lower = 0, upper = 1)

  a_path <- object@a_path
  d_path <- object@d_path
  b_path <- object@b_path
  all_paths <- c(a_path, d_path, b_path)

  # Documented label contract: the serial d-path parameters are addressed
  # purely by NAME, using the literal labels "d1", "d2", ..., "dk" in order
  # (k = length(object@d_path)). There is NO positional or value-matching
  # fallback (spec sections 3/4.1). medfit's serial extractor MUST emit
  # named estimates/vcov whose names include "a", "b", and these "d<i>"
  # labels (cross-reference: medfit blocker spec Open Question on d-labels).
  # If any required label is absent, .resolve_path_indices() stops with an
  # informative error.
  d_labels <- .serial_d_labels(object)

  Sigma <- .extract_path_vcov(object, c("a", d_labels, "b"))
  dimnames(Sigma) <- NULL

  # Defensive guard against a mean/covariance order mismatch: the mean vector
  # passed to mvrnorm must align row-for-row with Sigma.
  stopifnot(length(all_paths) == nrow(Sigma))
  type <- match.arg(tolower(type), c("mc", "dop", "asymp", "all", "prodclin"))
  df <- .check_mc_df(df, length(all_paths), c("a", d_labels, "b"), type)
  if (type != "mc") {
    warning("Serial mediation has only a Monte Carlo interval here; using it instead of type = \"", type, "\".",
      call. = FALSE
    )
  }
  .warn_link_scale(object)
  sims <- .mc_draws(n.mc, all_paths, Sigma, df)
  products <- apply(sims$draws, 1, prod)
  alpha <- 1 - level
  ci_bounds <- stats::quantile(products, probs = c(alpha / 2, 1 - alpha / 2))

  # Backward-compatible return shape (spec section 4.4): preserve the names
  # and components of the original ci_serial_mediation_data() output.
  list(
    CI = c(lower = unname(ci_bounds[1]), upper = unname(ci_bounds[2])),
    Estimate = prod(all_paths),
    SE = stats::sd(if (is.null(df)) products else apply(sims$normal, 1, prod)),
    type = "MC (serial mediation)",
    level = level,
    n.mc = n.mc,
    k = length(d_path)
  )
}

#' Derive the d-path labels for a serial mediation object
#'
#' Returns the literal, NAME-ONLY label contract for the serial d-paths:
#' \code{paste0("d", seq_along(mu@d_path))} (i.e. "d1", "d2", ...). These are
#' resolved purely by name downstream via \code{.resolve_path_indices()}; there
#' is no positional or value-matching fallback (spec sections 3/4.1). medfit's
#' serial extractor must emit estimates/vcov carrying these names.
#'
#' @inheritParams .resolve_path_indices
#' @return Character vector of d-path labels of length \code{length(mu@d_path)}.
#' @keywords internal
#' @noRd
.serial_d_labels <- function(mu) {
  paste0("d", seq_along(mu@d_path))
}

# Dynamic method registration in .onLoad (called from zzz.R). Each step runs on its own, so that one medfit class
# that is missing or fails does not leave the others without a method.
.register_medfit_methods <- function() {
  if (!requireNamespace("medfit", quietly = TRUE)) {
    return(invisible(NULL))
  }
  steps <- list(
    function() .register_medfit_ci("MediationData", ci_mediation_data),
    function() .register_medfit_ci("SerialMediationData", ci_serial_mediation_data),
    function() .register_medfit_ci("InteractionMediationData", .ci_interaction_mediation_data),
    function() .register_semfit_mbco()
  )
  for (step in steps) {
    # Non-fatal but visible: the exported functions still work without the S7 methods.
    tryCatch(step(), error = function(e) {
      packageStartupMessage("RMediation: failed to register medfit S7 methods: ", conditionMessage(e))
    })
  }
  invisible(NULL)
}

# Older medfit versions lack some classes; those are skipped.
.register_medfit_ci <- function(name, method) {
  if (name %in% getNamespaceExports("medfit")) {
    cls <- getExportedValue("medfit", name)
    S7::method(ci, cls) <- method
  }
  invisible(NULL)
}

# What to do instead for a medfit class without a ci() method; "" for any other object. The formulas were checked on
# fits of each class; the other classes get none until one is.
.medfit_class_hint <- function(object) {
  is_a <- function(names) inherits(object, paste0("medfit::", names))
  if (is_a("ParallelMediationData")) {
    return(paste0(
      "With your object as `fit`, this example gives the interval of the total indirect effect for two mediators; ",
      "for more, add a3, b3 and so on:\n",
      "  k <- c(\"a1\", \"b1\", \"a2\", \"b2\")\n",
      "  ci(fit@estimates[k], fit@vcov[k, k], quant = ~ a1 * b1 + a2 * b2)"
    ))
  }
  if (is_a("SEMFit")) {
    return(paste0(
      "Give the coefficients and a formula. With your object as `fit`, this example is for paths labeled a and b:\n",
      "  k <- c(\"a\", \"b\")\n",
      "  ci(coef(fit)[k], vcov(fit)[k, k], quant = ~ a * b)"
    ))
  }
  if (is_a(c("JointMediationData", "ClusterMediationData", "TwoLevelMediationData", "TwoLevelParallelMediationData"))) {
    return("This medfit class is not supported yet.")
  }
  ""
}
