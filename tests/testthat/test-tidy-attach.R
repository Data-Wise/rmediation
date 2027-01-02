# tidy() is one function, shared by RMediation, medfit and broom through generics. What a user gets depends on which
# packages are attached and in which order, so each case runs in a fresh Rscript process against an installed copy of
# RMediation: the one being checked under R CMD check, or one installed from the source tree into a temporary library.

# The library that holds the installed RMediation under test
attach_lib <- local({
  lib <- NULL
  function() {
    if (!is.null(lib)) return(lib)
    path <- find.package("RMediation")
    if (file.exists(file.path(path, "Meta", "package.rds"))) {
      lib <<- dirname(path)
      return(lib)
    }
    new_lib <- tempfile("rmediation-lib-")
    dir.create(new_lib)
    out <- suppressWarnings(system2(
      file.path(R.home("bin"), "R"),
      c("CMD", "INSTALL", "--no-multiarch", "--no-docs", paste0("--library=", shQuote(new_lib)), shQuote(path)),
      stdout = TRUE, stderr = TRUE, env = paste0("R_LIBS=", shQuote(paste(.libPaths(), collapse = .Platform$path.sep)))
    ))
    if (!file.exists(file.path(new_lib, "RMediation", "Meta", "package.rds"))) {
      stop("installing RMediation from the source tree failed:\n", paste(utils::tail(out, 20L), collapse = "\n"))
    }
    lib <<- new_lib
    lib
  }
})

# Run `body` in a fresh process after attaching `packages` in that order; the process ends with the line "OK"
run_attached <- function(packages, body) {
  lib <- attach_lib()
  script <- tempfile(fileext = ".R")
  on.exit(unlink(script), add = TRUE)
  paths <- paste(vapply(unique(c(lib, .libPaths())), deparse, ""), collapse = ", ")
  writeLines(c(
    sprintf(".libPaths(c(%s))", paths),
    sprintf("suppressPackageStartupMessages(library(%s))", packages),
    sprintf("stopifnot(normalizePath(find.package(\"RMediation\")) == normalizePath(file.path(%s, \"RMediation\")))",
            deparse(lib)),
    body,
    "cat(\"OK\\n\")"
  ), script)
  suppressWarnings(system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", shQuote(script)),
                           stdout = TRUE, stderr = TRUE, env = "R_TESTS="))
}

# tidy() of whatever the attached packages can handle
attached_body <- function(packages) {
  c(
    "fit <- lm(mpg ~ wt, data = mtcars)",
    "ll <- tidy(logLik(fit))",
    "stopifnot(is.data.frame(ll), identical(names(ll), c(\"term\", \"estimate\", \"df\")), ll$df == 3)",
    "stopifnot(isTRUE(all.equal(ll$estimate, as.numeric(logLik(fit)))))",
    if ("broom" %in% packages) "stopifnot(identical(tidy(fit)$term, c(\"(Intercept)\", \"wt\")))",
    if ("medfit" %in% packages) {
      c(
        "set.seed(1); d <- data.frame(x = rnorm(60)); d$m <- d$x + rnorm(60); d$y <- d$m + rnorm(60)",
        "mf <- fit_mediation(y ~ x + m, m ~ x, data = d, treatment = \"x\", mediator = \"m\")",
        "stopifnot(\"nie\" %in% tidy(mf)$term)"
      )
    }
  )
}

attach_orders <- list(
  "RMediation",
  c("broom", "RMediation"), c("RMediation", "broom"),
  c("medfit", "RMediation"), c("RMediation", "medfit"),
  c("broom", "medfit", "RMediation"), c("broom", "RMediation", "medfit"),
  c("medfit", "broom", "RMediation"), c("medfit", "RMediation", "broom"),
  c("RMediation", "broom", "medfit"), c("RMediation", "medfit", "broom")
)

for (order in attach_orders) {
  test_that(paste("tidy() works with attached, in this order:", paste(order, collapse = ", ")), {
    for (p in setdiff(order, "RMediation")) skip_if_not_installed(p)
    out <- run_attached(order, attached_body(order))
    expect_identical(utils::tail(out, 1L), "OK", info = paste(out, collapse = "\n"))
  })
}

test_that("the exported tidy() is the one from generics", {
  expect_identical(getExportedValue("RMediation", "tidy"), getExportedValue("generics", "tidy"))
})

test_that("generics::tidy() and broom::tidy() find the logLik method once RMediation is loaded", {
  ll <- logLik(lm(mpg ~ wt, data = mtcars))
  expect_identical(getExportedValue("generics", "tidy")(ll), tidy(ll))
  skip_if_not_installed("broom")
  out <- run_attached("RMediation", c(
    "ll <- logLik(lm(mpg ~ wt, data = mtcars))",
    "stopifnot(identical(broom::tidy(ll), tidy(ll)))"
  ))
  expect_identical(utils::tail(out, 1L), "OK", info = paste(out, collapse = "\n"))
})

test_that("tidy() of an unknown class stops, and names the class", {
  # the words depend on broom, whose default method takes over once it is loaded, attached or not
  body <- function(pattern) {
    c(
      "msg <- tryCatch(tidy(structure(list(), class = \"no_such_tidy_method\")), error = conditionMessage)",
      sprintf("cat(msg, \"\\n\"); stopifnot(is.character(msg), grepl(%s, msg), grepl(\"no_such_tidy_method\", msg))",
              deparse(pattern))
    )
  }
  out <- run_attached("RMediation", body("no applicable method"))
  expect_identical(utils::tail(out, 1L), "OK", info = paste(out, collapse = "\n"))
  skip_if_not_installed("broom")
  out <- run_attached("RMediation", c("loadNamespace(\"broom\")", body("")))
  expect_identical(utils::tail(out, 1L), "OK", info = paste(out, collapse = "\n"))
})
