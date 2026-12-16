# Nicholas Ducharme-Barth
# 2026/12/16
# Created with the help of Google Antigravity
# Tests for the baseline Stock Synthesis (SS3 3.30.19.01) model in
# model-files/stock-synthesis/base, executable availability, .gitignore hygiene,
# and 0-iteration input/par replay consistency.
#
# Copyright (c) 2026 Nicholas Ducharme-Barth
# GPL-3.0

library(testthat)
library(data.table)

skip_if_not_installed("r4ss")
skip_if_not_installed("this.path")

proj_dir = this.path::this.proj()
dir_ss3  = file.path(proj_dir, "model-files", "stock-synthesis", "base")
ss3_ver  = "3.30.19.01"
dir_exe  = file.path(proj_dir, "executables", "stock-synthesis", ss3_ver)
exe_path = file.path(dir_exe, if (.Platform$OS.type == "windows") "ss_win.exe" else "ss_linux")

report_header = function(dir) {
    h = readLines(file.path(dir, "Report.sso"), n = 40L)
    list(
        version  = h[1L],
        gradient = as.numeric(sub("^Convergence_Level: ([^ ]+).*", "\\1",
                                  grep("^Convergence_Level:", h, value = TRUE))),
        log_det  = suppressWarnings(as.numeric(sub("^Hessian: ([^ ]+).*", "\\1",
                                                   grep("^Hessian:", h, value = TRUE))))
    )
}

inputs_raw = suppressWarnings(r4ss::SS_read(dir_ss3, ss_new = FALSE, verbose = FALSE))
inputs_new = suppressWarnings(r4ss::SS_read(dir_ss3, ss_new = TRUE, verbose = FALSE))
rep_base   = suppressWarnings(r4ss::SS_output(
    dir_ss3, covar = TRUE, verbose = FALSE, printstats = FALSE
))

test_that("cross-platform SS3 v3.30.19.01 executables are present", {
    expect_true(file.exists(file.path(dir_exe, "ss_win.exe")))
    expect_true(file.exists(file.path(dir_exe, "ss_linux")))
    expect_gt(file.size(file.path(dir_exe, "ss_win.exe")), 1e6)
    expect_gt(file.size(file.path(dir_exe, "ss_linux")), 1e6)
})

test_that("base model input files parse cleanly and match echoed *.ss_new files", {
    expect_equal(inputs_raw$start$datfile, "ss3.dat")
    expect_equal(inputs_raw$start$ctlfile, "em.ctl")

    d_raw = inputs_raw$dat
    d_new = inputs_new$dat
    expect_equal(d_raw$styr, d_new$styr)
    expect_equal(d_raw$endyr, d_new$endyr)
    expect_equal(d_raw$Nages, d_new$Nages)
    expect_equal(d_raw$Nfleets, d_new$Nfleets)
    expect_equal(d_raw$fleetnames, d_new$fleetnames)
    expect_equal(as.data.frame(d_raw$catch), as.data.frame(d_new$catch), tolerance = 1e-5)
    expect_equal(as.data.frame(d_raw$CPUE), as.data.frame(d_new$CPUE), tolerance = 1e-5)
    expect_equal(as.data.frame(d_raw$lencomp), as.data.frame(d_new$lencomp), tolerance = 1e-5)

    c_raw = inputs_raw$ctl
    c_new = inputs_new$ctl
    for (nm in c("MG_parms", "SR_parms", "Q_parms", "size_selex_parms")) {
        expect_equal(rownames(c_raw[[nm]]), rownames(c_new[[nm]]), info = nm)
        expect_equal(
            c_raw[[nm]][, c("LO", "HI", "PHASE")],
            c_new[[nm]][, c("LO", "HI", "PHASE")],
            tolerance = 1e-6,
            info = nm
        )
    }
})

test_that("committed SS3 outputs are complete, version-matched, and converged", {
    required_files = c(
        "starter.ss", "ss3.dat", "em.ctl", "forecast.ss",
        "starter.ss_new", "data_echo.ss_new", "control.ss_new", "forecast.ss_new",
        "ss.par", "Report.sso", "CompReport.sso", "covar.sso",
        "ss_summary.sso", "warning.sso"
    )
    for (f in required_files) {
        p = file.path(dir_ss3, f)
        expect_true(file.exists(p), info = f)
        expect_gt(file.size(p), 0, label = f)
    }

    hdr = report_header(dir_ss3)
    expect_match(hdr$version, ss3_ver, fixed = TRUE)
    expect_lt(hdr$gradient, 1e-4)
    expect_true(is.finite(hdr$log_det))

    expect_lt(rep_base$maximum_gradient_component, 1e-4)
    expect_true(!is.null(rep_base$CoVar) && isTRUE(rep_base$log_det_hessian > -Inf))
    expect_equal(sum(grepl("LO|HI", rep_base$parameters$Status)), 0L)
})

test_that("0-iteration replay from inputs + ss.par reproduces Report.sso", {
    tmp_run = file.path(tempdir(), paste0("ss3-base-replay-", Sys.getpid()))
    dir.create(tmp_run, recursive = TRUE, showWarnings = FALSE)
    on.exit(unlink(tmp_run, recursive = TRUE), add = TRUE)

    copy_files = c("starter.ss", "ss3.dat", "em.ctl", "forecast.ss", "ss.par")
    ok = file.copy(file.path(dir_ss3, copy_files), file.path(tmp_run, copy_files), overwrite = TRUE)
    expect_true(all(ok))

    st = r4ss::SS_readstarter(file.path(tmp_run, "starter.ss"), verbose = FALSE)
    st$init_values_src = 1
    st$N_bootstraps    = 0
    r4ss::SS_writestarter(st, dir = tmp_run, overwrite = TRUE, verbose = FALSE)

    if (.Platform$OS.type != "windows") Sys.chmod(exe_path, "0755")
    r4ss::run(
        dir = tmp_run,
        exe = exe_path,
        extras = "-maxfn 0 -nohess",
        skipfinished = FALSE,
        show_in_console = FALSE,
        verbose = FALSE
    )
    expect_true(file.exists(file.path(tmp_run, "Report.sso")))

    rep_replay = suppressWarnings(r4ss::SS_output(
        tmp_run, covar = FALSE, verbose = FALSE, printstats = FALSE
    ))

    for (comp in c("TOTAL", "Catch", "Equil_catch", "Survey", "Length_comp", "Recruitment")) {
        expect_equal(
            rep_replay$likelihoods_used[comp, "values"],
            rep_base$likelihoods_used[comp, "values"],
            tolerance = 1e-4,
            info = comp
        )
    }

    dq = function(r, lbl) r$derived_quants$Value[match(lbl, r$derived_quants$Label)]
    expect_equal(dq(rep_replay, "SSB_Virgin"), dq(rep_base, "SSB_Virgin"), tolerance = 1e-4)
    expect_equal(dq(rep_replay, "SSB_2048"), dq(rep_base, "SSB_2048"), tolerance = 1e-4)
})

test_that("01-run-ss3-base.r summarises existing outputs cleanly", {
    env = new.env(parent = globalenv())
    old_rerun = Sys.getenv("SS3_RERUN", unset = NA_character_)
    old_plots = Sys.getenv("SS3_PLOTS", unset = NA_character_)
    on.exit({
        if (is.na(old_rerun)) Sys.unsetenv("SS3_RERUN") else Sys.setenv(SS3_RERUN = old_rerun)
        if (is.na(old_plots)) Sys.unsetenv("SS3_PLOTS") else Sys.setenv(SS3_PLOTS = old_plots)
    }, add = TRUE)
    Sys.setenv(SS3_RERUN = "false", SS3_PLOTS = "false")

    res = source(file.path(proj_dir, "scripts", "01-run-ss3-base.r"), local = env)$value
    expect_s3_class(res, "data.table")
    expect_equal(nrow(res), 1L)
    expect_equal(res$model, "base")
    expect_equal(res$ss3_version, ss3_ver)
    expect_true(res$hessian_ok)
    expect_equal(res$n_on_bounds, 0L)
    expect_equal(res$nll, rep_base$likelihoods_used["TOTAL", "values"], tolerance = 1e-6)
})

test_that(".gitignore excludes transient ADMB files and keeps canonical model files", {
    git_bin = Sys.which("git")
    skip_if(!nzchar(git_bin), "git executable not found")
    skip_if(!dir.exists(file.path(proj_dir, ".git")), "not a git checkout")

    is_ignored = function(rel_path) {
        out = suppressWarnings(system2(
            git_bin,
            c("-C", proj_dir, "check-ignore", "-q", rel_path),
            stdout = FALSE, stderr = FALSE
        ))
        identical(as.integer(out), 0L)
    }

    must_ignore = c(
        "model-files/stock-synthesis/base/admodel.cov",
        "model-files/stock-synthesis/base/admodel.hes",
        "model-files/stock-synthesis/base/ss.cor",
        "model-files/stock-synthesis/base/ss.std",
        "model-files/stock-synthesis/base/ss.bar",
        "model-files/stock-synthesis/base/ss.rep",
        "model-files/stock-synthesis/base/console.output.txt",
        "model-files/stock-synthesis/base/data_expval.ss",
        "model-files/stock-synthesis/base/posteriors.sso",
        "model-files/stock-synthesis/base/plots/index.html"
    )
    for (p in must_ignore) expect_true(is_ignored(p), info = p)

    must_keep = c(
        "model-files/stock-synthesis/base/starter.ss",
        "model-files/stock-synthesis/base/ss3.dat",
        "model-files/stock-synthesis/base/em.ctl",
        "model-files/stock-synthesis/base/forecast.ss",
        "model-files/stock-synthesis/base/Report.sso",
        "model-files/stock-synthesis/base/CompReport.sso",
        "model-files/stock-synthesis/base/covar.sso",
        "model-files/stock-synthesis/base/ss.par",
        "model-files/stock-synthesis/base/control.ss_new",
        "executables/stock-synthesis/3.30.19.01/ss_win.exe",
        "executables/stock-synthesis/3.30.19.01/ss_linux",
        "scripts/01-run-ss3-base.r"
    )
    for (p in must_keep) expect_false(is_ignored(p), info = p)
})
