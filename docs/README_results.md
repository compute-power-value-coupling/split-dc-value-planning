# Simulation results and historical weather data — v1.1.0

Associated manuscript: **Spatiotemporal value guides long-term multi-network co-planning of split training and inference data centres**.

- Data record identifier: https://doi.org/10.5281/zenodo.23663231
- Software record identifier: https://doi.org/10.5281/zenodo.23663942
- Code: https://github.com/compute-power-value-coupling/split-dc-value-planning

The identifiers above were supplied by the authors for the existing Zenodo records. A reserved DOI resolves publicly only after publication. This archive preparation does not itself publish the records. If a new version of an already published record receives a new DOI, update the version-specific references together.

## Files and scope

The six original result ZIPs are retained byte-for-byte. Four additional ZIPs provide conventional planning (CP), out-of-sample (OOS) evaluation, moderate-demand replanning, and historical weather inputs. `SHA256SUMS.txt` lists the ZIP checksums. No result values were changed during packaging.

| ZIP file | Top-level content after extraction | Purpose |
| --- | --- | --- |
| `split-dc-value-planning-results-proposed.zip` | `split-dc-value-planning-results/simulation_output/` | Proposed approach, baseline demand |
| `split-dc-value-planning-results-S1-AHGF.zip` | `split-dc-value-planning-results/cmp_S1_AHGF/` | S1 |
| `split-dc-value-planning-results-S2-PO-VFS-FBR.zip` | `split-dc-value-planning-results/cmp_S2_PO_VFS_FBR/` | S2 |
| `split-dc-value-planning-results-S3-AFZ-VFS-SHAP.zip` | `split-dc-value-planning-results/cmp_S3_AFZ_VFS_SHAP/` | S3 |
| `split-dc-value-planning-results-S4-MRP.zip` | `split-dc-value-planning-results/cmp_S4_MRP/` | S4 |
| `split-dc-value-planning-results-S5-WM.zip` | `split-dc-value-planning-results/cmp_S5_WM/` | S5 |
| `cmp_CP_conventional.zip` | `cmp_CP_conventional/` | CP, baseline demand; originally named `cmp_D1_conventional/` |
| `oos.zip` | `oos/` | Fixed-investment replay, 30 synthetic futures and 10 historical-weather futures |
| `sens_replan.zip` | `sens_replan/` | Three 15-year planning runs with annual demand growth rates at 80% of baseline |
| `weather.zip` | `weather/raw/` | 80 hourly wind/PV series: four sites, two technologies, 2014–2023 |

The old README repeated inside the six original ZIPs describes the original six-scheme archive. This standalone README describes the expanded v1.1.0 data record.

## Extraction and use

Keep the downloaded results under a separate `archive_results/` directory. Extracting all result ZIPs there preserves the original files and keeps them separate from new simulation outputs.

For the existing code's result-summary and plotting entry points, copy the six **inner** scheme directories (`simulation_output/` and the five `cmp_S*/` directories) from `archive_results/split-dc-value-planning-results/` into the code root. Copy `archive_results/cmp_CP_conventional/` into the code root as well when summarising CP. Do not place these directories inside an extra `split-dc-value-planning-results/` wrapper in the code root. Consult the code README for the individual plotting entry points and their scope.

Keep historical OOS and moderate-demand outputs at `archive_results/oos/` and `archive_results/sens_replan/`. Read their CSV files directly when inspecting archived results. The current runners write to `oos/` and `sens_replan/` in the code root; they can skip existing outputs. Do not copy historical outputs into these active output directories or treat the archive as a verified resume cache. The supplied OOS archive has no settings-signature file. Use a clean output directory when changing code, parameters, input checkpoints, or weather inputs.

Extract `weather.zip` into the code's `robustness/` directory to obtain `robustness/weather/raw/*.csv`. In an appropriately configured MATLAB environment, `import_ninja_weather` converts these files to `robustness/weather/weather_hist.mat`. The derived MAT file is not required to inspect the raw archive. No weather download or model execution is needed to inspect the provided results.

## Historical scheme names

The names inside `oos/` and `sens_replan/` are preserved from the original runs:

| Archived name | Manuscript name | Current code identifier |
| --- | --- | --- |
| `Proposed` | Proposed approach | `Proposed` |
| `D1_conventional` | CP | `CP_conventional` |
| `C1_myopic_dro` | S4 | `S4_MRP` |
| `B1_power_value` | S2 | `S2_PO_VFS_FBR` |

This mapping explains stored results; it is not an alias layer in the current MATLAB runners. Re-running or collecting results with those runners requires the identifiers expected by that code. Preserve the downloaded originals separately.

## Result contents and units

- `summary.csv`: 15 annual rows per completed planning run or OOS sample. The Chinese column `年份` is the model year; `累计NPV_亿元` is cumulative discounted NPV; `年度投资_亿元` is annual investment. Monetary columns labelled `亿元` use **10^8 CNY**. One billion CNY equals 10 such units. Power is MW, energy capacity is MWh, and delay is ms where shown in the headers.
- `IRR` in the annual summaries is a fraction (for example, 0.13 means 13%). Columns explicitly labelled `_pct` in OOS aggregate tables use percent.
- `asset_recovery.csv`: asset-level value and investment attribution; read the column names for annual values and units. The manuscript/OOS recovery-gap measure discounts annual asset values at 8% and sums the unrecovered negative balances. It should not be substituted by summing the terminal `NPV_亿` row. The general `compare_cases` script uses its own NPV-row gap convention.
- `hourly_operation/year_XX/`, where supplied: hourly operational outputs; many files are headerless numeric matrices, with layout and units defined by the corresponding exporter (`output_module/export_yearly_data.m`).
- `checkpoint/*.mat`, where supplied: original MATLAB checkpoints. Not every result class contains checkpoints; OOS sample results are provided as CSV tables.
- Figures and run logs included in the submitted result folders are preserved as supplied. The availability of data does not imply that every manuscript panel has an automated plotting entry point in the code release.

### OOS evaluation

`synthetic/` contains four schemes × 30 samples = 120 sample runs; `weather/` contains four schemes × 10 samples = 40 sample runs. Each sample has 15 annual rows and an asset-attribution table. `oos_results.csv` gives sample metrics and `oos_stats.csv` gives distribution statistics. Monetary NPV/gap statistics use 10^8 CNY. `irr_pct` is a percentage.

A percentage advantage computed from scheme mean NPVs, `100 * (mean(Proposed) / mean(comparator) - 1)`, differs from `mean_paired_lead_pct`, which averages the sample-wise percentage advantages. These are distinct statistics. For the supplied synthetic results, the ratio-of-means advantages over CP, S4 and S2 are approximately 77.2%, 7.7% and 2.1%; for the historical-weather results they are 84.7%, 9.2% and 1.8%.

`replay/` contains individual CSV outputs for four schemes, but its supplied aggregate tables contain only the CP/D1 row. Do not interpret those aggregate tables as a complete four-scheme replay summary. The synthetic and weather aggregate tables cover all four schemes.

### Moderate demand-growth replanning

`sens_replan/` contains `demand_0p80_Proposed/`, `demand_0p80_D1_conventional/` and `demand_0p80_C1_myopic_dro/`. The factor 0.8 scales **annual demand growth rates**, not total demand. Each experiment re-plans the 15-year investment trajectory.

| Scheme | Year-15 cumulative NPV (10^8 CNY) |
| --- | ---: |
| Proposed | 487.039 |
| CP (D1) | 270.014 |
| S4 (C1) | 521.217 |

The manuscript's 80.4% comparison is `(487.039 / 270.014 - 1) * 100 = 80.375462%`, rounded to one decimal place. This comparison is specifically against CP. S4 has a higher NPV than Proposed in this moderate-growth experiment.

## Weather source and processing

The 80 original CSV files are Renewables.ninja modelled wind/PV output series based on MERRA-2, not direct station observations. They cover four sites (Inner Mongolia, Gansu, Ningxia and Guizhou) over 2014–2023. The input capacity is 1 kW and timestamps are UTC. Non-leap years contain 8,760 hourly records and leap years contain 8,784. Source and licence comments in each CSV are preserved.

The supplied importer shifts UTC to UTC+8 by circular shifting within each year, removes 29 February, rescales multi-year mean capacity factors to the model baseline by default, and clips wind/PV factors to 0.85/0.90. Passing `false` disables rescaling but does not disable time conversion or clipping. The raw CSV archive remains unchanged.

Source: https://www.renewables.ninja/

Source-method references, as cited in the CSV metadata:
- Wind: https://doi.org/10.1016/j.energy.2016.08.068
- PV: https://doi.org/10.1016/j.energy.2016.08.060

## Licence and attribution

The authors' simulation results are distributed under Creative Commons Attribution 4.0 (CC BY 4.0), as specified for the data record. The **third-party weather CSV files retain the CC BY-NC 4.0 licence stated in their original metadata**; the authors' result licence does not replace that licence. The software is separately released under MIT in the code repository. Preserve source attribution and licence comments when redistributing the weather files.

Creators, in order: Yuqian Liu; Guojian Sun; Peng Sun; Mao Yang; Zhe Chen. Yuqian Liu and Guojian Sun contributed equally. Peng Sun is the corresponding author (sunpeng@neepu.edu.cn). Full affiliations are in the software's `CITATION.cff` and the Zenodo creator metadata.

Archive preparation checked ZIP integrity, file identity, CSV coverage and selected manuscript numbers. It did not execute MATLAB, optimisation, simulation or plotting on the packaging computer.
