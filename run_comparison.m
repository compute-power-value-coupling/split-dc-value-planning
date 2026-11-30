function run_comparison(names__)
%% 单窗口依次运行对比组(本文方法使用 simulation_output 中已有的主程序结果)
%  run_comparison                          % 五组全部
%  run_comparison({'S1_AHGF'})    % 指定组
%  run_comparison({'CP_conventional'})   % 传统规划基准(robustness/benchmark_cases.m), 只在点名时运行
%  每组输出到 cmp_<组名>/ , 日志 cmp_<组名>/run_log.txt ; 中断后再次运行自动从检查点续跑
global CMP_CASE
C__ = comparison_cases(); all__ = fieldnames(C__)';
root__ = fileparts(mfilename('fullpath'));
if exist(fullfile(root__, 'robustness', 'benchmark_cases.m'), 'file') == 2
    addpath(fullfile(root__, 'robustness'));
    B__ = benchmark_cases(); fb__ = fieldnames(B__);
    for k__ = 1:numel(fb__); C__.(fb__{k__}) = B__.(fb__{k__}); end
end
if nargin < 1 || isempty(names__); names__ = all__; end
if ischar(names__); names__ = {names__}; end
for i__ = 1:numel(names__)
    n__ = names__{i__};
    if ~isfield(C__, n__); error('未知对比组: %s (可选: %s)', n__, strjoin(fieldnames(C__)', ', ')); end
    od__ = fullfile(root__, ['cmp_' n__]); if ~exist(od__,'dir'); mkdir(od__); end
    CMP_CASE = C__.(n__); CMP_CASE.out_dir = od__; CMP_CASE.resume = true;
    CMP_CASE.stop_after_year = []; CMP_CASE.show_figs = false;
    fprintf('\n════════ 对比组 %d/%d: %s ════════\n', i__, numel(names__), n__);
    diary(fullfile(od__, 'run_log.txt')); diary on;
    CMP_RUNNING = true; %#ok<NASGU>
    try
        run(fullfile(root__, 'main_15year_simulation.m'));
    catch ME__
        fprintf('[对比组 %s] 运行失败: %s\n', n__, ME__.message);
    end
    diary off; close all;
end
CMP_CASE = [];
compare_cases();
end
