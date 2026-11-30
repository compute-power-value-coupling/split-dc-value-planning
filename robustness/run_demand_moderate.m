function run_demand_moderate(schemes, level)
%% 中速需求增长轨迹(需重新规划): 年需求增速设为基准值的80%, 与国际能源署基准情景一致
%  run_demand_moderate                                             % 本文方法 + 传统规划基准CP + S4, 共3次15年仿真
%  run_demand_moderate({'Proposed','CP_conventional'})             % 指定方案
%  run_demand_moderate([], 0.8)                                    % 指定缩放系数
%  输出: sens_replan/demand_0p80_<方案>/ (与 sensitivity/run_sensitivity_replan 同一目录规则), 中断后再次运行即续跑
global CMP_CASE
if nargin < 1 || isempty(schemes); schemes = {'Proposed', 'CP_conventional', 'S4_MRP'}; end
if ischar(schemes); schemes = {schemes}; end
if nargin < 2 || isempty(level); level = 0.8; end
[root__, pkg__] = robustness_root();
addpath(root__, pkg__);
C__ = comparison_cases(); A__ = benchmark_cases(); fa__ = fieldnames(A__);
for k__ = 1:numel(fa__); C__.(fa__{k__}) = A__.(fa__{k__}); end
sd__ = fullfile(root__, 'sens_replan'); if ~exist(sd__, 'dir'); mkdir(sd__); end
for j__ = 1:numel(schemes)
    s__ = schemes{j__};
    tag__ = sprintf('demand_%s_%s', strrep(sprintf('%.2f', level), '.', 'p'), s__);
    od__ = fullfile(sd__, tag__);
    if exist(fullfile(od__, 'summary.csv'), 'file') && exist(fullfile(od__, 'asset_recovery.csv'), 'file')
        fprintf('[中速需求 %d/%d] %s 已完成, 跳过\n', j__, numel(schemes), tag__); continue;
    end
    if ~exist(od__, 'dir'); mkdir(od__); end
    cfg__ = struct();
    if ~strcmp(s__, 'Proposed')
        if ~isfield(C__, s__); error('未知方案: %s', s__); end
        cfg__ = C__.(s__);
    end
    cfg__.growth_scale = level;
    cfg__.out_dir = od__; cfg__.resume = true; cfg__.stop_after_year = []; cfg__.show_figs = false;
    CMP_CASE = cfg__;
    fprintf('\n════════ 中速需求 %d/%d: %s ════════\n', j__, numel(schemes), tag__);
    diary(fullfile(od__, 'run_log.txt')); diary on;
    CMP_RUNNING = true; %#ok<NASGU>
    try
        run(fullfile(root__, 'main_15year_simulation.m'));
    catch ME__
        fprintf('[中速需求 %s] 运行失败: %s\n', tag__, ME__.message);
    end
    diary off; close all;
    CMP_CASE = [];
end
CMP_CASE = [];
summarize_(sd__, schemes, level);
end

function summarize_(sd, schemes, level)
fprintf('\n[中速需求汇总] 增速系数 ×%.2f\n', level);
v0 = NaN;
for j = 1:numel(schemes)
    f = fullfile(sd, sprintf('demand_%s_%s', strrep(sprintf('%.2f', level), '.', 'p'), schemes{j}), 'summary.csv');
    if exist(f, 'file') ~= 2; fprintf('  %-18s 未完成\n', schemes{j}); continue; end
    S = readmatrix(f, 'NumHeaderLines', 1); v = S(end, 13); inv = sum(S(:, 7), 'omitnan');
    if strcmp(schemes{j}, 'Proposed'); v0 = v; end
    rel = NaN; if isfinite(v0) && ~strcmp(schemes{j}, 'Proposed'); rel = 100 * (v0 - v) / abs(v); end
    fprintf('  %-18s 累计NPV %8.1f亿 | 累计投资 %8.1f亿 | 本文领先 %6.1f%%\n', schemes{j}, v, inv, rel);
end
end
