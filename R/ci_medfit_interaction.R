# ci() for medfit interaction fits, and the checks on `effect` and the outcome scale that all medfit methods share.
# Design and reasons: planning/SPEC-ci-medfit-interaction-1.13.0-2026-12-26.md

# Effects for a treatment change from 0 to 1, with t = theta3:
#   nie = a * (b + t)   and   pie = a * b
# (a, b + t) is bivariate normal, so both are products of two normals and the ProductNormal routines apply.
.ci_interaction_mediation_data <- function(object, level = 0.95, type = NULL, n.mc = 1e5, df = NULL,
                                           effect = "nie", ...) {
  .refuse_extra_arguments(...)
  effect <- .check_interaction_effect(effect)
  type <- .check_interaction_type(type)
  checkmate::assert_number(level, lower = 0, upper = 1)
  if (level <= 0 || level >= 1) {
    stop("`level` must be between 0 and 1.", call. = FALSE)
  }
  checkmate::assert_count(n.mc, positive = TRUE)
  if (type == "MC" && n.mc < 2) {
    stop("`n.mc` must be at least 2.", call. = FALSE)
  }
  if (!is.null(df)) {
    stop("`df` is not supported for a medfit InteractionMediationData; leave it `NULL`.", call. = FALSE)
  }

  k <- c("a", "b", "theta3")
  mu <- .extract_path_estimates(object, k)
  V <- .symmetric_vcov(.extract_path_vcov(object, k))
  .check_agreement(mu, c(object@a_path, object@b_path, object@interaction), k)

  # Rows give the two factors of the effect as sums of a, b and theta3.
  L <- rbind(c(1, 0, 0), c(0, 1, as.numeric(effect == "nie")))
  factors <- as.numeric(L %*% mu)
  estimate <- S7::prop(object, effect)
  .check_agreement(prod(factors), estimate, effect)
  .warn_link_scale(object)

  pn <- ProductNormal(mu = factors, Sigma = L %*% V %*% t(L))
  res <- ci(pn, level = level, type = type, n.mc = n.mc)
  out <- list(
    CI = c(lower = res$CI[[1]], upper = res$CI[[2]]),
    # medfit's own value; the routines give the mean of the product, which adds the covariance of its factors
    Estimate = estimate,
    SE = res$SE,
    effect = effect,
    type = type,
    level = level
  )
  if (type == "MC") {
    out$n.mc <- n.mc
    out$MC.Error <- res$MC.Error
  }
  out
}

# Robust covariance matrices (lavaan's MLR, sandwich) are symmetric only up to rounding, by more than isSymmetric()
# allows by default. The tolerance is on the correlation scale, so it does not depend on the units of the variables.
.symmetric_vcov <- function(V) {
  V <- unname(V)
  if (!all(is.finite(V)) || any(abs(V - t(V)) > 1e-8 * sqrt(outer(abs(diag(V)), abs(diag(V)))))) {
    stop("The covariance matrix of a, b and theta3 must be finite and symmetric.", call. = FALSE)
  }
  (V + t(V)) / 2
}

.refuse_extra_arguments <- function(...) {
  n <- ...length()
  if (n == 0L) {
    return(invisible(NULL))
  }
  nms <- ...names()
  if (is.null(nms)) nms <- rep("", n)
  nms[nms %in% c("", NA)] <- "(unnamed)"
  stop("`ci()` for a medfit InteractionMediationData does not use: ", paste(nms, collapse = ", "), ".", call. = FALSE)
}

.check_interaction_effect <- function(effect) {
  if (!checkmate::test_string(effect) || !effect %in% c("nie", "pie", "nde", "total")) {
    stop("`effect` must be \"nie\" or \"pie\".", call. = FALSE)
  }
  if (effect %in% c("nde", "total")) {
    stop("There is no interval for effect = \"", effect, "\" yet: it needs the mean of the mediator at treatment 0, ",
      "which medfit does not give. medfit has a delta-method interval: confint(fit, parm = \"effects\").",
      call. = FALSE
    )
  }
  effect
}

.check_interaction_type <- function(type) {
  if (is.null(type)) {
    return("dop")
  }
  known <- c(dop = "dop", prodclin = "dop", mc = "MC", asymp = "asymp")
  if (!checkmate::test_string(type) || !tolower(type) %in% names(known)) {
    stop("For a medfit InteractionMediationData, `type` must be \"dop\", \"MC\" or \"asymp\".", call. = FALSE)
  }
  known[[tolower(type)]]
}

# Simple and serial fits have one indirect effect. Without this, `effect` would vanish into `...`.
.check_only_nie <- function(effect) {
  if (!identical(effect, "nie")) {
    stop("This fit has no treatment-by-mediator interaction, so its only effect here is the indirect effect, ",
      "effect = \"nie\".",
      call. = FALSE
    )
  }
  invisible(NULL)
}

# A coefficient that disagrees with medfit's own value means that a name points to something else.
.check_agreement <- function(ours, medfit_value, labels) {
  ok <- abs(ours - medfit_value) <= 1e-8 * pmax(1, abs(medfit_value))
  if (length(ok) != length(labels) || !all(ok %in% TRUE)) {
    stop("The coefficients of this medfit object do not agree with its own value of: ",
      paste(labels[!ok %in% TRUE], collapse = ", "), ". Please refit the model.",
      call. = FALSE
    )
  }
  invisible(NULL)
}

# ---- outcome scale -----------------------------------------------------------

# Links that medfit recorded for the equations of a fit. Which property has them depends on the class and on the
# medfit version, so read only those that exist. character() when nothing is recorded.
.recorded_links <- function(object) {
  get <- function(name) if (S7::prop_exists(object, name)) S7::prop(object, name)
  families <- c(
    list(get("family_m"), get("family_y")),
    lapply(get("equations"), function(eq) if (is.list(eq)) eq[["family"]])
  )
  links <- lapply(families, function(f) if (is.list(f)) f[["link"]])
  unique(as.character(unlist(links)))
}

# One classed warning per call, so that a package with its own message can muffle it.
.warn_link_scale <- function(object) {
  links <- .recorded_links(object)
  other <- setdiff(links, "identity")
  msg <- if (length(other)) {
    paste0(
      "This fit has a model with a ", paste(other, collapse = " and a "), " link, so the effect is a product of ",
      "coefficients on the link scale, not a change in the mean of the outcome."
    )
  } else if (!length(links) && identical(object@source_package, "regmedint")) {
    paste0(
      "This medfit object does not record the outcome model's link. If the model is not linear, the effect is a ",
      "product of coefficients on the link scale, not a change in the mean of the outcome."
    )
  }
  if (!is.null(msg)) {
    warning(structure(
      class = c("rmediation_link_scale_warning", "warning", "condition"),
      list(message = msg, call = NULL)
    ))
  }
  invisible(NULL)
}
