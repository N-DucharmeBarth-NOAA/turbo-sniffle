# Nicholas Ducharme-Barth
# 2026/12/16
# Created with the help of Google Antigravity
# Run and summarise the baseline Stock Synthesis (SS3 3.30.19.01) model in
# model-files/stock-synthesis/base using r4ss.
#
# Environment variables:
#   SS3_NOHESS=true   skip Hessian inversion (-nohess) for quick iteration
#   SS3_RERUN=true    force re-running SS3 even when outputs already exist
#   SS3_PLOTS=true    generate r4ss PNG plots and tabbed HTML viewer in plots/
#
# OUTPUTS:
#   model-files/stock-synthesis/base/   SS3 outputs (Report.sso, ss.par, *.ss_new, ...)
#   model-files/stock-synthesis/base/plots/   (optional, when SS3_PLOTS=true)
#
# Copyright (c) 2026 Nicholas Ducharme-Barth
# GPL-3.0

#_____________________________________________________________________________
# Packages
    library(data.table)
    library(r4ss)

#_____________________________________________________________________________
# Project paths
    proj_dir = this.path::this.proj()
    dir_ss3  = file.path(proj_dir, "model-files", "stock-synthesis", "base")

    nohess  = identical(Sys.getenv("SS3_NOHESS"), "true")
    rerun   = identical(Sys.getenv("SS3_RERUN"), "true")
    do_plot = identical(Sys.getenv("SS3_PLOTS"), "true")
    extras  = if (nohess) "-nohess" else ""

    ss3_ver = "3.30.19.01"
    exe = file.path(
        proj_dir, "executables", "stock-synthesis", ss3_ver,
        if (.Platform$OS.type == "windows") "ss_win.exe" else "ss_linux"
    )

#_____________________________________________________________________________
# Run Stock Synthesis
    done = file.exists(file.path(dir_ss3, "Report.sso")) &&
        (nohess || file.exists(file.path(dir_ss3, "covar.sso"))) &&
        !rerun

    if (!done) {
        if (!file.exists(exe)) {
            stop(sprintf("SS3 executable not found at: %s", exe), call. = FALSE)
        }
        if (.Platform$OS.type != "windows") Sys.chmod(exe, "0755")
        status = r4ss::run(
            dir = dir_ss3,
            exe = exe,
            extras = extras,
            skipfinished = FALSE,
            show_in_console = FALSE,
            verbose = TRUE
        )
        if (!file.exists(file.path(dir_ss3, "Report.sso"))) {
            stop(sprintf("SS3 did not finish for %s (%s).", dir_ss3, status), call. = FALSE)
        }
    } else {
        message("Existing SS3 outputs found in ", dir_ss3, " (set SS3_RERUN=true to re-run).")
    }

#_____________________________________________________________________________
# Summarise model output
    rep = SS_output(
        dir = dir_ss3,
        covar = !nohess && file.exists(file.path(dir_ss3, "covar.sso")),
        verbose = FALSE,
        printstats = FALSE
    )

    dq = function(rep, label) {
        x = rep$derived_quants
        v = x$Value[match(label, x$Label)]
        if (length(v) == 0L || is.na(v)) NA_real_ else v
    }
    lk_val = function(lk, comp) if (comp %in% rownames(lk)) lk[comp, "values"] else NA_real_

    lk = rep$likelihoods_used
    end_yr = rep$endyr
    init_f_idx = grep("^InitF_", rep$parameters$Label)

    ssb0    = dq(rep, "SSB_Virgin")
    ssb_end = dq(rep, paste0("SSB_", end_yr))

    summary_dt = data.table(
        model           = "base",
        ss3_version     = ss3_ver,
        n_par           = rep$N_estimated_parameters,
        nll             = lk_val(lk, "TOTAL"),
        nll_catch       = lk_val(lk, "Catch"),
        nll_equil_catch = lk_val(lk, "Equil_catch"),
        nll_survey      = lk_val(lk, "Survey"),
        nll_length      = lk_val(lk, "Length_comp"),
        nll_recruit     = lk_val(lk, "Recruitment"),
        nll_priors      = lk_val(lk, "Parm_priors"),
        max_gradient    = rep$maximum_gradient_component,
        hessian_ok      = !is.null(rep$CoVar) && isTRUE(rep$log_det_hessian > -Inf),
        ln_r0           = rep$parameters["SR_LN(R0)", "Value"],
        init_f          = if (length(init_f_idx) > 0L) rep$parameters$Value[init_f_idx[1L]] else NA_real_,
        ssb0            = ssb0,
        ssb_end         = ssb_end,
        depletion       = ssb_end / ssb0,
        # starter depl_basis = 2 reports Bratio_<yr> as SSB / SSB_MSY
        ssb_over_msy    = dq(rep, paste0("Bratio_", end_yr)),
        f_end           = dq(rep, paste0("F_", end_yr)),
        ssb_msy         = dq(rep, "SSB_MSY"),
        f_msy           = dq(rep, "annF_MSY"),
        n_on_bounds     = sum(grepl("LO|HI", rep$parameters$Status))
    )
    print(summary_dt)

    if (summary_dt$n_on_bounds > 0L) {
        on_bounds = as.data.table(rep$parameters)[grepl("LO|HI", Status),
            .(Label, Value, Phase, Min, Max, Init, Gradient, Status)]
        message(sprintf("\nParameters on bounds (%d):", nrow(on_bounds)))
        print(on_bounds)
    }

#_____________________________________________________________________________
# Optional diagnostic plots & HTML viewer
    if (do_plot) {
        SS_plots(
            replist = rep,
            dir = dir_ss3,
            plot = 1:26,
            png = TRUE,
            html = TRUE,
            printfolder = "plots",
            catchasnumbers = FALSE,
            verbose = TRUE
        )
    }

    invisible(summary_dt)
