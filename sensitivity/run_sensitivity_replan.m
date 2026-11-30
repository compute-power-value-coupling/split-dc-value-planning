function run_sensitivity_replan(params__, schemes__)
%
%
%
global CMP_CASE
[root__, pkg__] = sens_root();
addpath(pkg__);
addpath(root__, fullfile(root__, 'data_loader'), fullfile(root__, 'output_module'), fullfile(root__, 'utils'));
sens_install(root__, pkg__);
fprintf('[敏感性] 工程目录: %s\n', root__);
SP__ = sens_params('replan');
if nargin < 1 || isempty(params__); params__ = fieldnames(SP__)'; end
C__ = comparison_cases();
if nargin < 2 || isempty(schemes__); schemes__ = [{'Proposed'}, fieldnames(C__)']; end
if ischar(params__); params__ = {params__}; end
if ischar(schemes__); schemes__ = {schemes__}; end

old__ = cd(root__); P0__ = init_parameters(); cd(old__);

jobs__ = cell(0, 3);
for ip__ = 1:numel(params__)
    p__ = params__{ip__};
    if ~isfield(SP__, p__); error('未知参数: %s (可选: %s)', p__, strjoin(fieldnames(SP__)', ', ')); end
    for il__ = 1:numel(SP__.(p__).levels)
        for is__ = 1:numel(schemes__)
            jobs__(end+1, :) = {p__, SP__.(p__).levels(il__), schemes__{is__}}; %#ok<AGROW>
        end
    end
end
nj__ = size(jobs__, 1);
sd__ = fullfile(root__, 'sens_replan'); if ~exist(sd__, 'dir'); mkdir(sd__); end
fprintf('\n[敏感性] 共 %d 个组合(参数 %s; 方案 %s)\n', nj__, strjoin(params__, ','), strjoin(schemes__, ','));

for j__ = 1:nj__
    p__ = jobs__{j__, 1}; lev__ = jobs__{j__, 2}; s__ = jobs__{j__, 3};
    tag__ = sens_tag(p__, lev__, s__);
    od__ = fullfile(sd__, tag__);
    if exist(fullfile(od__, 'summary.csv'), 'file') && exist(fullfile(od__, 'asset_recovery.csv'), 'file')
        fprintf('[敏感性 %d/%d] %s 已完成, 跳过\n', j__, nj__, tag__); continue;
    end
    if ~exist(od__, 'dir'); mkdir(od__); end
    cfg__ = struct();
    if ~strcmp(s__, 'Proposed')
        if ~isfield(C__, s__); error('未知方案: %s', s__); end
        cfg__ = C__.(s__);
    end
    ov__ = sens_override(p__, lev__, P0__);
    fo__ = fieldnames(ov__);
    for k__ = 1:numel(fo__); cfg__.(fo__{k__}) = ov__.(fo__{k__}); end
    cfg__.out_dir = od__; cfg__.resume = true; cfg__.stop_after_year = []; cfg__.show_figs = false;
    CMP_CASE = cfg__;
    fprintf('\n════════ 敏感性 %d/%d: %s ════════\n', j__, nj__, tag__);
    diary(fullfile(od__, 'run_log.txt')); diary on;
    CMP_RUNNING = true; %#ok<NASGU>
    try
        run(fullfile(root__, 'main_15year_simulation.m'));
    catch ME__
        fprintf('[敏感性 %s] 运行失败: %s\n', tag__, ME__.message);
    end
    diary off; close all;
    CMP_CASE = [];
end
CMP_CASE = [];
collect_sensitivity(root__, 'replan');
try
    plot_sensitivity_figure(root__, true, 'replan');
catch ME__
    fprintf('[敏感性] 绘图跳过: %s\n', ME__.message);
end
end
