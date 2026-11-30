function run_sensitivity(params, schemes)
%
%
[root, pkg] = sens_root();
addpath(pkg);
addpath(root, fullfile(root, 'data_loader'), fullfile(root, 'output_module'), fullfile(root, 'utils'));
sens_install(root, pkg);
fprintf('[敏感性] 工程目录: %s\n', root);
SP = sens_params('expost');
if nargin < 1 || isempty(params); params = fieldnames(SP)'; end
if ischar(params); params = {params}; end
C = comparison_cases();
if nargin < 2 || isempty(schemes); schemes = [{'Proposed'}, fieldnames(C)']; end
if ischar(schemes); schemes = {schemes}; end
old = cd(root); P0 = init_parameters(); cd(old);
sd = fullfile(root, 'sens_expost'); if ~exist(sd, 'dir'); mkdir(sd); end

for is = 1:numel(schemes)
    s = schemes{is};
    if strcmp(s, 'Proposed'); d = fullfile(root, 'simulation_output'); else; d = fullfile(root, ['cmp_' s]); end
    ck = fullfile(d, 'checkpoint', 'ckpt_latest.mat');
    if exist(ck, 'file') ~= 2; fprintf('[敏感性] %s 缺少检查点 %s, 跳过\n', s, ck); continue; end
    t = load(ck, 'results_yearly'); RY = t.results_yearly; if ~iscell(RY); RY = num2cell(RY); end
    ny = nnz(~cellfun(@isempty, RY));
    if ny < P0.N_year; fprintf('[敏感性] %s 检查点只有%d年(需%d年), 跳过\n', s, ny, P0.N_year); continue; end
    Pb = P0;
    if ~strcmp(s, 'Proposed'); f = fieldnames(C.(s)); for k = 1:numel(f); Pb.(f{k}) = C.(s).(f{k}); end; end
    od = fullfile(sd, ['base_' s]);
    if evaluate_(RY, Pb, od)
        n0 = read_npv_(fullfile(d, 'summary.csv')); n1 = read_npv_(fullfile(od, 'summary.csv'));
        flag = ''; if abs(n1 - n0) > 0.5; flag = '  <-- 与原结果不一致, 请检查'; end
        fprintf('[敏感性] %-18s 基准复算: 原累计NPV %.1f亿, 复算 %.1f亿%s\n', s, n0, n1, flag);
    end
    for ip = 1:numel(params)
        p = params{ip};
        if ~isfield(SP, p); error('sens:param', '未知参数: %s (可选: %s)', p, strjoin(fieldnames(SP)', ', ')); end
        for il = 1:numel(SP.(p).levels)
            lev = SP.(p).levels(il);
            P = Pb; ov = sens_override(p, lev, P0); f = fieldnames(ov);
            for k = 1:numel(f); P.(f{k}) = ov.(f{k}); end
            od = fullfile(sd, sens_tag(p, lev, s));
            if evaluate_(RY, P, od)
                fprintf('[敏感性] %-18s %-8s 累计NPV %.1f亿\n', s, sens_tag(p, lev, ''), read_npv_(fullfile(od, 'summary.csv')));
            end
        end
    end
end
collect_sensitivity(root, 'expost');
try
    plot_sensitivity_figure(root, true, 'expost');
catch ME
    fprintf('[敏感性] 绘图跳过: %s\n', ME.message);
end
end

% ─────────────────────────────────────────────────────────────────────────
function ok = evaluate_(RY, P, od)
ok = false;
if ~exist(od, 'dir'); mkdir(od); end
P.out_dir = od;
try
    evalc('write_summary_csv(RY, P);');
    Pev = P; Pev.value_model = 'full';
    evalc('compute_asset_attribution(RY, Pev);');
    ok = true;
catch ME
    fprintf('[敏感性] 复算失败(%s): %s\n', od, ME.message);
end
end

function v = read_npv_(f)
v = NaN; if exist(f, 'file') ~= 2; return; end
S = readmatrix(f, 'NumHeaderLines', 1); if ~isempty(S); v = S(end, 13); end
end
