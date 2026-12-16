# Nicholas Ducharme-Barth
# 2026/12/16
# Created with the help of Google Antigravity
# Run all testthat checks for Stock Synthesis model files and repository hygiene.
#
# Copyright (c) 2026 Nicholas Ducharme-Barth
# GPL-3.0

library(testthat)

proj_dir = this.path::this.proj()
test_dir(
    file.path(proj_dir, "tests", "testthat"),
    reporter = "progress",
    stop_on_failure = TRUE
)
