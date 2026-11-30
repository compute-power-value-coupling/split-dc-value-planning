# Spatiotemporal value guides long-term multi-network co-planning of split training and inference data centres

版本 **1.1.0**。算电通信多网价值规划（SLA–SKU异质图网络流 · AFZ-VFS-FBR · VLM-WM），对应投稿至 *Nature Communications* 的同名论文。

- [GitHub 仓库](https://github.com/compute-power-value-coupling/split-dc-value-planning)
- Software 预留 DOI：[10.5281/zenodo.23663942](https://doi.org/10.5281/zenodo.23663942)
- Data 预留 DOI：[10.5281/zenodo.23663231](https://doi.org/10.5281/zenodo.23663231)
- [结果包、目录与来源说明](docs/README_results.md)；[英文说明](README.md)

本次归档整理未确认这两个记录的公开发布状态；预留 DOI 本身不代表数据已公开可下载。请使用随投稿提供的文件，或记录公开后的下载文件。

## 环境

- MATLAB R2024a；Optimization Toolbox、Deep Learning Toolbox、Statistics and Machine Learning Toolbox
- Gurobi（含 MATLAB 接口）和 YALMIP 用于投资主问题，完整规划运行需要 Gurobi。
- MATPOWER 用于默认 IEEE 118 节点网络约束和 N−1 筛查；缺少它会省略规划线路约束，不能视为相同模型的复现。
- OOS 默认串行；指定 `workers` 启用并行评估时另需 Parallel Computing Toolbox。

按英文说明的 Installation 安装并配置依赖。本次归档整理没有进行 MATLAB 执行、模型运行、绘图重建或安装耗时测试，运行时间需在实际环境测量。

## 运行

在代码根目录运行。命令会写入结果；请保留 `archive_results/` 中的归档副本，并用单独工作副本开展新实验。完整规划可能替换其输出目录中的报告。

```matlab
main_15year_simulation            % 主结果(本文方法), 输出至 simulation_output/
plot_paper_figures('simulation_output')   % 本文仿真图 N01–N10、N12–N13 + 国家地图仿真图 M1–M4, 自动弹出并保存(PNG 600dpi + PDF); 加参数 false 则只保存不弹出
run_comparison                           % S1–S5 五组规划，写入各 cmp_*/ 目录
plot_comparison_figures                   % 本文与五组单因素对比图 K01–K05 (读取已有结果, 无需重跑)
cd sensitivity; run_sensitivity; cd ..    % 图6f：已有投资与运行结果的经济参数事后评估
run_comparison({'CP_conventional'})       % 传统规划基准CP, 输出至 cmp_CP_conventional/
addpath('robustness')
run_oos_evaluation('replay')              % 默认检查 Proposed、CP、S4、S2 的运行层与累计NPV
run_oos_evaluation('synthetic')           % 30个样本外未来(固定已实现投资, 不重新规划)
run_oos_evaluation('weather')             % 10个历史气象年(先运行 import_ninja_weather)
run_demand_moderate                       % 中速需求增长轨迹(重新规划本文方法、CP与S4)
```

图中字号默认 14 磅, 版面随字号自动调整(utils/fit_figure_text.m); 第三个参数可指定字号, 如 `plot_paper_figures('simulation_output', true, 18)`。

本文方法续跑需在 `init_parameters.m` 中设置 `P.resume = true`，再运行 `main_15year_simulation`；只在 MATLAB 工作区赋值无效，因为主脚本会重新初始化 `P`。分阶段运行可在该文件中设置 `P.stop_after_year = 3`，续跑时改回 `[]`。需要保留同一输出目录的 `checkpoint/ckpt_latest.mat`；`run_comparison` 和 `run_demand_moderate` 内部已启用续跑。续跑时应保持代码、输入与参数一致；内部 build tag 不符时，代码会移走旧检查点并从第1年开始。代码逐年固定随机种子，但本次整理未运行测试来验证一次跑完与续跑的数值一致性。

OOS 逐样本输出 `summary.csv`、`asset_recovery.csv`，汇总为 `oos_results.csv`、`oos_stats.csv`；该入口不为 OOS 样本写出规划检查点。已完成样本会被复用，设置签名仅检查部分选项，不能认证历史结果或所有输入变化。更换配置或检查点时，应保留旧输出并在干净工作副本中运行，不要把历史 OOS 结果复制进当前运行目录 `oos/`。本代码包的 OOS 入口生成数值 CSV，未包含专用的图6g绘图脚本。

## 结构与方法对应

| 目录/文件 | 论文对应 |
|---|---|
| `utils/task_ratio_at.m`, `utils/reach_*.m`, `DACS/solve_subproblem_lp_fast.m` | 第2节 SLA–SKU驱动的异质图网络流、服务可达域（规划运行模型：12个月代表周×168h LP）|
| `VAIC/solve_master_problem.m`, `benders/inner_benders_loop.m` | 第2.6/5节 年度规划主问题与Benders分解（精确对偶割、下界预热、选址枚举、近端信赖域）|
| `utils/simulate_actual_operation.m` | 8760h实际运行层（数字孪生，用于检验与价值归因）|
| `output_module/compute_asset_attribution.m`, `output_module/value_flow_stock_fbr.m`, `AEMF/wm_sample_generator.m` | 第3节 AFZ-VFS-FBR：价值流、存量、协态、反事实边际 |
| `AEMF/vlm_wm_rl.m`, `AEMF/wm_mlp_train.m`, `output_module/planning_mechanics_report.m` | 第4节 VLM-WM：世界模型、critic、CEM推演、规划力学、候选检验 |
| `robustness/` | 补充说明7：传统规划基准、样本外未来、历史气象年与中速需求增长 |
| `init_parameters.m` | 全部参数（含来源与假设注释）|

## 数据

Data 包由原六个方案包和四个新增包组成，代码 ZIP 不含这些结果。完整清单与来源见 [docs/README_results.md](docs/README_results.md)。

| 压缩包 | 包内顶层目录 | 解压位置 |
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

各包在指定位置解压一次，避免多套一层 ZIP 文件名目录。重绘或 replay 时，只将所需的 `simulation_output/`、`cmp_*/` 从 `archive_results/` 复制到代码根目录。CP 发布包已采用当前目录名，其原始来件名为 `cmp_D1_conventional.zip`。

历史 OOS 与温和需求结果保留原目录和 CSV 内部名称：

| 历史标识 | 当前代码标识 | 论文标识 |
|---|---|---|
| `D1_conventional` | `CP_conventional` | CP |
| `C1_myopic_dro` | `S4_MRP` | S4 |
| `B1_power_value` | `S2_PO_VFS_FBR` | S2 |

直接读取 `archive_results/oos/<mode>/` 下的汇总与逐样本 CSV，以及 `archive_results/sens_replan/` 下的原结果。当前运行及汇总脚本不会自动映射旧名；新 OOS 写入代码根目录 `oos/`，新温和需求运行写入 `sens_replan/demand_0p80_<当前标识>/`。请与 `archive_results/` 中的历史数据分开保留。

`weather.zip` 单独解压到 `robustness/`，应得到 `robustness/weather/raw/` 中80个 CSV。运行 `addpath('robustness'); import_ninja_weather` 生成 `robustness/weather/weather_hist.mat`，并检查输出确实涵盖2014–2023全部十年；导入器会跳过文件不全的年份。气象检验采用十条不同历史起点的15年循环序列。下载来源和参数见英文说明的 Historical weather years。

- 电网：IEEE 118节点（MATPOWER `case118`，负荷与机组×20）
- 风光出力与电价：`data_loader/load_initial_history.m` 生成的3年合成小时序列（固定种子2024，季节与日内形状参数见文件）
- 需求结构：按公开行业测算标定的三族份额（非AI/AI推理/AI训练），Y6之后为情景外推
- 骨干网时延：`data_loader/load_comm_delay_matrix.m`

## 建模边界

运行模型为线性（不含机组组合与整数任务调度）；电网约束在规划层以DC-PTDF软约束计入；实际运行层为规则型数字孪生，与规划模型逐年校准；线路额定值为推定值。

## 遗留模块

`AEMF/BendersRLEnvironment.m` 等旧强化学习割模块默认关闭（`P.enable_RL_cut=false`），不参与本文结果；`DACS/subproblem_DACS_*.m` 为旧启发式运行子问题（`P.recourse_lp=false` 时启用）。


## 仿真图（一图一幅，读取已有结果，无需重跑规划）

输出到 `simulation_output/paper_figs/`，每张图 PNG（600 dpi）+ PDF。字体按 Arial、Helvetica、Liberation Sans 顺序选取，均不可用时使用 MATLAB 默认字体。当前入口不生成 N11。

| 编号 | 图式 | 内容 |
|---|---|---|
| N01 | 三维切片瀑布 | x 年份, y SLA类别(A/B/C/D), z 需求功率, 颜色 = 单位电量服务价值(SKU) |
| N02 | 散点 + 二维核密度 + 边缘分布 | 西部绿电出力 vs 训练负荷(第5/10/15年) |
| N03 | 六边形分箱 + 条件均值/95%置信带 | 东西部电价差 → 西部承接迁移与跨域服务功率 |
| N04 | 月份–时刻三维地形 + 底面投影 | 末年训练负荷(高度) 与 西部绿电(颜色) |
| N05 | 山脊图 | 15年小时训练负荷分布演化(竖线为中位数) |
| N06 | 价值势地形 + 规划轨迹 | 世界模型样本三次响应面, 叠加实际规划路径 |
| N07 | 正负堆叠流 | 各资产累计折现运营价值 + 系统净值 |
| N08 | 气泡矩阵 | 颜色 = 边际学习力 ρ, 面积 = 次年投资速度 |
| N09 | 联合核密度 + 边缘分布 | 上年学习力 ρ 与本年投资速度 |
| N10 | 热图 + 顶部曲线 | 前瞻−近视首年增量 与 逐年前瞻价值 VoF |
| N12 | 相关性矩阵 + 聚类树 | 第5年与末年逐小时的绿电出力/训练负荷/HVDC外送/跨域服务承接/东西部电价: 下三角散点, 对角核密度, 上三角末年 Pearson r |
| N13 | 三维收敛曲面 | x 迭代轮次, y 规划年份, z/颜色 = Benders 上下界间隙(对数), 各年终止后保持末轮间隙 |
| M1 | 全国流线地图 | 东部推理→西部训练任务流(B+C), 每条流线 = 一个年份 |
| M2 | 全国流线地图 | 西电东送 HVDC 逐年通道容量 |
| M3 | 全国流线地图 | 训练→推理跨网价值流 |
| M4 | 时空立方体 | x,y 地图, z 年份, 颜色 = 任务流强度, 竖柱 = 节点容量 |
| K01 | 箱线 + 抖动散点 | 末年365个日均训练算力利用率, 顶部标注年均值与名次 |
| K02 | 平行坐标 | 规划中后期(第8–15年)逐年 9 项指标组内归一化得分: 淡线为每种方法每一年, 粗线为组均值, 阴影为四分位带 |
| K03 | 山脊图 | 末年小时闲置训练算力, 标注相对本文变化 |
| K04 | 三维切片 | 东部储能逐年配置, 颜色 = 资产回收缺口 |
| K05 | 差值矩阵 | 资产级NPV(对比方法 − 本文) |

代码包的 `map_data/` 仅含用于预览的 ECharts 简化底图。投稿地图使用的天地图标准地图文件没有随代码分发；需另行取得并保存为 `map_data/中国_省.geojson`，再重绘地图。来源、审图号及取得方法见英文说明的 Data。

## 保存结果的运行层检查（demo）

1. 按上表取得并解压数据，将要检查的 `simulation_output/` 或对应 `cmp_*/` 目录复制到代码根目录，须包含 `checkpoint/ckpt_latest.mat`。保留 `archive_results/` 原始副本。
2. 在 MATLAB 中进入代码根目录，运行 `demo_quick_check`。
3. 程序依次检查依赖，固定本文方法已实现的15年建设方案并重跑逐年8760 h运行层，再由保存结果重绘正文仿真图。预期命令行显示“原累计NPV 701.8亿 | 运行层重跑 701.8亿”（单位亿元），图片输出到 `simulation_output/paper_figs/`。这是预期值，本次归档整理没有执行 demo 验证。

已有 `oos/replay/` 完成结果会被直接复用；要进行一次新的运行层检查，请先将旧 replay 输出移到其他归档目录。NPV 不一致仅打印提示，并非自动判定测试失败。检查 S4 可运行 `demo_quick_check('S4_MRP')`；其他方案使用上表的当前代码标识，对照论文表2的 NPV。demo 不重新生成投资决策；完整规划使用 `main_15year_simulation` 或相应对比入口。

## 作者与通讯

Yuqian Liu¹†、Guojian Sun²†、Peng Sun¹*、Mao Yang¹、Zhe Chen³。

¹ Key Laboratory of Modern Power System Simulation and Control & Renewable Energy Technology, Ministry of Education (Northeast Electric Power University), Jilin 132012, China

² Jiangxi University of Finance and Economics, Nanchang 330013, China

³ Aalborg University

† Yuqian Liu 与 Guojian Sun 贡献相同。通讯作者：Peng Sun，sunpeng@neepu.edu.cn。引用元数据见 `CITATION.cff`。
