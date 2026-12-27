# ci() for medfit interaction fits, and the checks on `effect` and the outcome scale that all medfit methods share.
# Design and reasons: planning/SPEC-ci-medfit-interaction-1.13.0-2026-12-26.md

# Effects for a treatment change from 0 to 1, with t = theta3:
#   nie = a * (b + t)   and   pie = a * b
# (a, b + t) is bivariate normal, so both are products of two normals and the ProductNormal routines apply.
# nde and total also need the mean of the mediator at treatment 0; see .ci_reference_mean_effect().
.ci_interaction_mediation_data <- function(object, level = 0.95, type = NULL, n.mc = 1e5, df = NULL,
                                           effect = "nie", ...) {
  .refuse_extra_arguments(...)
  effect <- .check_interaction_effect(effect)
  type <- .check_interaction_type(type, effect)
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
  if (effect %in% c("nde", "total")) {
    return(.ci_reference_mean_effect(object, effect, level, n.mc))
  }

  k <- c("a", "b", "theta3")
  mu <- .extract_path_estimates(object, k)
  V <- .checked_vcov(.extract_path_vcov(object, k), mu)
  .check_agreement(mu, c(object@a_path, object@b_path, object@interaction), k)

  # Rows give the two factors of the effect as sums of a, b and theta3.
  L <- rbind(c(1, 0, 0), c(0, 1, as.numeric(effect == "nie")))
  factors <- as.numeric(L %*% mu)
  estimate <- S7::prop(object, effect)
  .check_agreement(prod(factors), estimate, effect, size = abs(mu[1]) * sum(abs(L[2, ] * mu)))
  .warn_link_scale(object)

  # A constraint can fix b + theta3, which leaves only rounding in its variance.
  Sigma <- .drop_rounding(L %*% V %*% t(L), 2, L, V)
  pn <- ProductNormal(mu = factors, Sigma = Sigma)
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

# With t = theta3 and m_ref the mean of the mediator at treatment 0, a weighted sum of coefficients plus a constant:
#   nde = c_prime + t * m_ref   and   total = nde + a * (b + t)
# Neither is a product of two normals, so the interval is Monte Carlo only.
.ci_reference_mean_effect <- function(object, effect, level, n.mc) {
  ref <- .reference_mean(object, effect)
  w <- ref$weights
  paths <- c("a", "b", "theta3", "c_prime")
  k <- c(paths, names(w))
  est <- .extract_path_estimates(object, k)
  # Checked before the reduction to m_ref: the terms of m_ref can cancel, which makes their rounding look large.
  V <- .checked_vcov(.extract_path_vcov(object, k), est)
  .check_agreement(est[1:4], c(object@a_path, object@b_path, object@interaction, object@c_prime), paths)

  # Rows give a, b, theta3, c_prime and m_ref as sums of the coefficients.
  L <- rbind(diag(1, 4, length(k)), c(0, 0, 0, 0, w))
  mu <- as.numeric(L %*% est) + c(0, 0, 0, 0, ref$constant)
  Sigma <- L %*% V %*% t(L)
  # The terms of m_ref can cancel almost completely, so its row and its variance are summed exactly.
  Sigma[5, 1:4] <- Sigma[1:4, 5] <- vapply(1:4, function(i) .exact_sum_of_products(w, V[i, -(1:4)]), 1)
  Sigma[5, 5] <- .exact_quadratic(w, V[-(1:4), -(1:4), drop = FALSE])
  # The rounding in V itself can still make a variance of 0 negative. A positive one can be real, so it stays.
  Sigma <- .drop_rounding(Sigma, 5, L, V)

  value <- function(x) {
    nde <- x[, 4] + x[, 3] * x[, 5]
    if (effect == "total") nde + x[, 1] * (x[, 2] + x[, 3]) else nde
  }
  m_terms <- c(w * est[-(1:4)], ref$constant)
  terms <- c(est[4], est[3] * m_terms, if (effect == "total") est[1] * est[2:3])
  estimate <- S7::prop(object, if (effect == "total") "total_effect" else "nde")
  .check_agreement(value(t(mu)), estimate, effect, size = sum(abs(terms)))

  # mvrnorm() loses small variances next to very large ones, so draw on the scale of the standard errors.
  s <- sqrt(pmax(diag(Sigma), 0))
  s[s == 0] <- 1
  draws <- value(sweep(.mc_draws(n.mc, mu / s, Sigma / outer(s, s))$draws, 2, s, "*"))
  limits <- stats::quantile(draws, c((1 - level) / 2, (1 + level) / 2), names = FALSE)
  SE <- stats::sd(draws)
  list(
    CI = c(lower = limits[1], upper = limits[2]),
    Estimate = estimate,
    SE = SE,
    effect = effect,
    type = "MC",
    level = level,
    n.mc = n.mc,
    MC.Error = SE / sqrt(n.mc)
  )
}

# The power of 2 next to each entry of x. Dividing by it is exact. log2() rounds the largest double up to 1024.
.power_of_2 <- function(x) ifelse(x == 0, 1, 2^pmin(floor(log2(abs(x))), 1023))

# x * y as the rounded products and their rounding errors, whose sum is exact (Dekker's product).
.exact_products <- function(x, y) {
  high <- function(v) {
    big <- 134217729 * v # 2^27 + 1 splits the 53 bits in two halves
    big - (big - v)
  }
  # Entries near 1 cannot overflow in the split.
  ux <- .power_of_2(x)
  uy <- .power_of_2(y)
  x <- x / ux
  y <- y / uy
  p <- x * y
  xh <- high(x)
  yh <- high(y)
  xl <- x - xh
  yl <- y - yh
  c(p, ((xh * yh - p) + xh * yl + xl * yh) + xl * yl) * ux * uy
}

# The sum of x without intermediate rounding: `parts` always add up to exactly what was summed (Shewchuk, 1997).
.exact_sum <- function(x) {
  parts <- numeric(0)
  for (v in x) {
    kept <- numeric(0)
    for (p in parts) {
      s <- v + p
      back <- s - v
      error <- (v - (s - back)) + (p - back)
      if (error != 0) kept <- c(kept, error)
      v <- s
    }
    parts <- c(kept, v)
  }
  sum(parts)
}

.exact_sum_of_products <- function(x, y) .exact_sum(.exact_products(x, y))

# w' V w
.exact_quadratic <- function(w, V) {
  k <- length(w)
  inner <- .exact_products(rep(w, each = k), as.vector(V)) # w[j] * V[i, j], then the errors in the same order
  .exact_sum_of_products(rep(w, times = 2 * k), inner)
}

# medfit's mediator_reference_mean(), or NULL for a medfit without it.
.reference_mean_accessor <- function() {
  name <- "mediator_reference_mean"
  if (name %in% getNamespaceExports("medfit")) getExportedValue("medfit", name)
}

# m_ref as a list of `weights`, named by coefficient, and a `constant`; an error when medfit does not give it.
.reference_mean <- function(object, effect) {
  start <- paste0("There is no interval for effect = \"", effect, "\" here: ")
  delta <- "medfit has a delta-method interval: confint(fit, parm = \"effects\")."
  other <- setdiff(.recorded_links(object), "identity")
  if (length(other)) {
    stop(start, "it needs linear models, and this fit has a model with a ", paste(other, collapse = " and a "),
      " link. ", delta,
      call. = FALSE
    )
  }
  accessor <- .reference_mean_accessor()
  if (is.null(accessor)) {
    stop(start, "it needs a medfit later than 0.28.0, which gives the mean of the mediator at treatment 0. ",
      "Please update medfit. Your medfit has a delta-method interval, confint(fit, parm = \"effects\"), but it can be ",
      "wrong when the mediator model has an offset.",
      call. = FALSE
    )
  }
  ref <- accessor(object)
  if (is.null(ref)) {
    stop(start, "medfit does not give the mean of the mediator at treatment 0 for this fit. The usual reasons are a ",
      "model that is not linear, standardized estimates, a fit whose data or estimates were changed, or one made by ",
      "an older medfit. Please refit the model or extract it again, unstandardized, with a current medfit.",
      call. = FALSE
    )
  }
  ref
}

# Makes the variance of row i of L %*% V %*% t(L) 0 when it is zero or negative within the rounding of V.
.drop_rounding <- function(Sigma, i, L, V) {
  rounding <- 64 * .Machine$double.eps * sum(abs(V) * abs(outer(L[i, ], L[i, ])))
  if (Sigma[i, i] <= 0 && Sigma[i, i] >= -rounding) {
    Sigma[i, ] <- Sigma[, i] <- 0
  }
  Sigma
}

# Checks the covariance matrix of the coefficients itself: a sum of coefficients can hide that it is impossible.
.checked_vcov <- function(V, est) {
  V <- .symmetric_vcov(V)
  v <- diag(V)
  fixed <- v == 0
  # A coefficient without variance has no covariance either, apart from rounding next to its estimate.
  valid <- all(v >= 0) && all(abs(V[fixed, ]) <= 1e-8 * outer(abs(est[fixed]), sqrt(v)))
  if (valid && !all(fixed)) {
    s <- sqrt(v[!fixed])
    R <- V[!fixed, !fixed, drop = FALSE] / s / rep(s, each = length(s))
    valid <- min(eigen(R, symmetric = TRUE, only.values = TRUE)$values) >= -1e-7
  }
  if (!valid) {
    stop("The covariance matrix of the coefficients must be positive semi-definite. Please refit the model.",
      call. = FALSE
    )
  }
  V[fixed, ] <- V[, fixed] <- 0
  V
}

# Robust covariance matrices (lavaan's MLR, sandwich) are symmetric only up to rounding, by more than isSymmetric()
# allows by default. The tolerance is on the correlation scale, so it does not depend on the units of the variables.
.symmetric_vcov <- function(V) {
  V <- unname(V)
  if (!all(is.finite(V)) || any(abs(V - t(V)) > 1e-8 * outer(sqrt(abs(diag(V))), sqrt(abs(diag(V)))))) {
    stop("The covariance matrix of the coefficients must be finite and symmetric.", call. = FALSE)
  }
  V / 2 + t(V) / 2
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
    stop("`effect` must be \"nie\", \"pie\", \"nde\" or \"total\".", call. = FALSE)
  }
  effect
}

.check_interaction_type <- function(type, effect) {
  if (effect %in% c("nde", "total")) {
    if (!is.null(type) && !(checkmate::test_string(type) && tolower(type) == "mc")) {
      stop("effect = \"", effect, "\" is not a product of two paths, so it has only `type` = \"MC\".", call. = FALSE)
    }
    return("MC")
  }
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
# The tolerance has no absolute part, so it does not depend on units. `size` is the sum of the absolute terms of a sum
# that can cancel; it allows for their rounding.
.check_agreement <- function(ours, medfit_value, labels, size = 0) {
  ok <- abs(ours - medfit_value) <= 1e-8 * abs(medfit_value) + 1e-12 * size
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
