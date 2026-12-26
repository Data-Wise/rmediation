# inst/CITATION once built a plain vector instead of a bibentry(), so citation("RMediation") was empty.
test_that("the package citation has the 2011 article", {
  path <- system.file("CITATION", package = "RMediation")
  skip_if(path == "", "CITATION not installed")
  cit <- utils::readCitationFile(path, utils::packageDescription("RMediation"))
  expect_length(cit, 1L)
  expect_identical(cit$doi, "10.3758/s13428-011-0076-x")
  expect_identical(cit$year, "2011")
  expect_length(cit$author, 2L)
})
