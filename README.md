# Spatiotemporal value guides long-term multi-network co-planning of split training and inference data centres

**Version 1.1.0.** MATLAB code accompanying the manuscript *"Spatiotemporal value guides long-term multi-network co-planning of split training and inference data centres"* (submitted to *Nature Communications*).

The code plans, year by year over a 15-year horizon, investment in training and inference computing, wind and solar generation, western and eastern storage, inter-regional HVDC corridors and direct fibre routes for seven East Data West Computing hubs on a modified IEEE 118-bus system and a seven-node backbone network. Each year's plan is verified by an 8,760-h digital twin.

## Links

- Code: [GitHub repository](https://github.com/compute-power-value-coupling/split-dc-value-planning)
- Software DOI (reserved): [10.5281/zenodo.23663942](https://doi.org/10.5281/zenodo.23663942)
- Data DOI (reserved): [10.5281/zenodo.23663231](https://doi.org/10.5281/zenodo.23663231)
- [Results package guide and provenance](docs/README_results.md) · [中文说明](docs_README_zh.md)

These are the existing reserved DOIs. Their publication status has not been confirmed for this release preparation; a reserved DOI alone does not establish public access. Use the files supplied with the submission or the published records when available.

## System requirements

- MATLAB R2024a with Optimization Toolbox, Deep Learning Toolbox and Statistics and Machine Learning Toolbox
- [YALMIP](https://yalmip.github.io) (investment master problem)
- [MATPOWER](https://matpower.org) (required for the default IEEE 118-bus network constraints and power flow screening; omitting it changes the planning model)
- [Gurobi](https://www.gurobi.com) with its MATLAB interface (free academic licence). Gurobi is required for full planning runs, because the investment master problem is solved with Gurobi through YALMIP (`P.solver = 'gurobi'` in `init_parameters.m`). The demo uses a saved investment plan and does not solve the investment master problem.
- The OOS evaluator runs serially by default. Its optional `workers` argument requires Parallel Computing Toolbox; solver threading is configured separately.

## Installation

1. Install MATLAB R2024a with the three toolboxes above.
2. Install YALMIP and MATPOWER and add them to the MATLAB path (`addpath(genpath(...)); savepath`).
3. Install Gurobi (required for full planning; optional for the demo), activate the academic licence and run `gurobi_setup` in `<gurobi>/matlab`.
4. Clone or download this repository; no compilation is needed.

Installation and execution times depend on the machine and solver setup. No installation benchmark, MATLAB execution, model run or figure regeneration was performed during this release preparation.

## Demo (operating-layer check with saved results)

1. Obtain the result packages and extract them as described under **Data** below. Keep the archive copies in `archive_results/`; copy `simulation_output/` into the repository root for the default demo. A comparison demo also needs the corresponding `cmp_*/` folder, including `checkpoint/ckpt_latest.mat`.
2. In MATLAB, change to the repository root and run

```matlab
demo_quick_check
```

The demo (i) checks the dependencies, (ii) holds the realised 15-year investment of the proposed approach fixed and re-runs the 8,760-h operating layer of every year, and (iii) redraws the main-text simulation figures. It compares the original and replayed economics of the saved plan; regenerating investment decisions, including world-model learning, requires the full planning run below (`main_15year_simulation`). Existing completed results in `oos/replay/` are reused. To perform a fresh operating-layer check, move previous replay output out of that directory first. A mismatch is printed as a diagnostic, not raised as a failed test.

Expected output: the console line `原累计NPV 701.8亿 | 运行层重跑 701.8亿` (original and re-computed cumulative NPV, 10^8 CNY; console messages of the code are in Chinese), and figures N01–N10, N12–N13 and M1–M4 in `simulation_output/paper_figs/`. `demo_quick_check('S4_MRP')` selects S4; use the current identifiers listed below for other schemes. The corresponding reported NPV is in Table 2. This expected output has not been verified by running the demo during release preparation.

## Instructions for use and reproduction of the paper

Run from the repository root. These commands write outputs; use a separate working copy for new experiments and retain the supplied results in `archive_results/`. Full planning commands can replace reports in their output directories.

```matlab
main_15year_simulation                     % proposed approach, results written to simulation_output/
run_comparison                             % comparison schemes S1–S5, results written to cmp_S1_AHGF/ … cmp_S5_WM/
plot_paper_figures('simulation_output')    % main-text simulation figures
plot_comparison_figures                    % comparison figures
cd sensitivity; run_sensitivity; cd ..      % Fig. 6f: economic perturbations (re-evaluates existing results, no re-planning)
run_comparison({'CP_conventional'})         % conventional planning benchmark CP, results written to cmp_CP_conventional/
addpath('robustness')
run_oos_evaluation('replay')                % replay the operating layer for Proposed, CP, S4 and S2 by default
run_oos_evaluation('synthetic')             % 30 out-of-sample futures (re-evaluates realised investment, no re-planning)
run_oos_evaluation('weather')               % weather futures, after importing all 2014–2023 inputs
run_demand_moderate                         % moderate demand-growth trajectory (re-plans Proposed, CP and S4)
```

Figure text defaults to 14 pt and the layout adapts automatically (`utils/fit_figure_text.m`); pass a size as the third argument to change it, e.g. `plot_paper_figures('simulation_output', true, 18)`.

For the proposed planning run, set `P.resume = true` in `init_parameters.m` before rerunning `main_15year_simulation`; assigning `P.resume` only in the MATLAB workspace is insufficient because the script reinitialises `P`. A matching `checkpoint/ckpt_latest.mat` is required. For a staged run, set `P.stop_after_year` in that file, then clear it to `[]` when resuming. `run_comparison` and `run_demand_moderate` enable resume internally. Keep code, inputs and parameters unchanged when continuing an experiment; a checkpoint with a different internal build tag is moved aside and planning starts from year 1.

Planning seeds are fixed for each year in the code. Numerical equivalence between uninterrupted and resumed runs was not tested during release preparation. All parameters, with sources and assumptions, are set in `init_parameters.m`.

The OOS evaluator writes per-sample `summary.csv` and `asset_recovery.csv`, plus `oos_results.csv` and `oos_stats.csv`; it does not write planning checkpoints for OOS samples. It reuses completed samples. Its settings check covers selected options but does not authenticate legacy output or every changed input. For a new configuration or changed checkpoint, retain old `oos/<mode>/` output separately and start in a clean working copy; do not copy the historical OOS archive into the active `oos/` directory. The included OOS entry point produces numerical CSVs; this code package does not include a dedicated Fig. 6g plotting script.

## Code structure and correspondence with Methods

| Methods section | Main files |
|---|---|
| Data collection and processing | `data_loader/`, `init_parameters.m` |
| Service value metering on an asymmetric heterogeneous graph (SKU-AHGF) | `utils/task_ratio_at.m`, `utils/reach_*.m`, `DACS/solve_subproblem_lp_fast.m`, `VAIC/solve_master_problem.m`, `benders/` |
| Asset value attribution and lifetime recursion (AFZ-VFS-FBR) | `output_module/compute_asset_attribution.m`, `output_module/value_flow_stock_fbr.m`, `AEMF/wm_sample_generator.m` |
| Value learning world model for long-term decisions (VLM-WM) | `AEMF/vlm_wm_rl.m`, `AEMF/wm_mlp_train.m` |
| Digital twin (8,760-h verification) | `utils/simulate_actual_operation.m` |
| Ex-post N−1 screening | `output_module/verify_dc_powerflow_n1.m` |
| Sensitivity to economic parameters (Fig. 6f) | `sensitivity/run_sensitivity.m`, `sensitivity/plot_sensitivity_figure.m` |
| Conventional planning, out-of-sample futures, historical weather years and moderate demand growth (Supplementary Note 7) | `robustness/benchmark_cases.m`, `robustness/run_oos_evaluation.m`, `robustness/run_demand_moderate.m`, `robustness/import_ninja_weather.m` |

## Data

The Data release contains the original six scheme packages plus four additions. The code ZIP contains the MATLAB sources; result files are supplied separately. See [the results guide](docs/README_results.md) for file contents, provenance and numerical checks.

| Package | Top-level folder | Extraction location |
|---|---|---|
| `split-dc-value-planning-results-proposed.zip` | `split-dc-value-planning-results/simulation_output/` | `archive_results/` |
| `split-dc-value-planning-results-S1-AHGF.zip` | `split-dc-value-planning-results/cmp_S1_AHGF/` | `archive_results/` |
| `split-dc-value-planning-results-S2-PO-VFS-FBR.zip` | `split-dc-value-planning-results/cmp_S2_PO_VFS_FBR/` | `archive_results/` |
| `split-dc-value-planning-results-S3-AFZ-VFS-SHAP.zip` | `split-dc-value-planning-results/cmp_S3_AFZ_VFS_SHAP/` | `archive_results/` |
| `split-dc-value-planning-results-S4-MRP.zip` | `split-dc-value-planning-results/cmp_S4_MRP/` | `archive_results/` |
| `split-dc-value-planning-results-S5-WM.zip` | `split-dc-value-planning-results/cmp_S5_WM/` | `archive_results/` |
| `cmp_CP_conventional.zip` | `cmp_CP_conventional/` | `archive_results/` |
| `oos.zip` | `oos/` | `archive_results/` |
| `sens_replan.zip` | `sens_replan/` | `archive_results/` |
| `weather.zip` | `weather/raw/` | `robustness/` |

Unzip each package once at the listed location, avoiding an extra ZIP-name wrapper directory. For plotting or replay, copy the required six inner scheme folders from `archive_results/split-dc-value-planning-results/` to the code root, and copy `archive_results/cmp_CP_conventional/` to the code root when needed. The CP package uses the current folder name; its source archive was named `cmp_D1_conventional.zip`.

Historical OOS and moderate-demand results retain their original internal identifiers:

| Historical identifier | Current code identifier | Paper label |
|---|---|---|
| `D1_conventional` | `CP_conventional` | CP |
| `C1_myopic_dro` | `S4_MRP` | S4 |
| `B1_power_value` | `S2_PO_VFS_FBR` | S2 |

Read the supplied OOS tables under `archive_results/oos/<mode>/` and moderate-demand results under `archive_results/sens_replan/` directly. Their original directory and CSV identifiers are preserved. Current execution and collection scripts use the current identifiers and do not automatically map these legacy names. New OOS runs write to `oos/`; new moderate-demand runs write to `sens_replan/demand_0p80_<current identifier>/`. Keep those outputs separate from `archive_results/`.

- Power network: IEEE 118-bus case from MATPOWER (`case118`), load and line capacities scaled 20-fold.
- Hourly wind, solar and electricity price series and the three-year initial history are generated by `data_loader/load_initial_history.m` with fixed random seeds.
- Demand shares, prices and investment costs are listed in `init_parameters.m` and in Supplementary Tables 1 and 2 of the paper.
- Map figures: the submitted figures use the Tianditu standard map (approval No. GS(2024)0650), which is not redistributed here. Download the provincial GeoJSON from https://cloudcenter.tianditu.gov.cn/administrativeDivision and save it as `map_data/中国_省.geojson`; otherwise the code falls back to the simplified Apache ECharts outline included in `map_data/` (Apache-2.0) for preview only.

## Optional and inactive modules

The paper configuration is defined in `init_parameters.m`; experiment-specific overrides are in `comparison_cases.m` and `robustness/benchmark_cases.m`. Modules switched off there (for example `enable_RL_cut`, and the heuristic operating subproblems used only when `recourse_lp = false`) are retained for completeness but do not affect the reported results.

## Licence

MIT licence (see `LICENSE`). If you use this code, please cite the paper and the Zenodo archive (see `CITATION.cff`).

## Historical weather years

Hourly wind and solar output (2014–2023) at the four western hub sites listed in `robustness/ninja_sites.m` is obtained from Renewables.ninja (MERRA-2; wind: Vestas V90 2000, hub height 100 m; PV: fixed, south-facing, tilt equal to site latitude, 10% system loss; capacity 1 kW). Save the hourly CSV files as `robustness/weather/raw/<wind|pv>_<site>_<year>.csv` (sites: neimenggu, gansu, ningxia, guizhou), either manually or by running `robustness/ninja_browser_download.js` in the browser console of a logged-in Renewables.ninja session, then run `import_ninja_weather`. The 80 raw CSV files are supplied separately in the Data package `weather.zip`, rather than in the code ZIP. Extract it into `robustness/` so that the files are directly under `robustness/weather/raw/`, then run `import_ninja_weather` from the root after `addpath('robustness')`. The importer writes `robustness/weather/weather_hist.mat`; verify its reported coverage is all ten years, because incomplete years are skipped by the importer. Weather evaluation uses ten cyclic 15-year sequences, with a different historical starting year for each sample.

## Authors and correspondence

Yuqian Liu¹†, Guojian Sun²†, Peng Sun¹*, Mao Yang¹ and Zhe Chen³.

¹ Key Laboratory of Modern Power System Simulation and Control & Renewable Energy Technology, Ministry of Education (Northeast Electric Power University), Jilin 132012, China

² Jiangxi University of Finance and Economics, Nanchang 330013, China

³ Aalborg University

† Yuqian Liu and Guojian Sun contributed equally.

* Correspondence: Peng Sun, sunpeng@neepu.edu.cn.
