# turbo-sniffle

[![tests](https://github.com/N-DucharmeBarth-NOAA/turbo-sniffle/actions/workflows/tests.yaml/badge.svg)](https://github.com/N-DucharmeBarth-NOAA/turbo-sniffle/actions/workflows/tests.yaml)

An example Stock Synthesis (SS3) model for opakapaka. The repository holds the model inputs, the fitted outputs, SS3 executables pinned to one version, an R script that runs and summarises the model, and a `testthat` suite that runs in CI.

## Repository layout

```
executables/stock-synthesis/3.30.19.01/   SS3 executables (ss_win.exe, ss_linux)
model-files/stock-synthesis/base/         Base model inputs and committed outputs
scripts/01-run-ss3-base.r                 Run the base model (if needed) and summarise results
tests/run-tests.r                         Test runner
tests/testthat/test-ss3-base.r            Model, reproducibility, and repo hygiene tests
.github/workflows/tests.yaml              GitHub Actions workflow that runs the tests
```

### Base model

| File | Purpose |
|------|---------|
| `starter.ss` | Starter file (points to `ss3.dat` and `em.ctl`) |
| `ss3.dat` | Data: 1949–2048, 1 season, 1 sex, 43 ages, 3 fleets (`Comm`, `Non_comm`, `ResFish` survey) |
| `em.ctl` | Control file |
| `forecast.ss` | Forecast settings |

The SS3 outputs (`Report.sso`, `CompReport.sso`, `covar.sso`, `ss.par`, `*.ss_new`, etc.) are committed so you can inspect and test results without re-running the model. Scratch ADMB/SS3 files and plot folders are listed in `.gitignore`.

## Requirements

- R (CI uses 4.6.2)
- R packages: `r4ss`, `data.table`, `this.path`, `testthat`

```r
install.packages(c("data.table", "this.path", "testthat"))
install.packages("r4ss", repos = c("https://r4ss.r-universe.dev", "https://cloud.r-project.org"))
```

The SS3 3.30.19.01 executables for Windows and Linux are in `executables/`, so you don't need to install SS3 separately. The script picks the right one for your OS.

## Running the model

From the repository root:

```sh
Rscript scripts/01-run-ss3-base.r
```

If outputs already exist, the script skips SS3 and only summarises them. It prints a one-row `data.table` with the likelihood components, maximum gradient, Hessian status, SSB0, terminal SSB, depletion, SSB/SSB_MSY, F, MSY reference points, and how many parameters are on bounds. It also lists any parameters that are on bounds.

Environment variables control its behaviour:

| Variable | Effect |
|----------|--------|
| `SS3_RERUN=true` | Re-run SS3 even if outputs already exist |
| `SS3_NOHESS=true` | Skip Hessian inversion (`-nohess`) for faster runs |
| `SS3_PLOTS=true` | Write r4ss diagnostic plots and an HTML viewer to `model-files/stock-synthesis/base/plots/` |

Example:

```sh
SS3_RERUN=true SS3_PLOTS=true Rscript scripts/01-run-ss3-base.r
```

Re-running overwrites the committed outputs in `model-files/stock-synthesis/base/`.

## Tests

```sh
Rscript tests/run-tests.r
```

The suite checks that:

- both SS3 executables are present
- the input files parse and match the echoed `*.ss_new` files
- the committed outputs are complete, come from SS3 3.30.19.01, and show convergence (max gradient < 1e-4, invertible Hessian, no parameters on bounds)
- a 0-iteration run from the inputs plus `ss.par` reproduces the committed likelihoods and SSB
- `scripts/01-run-ss3-base.r` runs cleanly against the committed outputs
- `.gitignore` excludes scratch files and keeps the files that should be committed

GitHub Actions runs these tests on every push to `main`, on pull requests, and on manual dispatch.

## License

This code is licensed under the GNU General Public License version 3 (GPLv3). See [LICENSE.md](LICENSE.md).

## Disclaimer

This repository is a scientific product and is not official communication of the National Oceanic and Atmospheric Administration, or the United States Department of Commerce. All NOAA GitHub project code is provided on an ‘as is’ basis and the user assumes responsibility for its use. Any claims against the Department of Commerce or Department of Commerce bureaus stemming from the use of this GitHub project will be governed by all applicable Federal law. Any reference to specific commercial products, processes, or services by service mark, trademark, manufacturer, or otherwise, does not constitute or imply their endorsement, recommendation or favoring by the Department of Commerce. The Department of Commerce seal and logo, or the seal and logo of a DOC bureau, shall not be used in any manner to imply endorsement of any commercial product or activity by DOC or the United States Government.
