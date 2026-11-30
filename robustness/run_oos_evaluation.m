function T = run_oos_evaluation(mode, schemes, varargin)
%% 样本外检验: 固定各方案已实现的15年建设方案, 只重跑8760 h运行层并重新核算现金流(不重新规划)
%  run_oos_evaluation('replay')      % 第一步校验: 各方案用自身情景与原随机种子重跑运行层, 应复现原累计NPV
%  run_oos_evaluation('synthetic')   % 合成样本: 30组风光、电价与运行扰动实现 × 逐年需求增速偏差(σ=15%)
%  run_oos_evaluation('weather')     % 真实历史气象年: 需先运行 import_ninja_weather 生成 weather/weather_hist.mat
%  run_oos_evaluation('synthetic', {'Proposed','CP_conventional','S4_MRP','S2_PO_VFS_FBR'}, 'n', 30, 'sigma', 0.15)
%
%  方案名: 'Proposed'(simulation_output/) 或对比组名(cmp_<组名>/), 如 S1_AHGF、S2_PO_VFS_FBR、
%          S3_AFZ_VFS_SHAP、S4_MRP、S5_WM、CP_conventional
%  各方案使用同一组样本(共同随机数): 合成与气象模式的情景集统一取参照方案(默认 Proposed), 需求偏差逐样本相同,
%  因此可以逐样本配对比较
%  选项: 'n' 样本数(默认30) | 'sigma' 需求增速相对偏差标准差(默认0.15, 截断于±2σ) | 'ref' 情景参照方案
%        'workers' 并行进程数(默认0即串行; 设为正整数才启用并行) | 'weather' 气象文件
%  输出: oos/<mode>/<方案>/s<编号>/summary.csv、asset_recovery.csv
%        oos/<mode>/oos_results.csv(逐样本) 与 oos_stats.csv(分布统计与配对胜率)
%  已完成的样本自动跳过, 中断后再次运行即续算
[root, pkg] = robustness_root();
sub = {'', 'data_loader', 'AEMF', 'VAIC', 'DACS', 'benders', 'output_module', 'utils'};
for k = 1:numel(sub); addpath(fullfile(root, sub{k})); end
addpath(pkg);
if nargin < 1 || isempty(mode); mode = 'synthetic'; end
mode = lower(mode);
if ~any(strcmp(mode, {'replay', 'synthetic', 'weather'})); error('robustness:mode', '未知模式: %s (replay / synthetic / weather)', mode); end
if nargin < 2 || isempty(schemes); schemes = {'Proposed', 'CP_conventional', 'S4_MRP', 'S2_PO_VFS_FBR'}; end
if ischar(schemes); schemes = {schemes}; end
opt = struct('n', 30, 'sigma', 0.15, 'ref', 'Proposed', 'workers', 0, ...
             'weather', fullfile(pkg, 'weather', 'weather_hist.mat'));
for k = 1:2:numel(varargin); opt.(lower(varargin{k})) = varargin{k+1}; end

old = cd(root); P0 = init_parameters(); cd(old);
C = all_cases_(root);
NY = P0.N_year;
od0 = fullfile(root, 'oos', mode); if ~exist(od0, 'dir'); mkdir(od0); end
% 设定签名: 更改样本数、扰动强度、参照方案或气象文件后, 旧缓存不再适用
sig = struct('mode', mode, 'n', opt.n, 'sigma', opt.sigma, 'ref', opt.ref, 'weather', '');
if strcmp(mode, 'weather') && exist(opt.weather, 'file') == 2
    dw = dir(opt.weather); sig.weather = sprintf('%s|%d|%s', dw.name, dw.bytes, datestr(dw.datenum, 30));
end
sf = fullfile(od0, 'oos_settings.mat');
if exist(sf, 'file') == 2
    t0_ = load(sf, 'sig');
    if ~isequal(t0_.sig, sig)
        error('robustness:cache', ['%s 中的已有结果由不同设定生成(样本数/扰动强度/参照方案/气象文件)。\n' ...
              '请删除或改名该文件夹后重新运行。 Existing results in %s were produced with different settings; ' ...
              'delete or rename the folder and run again.'], od0, od0);
    end
else
    save(sf, 'sig');
end

% ── 样本定义(各方案共用) ──────────────────────────────────────────────
switch mode
    case 'replay'
        K = 1;
    case 'synthetic'
        K = opt.n;
    case 'weather'
        if exist(opt.weather, 'file') ~= 2
            error('robustness:weather', '未找到 %s, 请先运行 import_ninja_weather', opt.weather);
        end
        tw = load(opt.weather, 'W'); W = tw.W; K = numel(W.years);
end
g = []; evalc('g = load_growth_forecast(P0);');
Mult = ones(NY, K);
if strcmp(mode, 'synthetic')
    for k = 1:K
        rs = RandStream('mt19937ar', 'Seed', 900000 + k);
        e = opt.sigma * randn(rs, NY, 1); e = max(-2*opt.sigma, min(2*opt.sigma, e));
        Mult(:, k) = cumprod((1 + g(:) .* (1 + e)) ./ (1 + g(:)));
    end
end
Wseq = cell(K, 1);
if strcmp(mode, 'weather')
    nW = numel(W.years);
    for k = 1:K
        Wseq{k} = cell(NY, 1);
        for y = 1:NY
            j = mod(k - 1 + y - 1, nW) + 1;                 % 第k个样本: 从第k个历史年起, 逐年循环
            Wseq{k}{y} = struct('cf_wind', W.cf_wind{j}, 'cf_pv', W.cf_pv{j});
        end
    end
    fprintf('[样本外] 真实气象年 %d-%d 共%d年, 每个样本为15个连续循环的历史年\n', min(W.years), max(W.years), nW);
end
Sref = {};
if ~strcmp(mode, 'replay')
    dref = case_dir_(root, opt.ref);
    Pref = case_P_(P0, C, opt.ref);
    tr = load(fullfile(dref, 'checkpoint', 'ckpt_latest.mat'), 'results_yearly', 'hist_data');
    Sref = case_scen_(dref, Pref, tr.hist_data, cellify_(tr.results_yearly));
    clear tr
end

% ── 并行设置 ───────────────────────────────────────────────────────────
nw = 0;
has_par = ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox');
if has_par && ~isempty(opt.workers) && opt.workers > 0
    try
        pool = gcp('nocreate');
        if isempty(pool)
            pool = parpool(opt.workers);
        end
        nw = pool.NumWorkers;
        pth = [cellfun(@(x) fullfile(root, x), sub, 'UniformOutput', false), {pkg}];
        wait(parfevalOnAll(pool, @addpath, 0, pth{:}));             % 并行进程同步工程路径
    catch ME
        fprintf('[样本外] 并行池启动失败, 改为串行: %s\n', ME.message); nw = 0;
    end
end
fprintf('[样本外] 模式 %s | 方案 %s | 样本 %d | 并行进程 %d\n', mode, strjoin(schemes, ', '), K, nw);

% ── 逐方案评估 ─────────────────────────────────────────────────────────
rows = struct('scheme', {}, 'k', {}, 'npv', {}, 'inv', {}, 'eff', {}, 'irr', {}, 'gap', {});
for is = 1:numel(schemes)
    s = schemes{is}; d = case_dir_(root, s);
    ck = fullfile(d, 'checkpoint', 'ckpt_latest.mat');
    if exist(ck, 'file') ~= 2; fprintf('[样本外] %s 缺少检查点 %s, 跳过\n', s, ck); continue; end
    Pc = case_P_(P0, C, s);
    t = load(ck, 'results_yearly', 'hist_data'); RY = cellify_(t.results_yearly);
    if nnz(~cellfun(@isempty, RY)) < NY; fprintf('[样本外] %s 未完成15年, 跳过\n', s); continue; end
    if strcmp(mode, 'replay'); Ss = case_scen_(d, Pc, t.hist_data, RY); else; Ss = Sref; end
    clear t
    odS = fullfile(od0, s);
    res = cell(K, 1); t0 = tic;
    if nw > 0
        parfor (kk = 1:K, nw)
            res{kk} = eval_sample_(RY, Pc, Ss, mode, kk, Mult(:, kk), Wseq{kk}, fullfile(odS, sprintf('s%03d', kk)));
        end
    else                                                            % 默认串行
        for ks = 1:K
            t1 = tic;
            res{ks} = eval_sample_(RY, Pc, Ss, mode, ks, Mult(:, ks), Wseq{ks}, fullfile(odS, sprintf('s%03d', ks)));
            fprintf('  [样本外] %s 样本 %d/%d 完成, 累计NPV %.1f亿, 用时 %.1f 分钟\n', s, ks, K, res{ks}.npv, toc(t1) / 60);
        end
    end
    fprintf('[样本外] %-18s %d个样本完成, 用时 %.1f 分钟\n', s, K, toc(t0) / 60);
    for k = 1:K
        m = res{k};
        rows(end+1) = struct('scheme', s, 'k', k, 'npv', m.npv, 'inv', m.inv, 'eff', m.eff, 'irr', m.irr, 'gap', m.gap); %#ok<AGROW>
    end
    if strcmp(mode, 'replay')
        m0 = metrics_(d, Pc.r_min);
        flag = ''; if abs(m0.npv - res{1}.npv) > 0.5; flag = '  <-- 不一致, 请把本行与 run_log 发回检查'; end
        fprintf('[样本外] %-18s 原累计NPV %.1f亿 | 运行层重跑 %.1f亿%s\n', s, m0.npv, res{1}.npv, flag);
    end
end
T = rows;
if isempty(rows); fprintf('[样本外] 无可用结果\n'); return; end
write_results_(od0, rows, schemes);
end

% ═════════════════════════════ 单个样本 ═════════════════════════════
function m = eval_sample_(RY, Pc, Ss, mode, k, mult, Wk, od)
m = metrics_(od, Pc.r_min);
if isfinite(m.npv); return; end                                  % 已完成
if ~exist(od, 'dir'); mkdir(od); end
NY = Pc.N_year; RYo = RY;
eps0 = 0.05; if isfield(Pc, 'sinkhorn_eps0'); eps0 = Pc.sinkhorn_eps0; end
for y = 1:NY
    R = RY{y}; Py = Pc;
    rt_prev = zeros(Pc.N_west, Pc.N_east);                       % 已锁定路由自次年起生效(与主程序一致)
    if y > 1 && isfield(RY{y-1}.state, 'rt_cum'); rt_prev = RY{y-1}.state.rt_cum; end
    Py.comm_delay = route_delay_apply(Pc, rt_prev);
    Py.sinkhorn_eps = eps0 * (0.35 + 0.65 * exp(-0.18 * (y - 1)));
    Py.task_ratio = task_ratio_at(y, Pc);
    Py.quiet_actual = true;
    if strcmp(mode, 'synthetic'); Py.act_seed_offset = k; end
    if ~isempty(Wk); Py.act_weather = Wk{y}; end
    dem = R.demand_y * mult(y);
    R.actual = twin_(R.state, struct('scenarios', Ss{y}), Py, dem, y, R.ben_info.SKU);
    R.demand_y = dem;
    RYo{y} = R;
end
Pe = Pc; Pe.out_dir = od;
evalc('write_summary_csv(RYo, Pe);');
Pev = Pe; Pev.value_model = 'full';                              % 与主程序一致: 期末评价统一按全口径价值
evalc('compute_asset_attribution(RYo, Pev);');
m = metrics_(od, Pc.r_min);
end

function act = twin_(st, A, P, dem, y, SKU)
act = [];
evalc('act = simulate_actual_operation(st, A, P, dem, y, SKU);');
end

% ═════════════════════════════ 情景重建 ═════════════════════════════
function S = case_scen_(d, P, hist, RY)
%% 逐年重建该方案主程序当年使用的代表性情景集(历史集截至上一年 + 当年同一随机种子), 结果缓存
cf = fullfile(d, 'checkpoint', 'oos_scenarios.mat');
if exist(cf, 'file') == 2
    t = load(cf, 'S'); S = t.S;
    if numel(S) == P.N_year; return; end
end
NY = P.N_year; H = P.N_hour_year; n0 = 3;
if isfield(hist, 'n_init_year'); n0 = hist.n_init_year; end
sd0 = 20260101; if isfield(P, 'seed'); sd0 = P.seed; end
S = cell(NY, 1); prev = struct();
fprintf('[样本外] 重建逐年情景集: %s\n', d);
for y = 1:NY
    ny = n0 + y - 1; r = 1:ny*H;
    h = hist;
    h.cf_wind = hist.cf_wind(r, :); h.cf_pv = hist.cf_pv(r, :); h.price = hist.price(r, :);
    if isfield(hist, 'cf_renew'); h.cf_renew = hist.cf_renew(r, :); end
    h.demand_yearly = hist.demand_yearly(1:ny);
    if y == 1 && isfield(h, 'eps1_init'); h = rmfield(h, 'eps1_init'); end
    rng(sd0 + 1000*y, 'twister');                                % 与主程序该年开始时的随机种子一致
    A = aemf_(h, y, P, prev);
    S{y} = A.scenarios;
    A.last_gap = RY{y}.ben_info.final_gap; A.last_n_cuts = RY{y}.ben_info.n_iter;
    prev = A;
end
save(cf, 'S');
end

function A = aemf_(h, y, P, prev)
A = [];
evalc('A = update_AEMF(h, y, P, prev);');
end

% ═════════════════════════════ 工具 ═════════════════════════════
function C = all_cases_(root)
C = comparison_cases();
if exist('benchmark_cases', 'file') == 2
    A = benchmark_cases(); f = fieldnames(A);
    for k = 1:numel(f); C.(f{k}) = A.(f{k}); end
end
end

function d = case_dir_(root, s)
if strcmp(s, 'Proposed'); d = fullfile(root, 'simulation_output'); else; d = fullfile(root, ['cmp_' s]); end
end

function P = case_P_(P0, C, s)
P = P0;
if ~strcmp(s, 'Proposed')
    if ~isfield(C, s); error('robustness:case', '未知方案: %s', s); end
    f = fieldnames(C.(s)); for k = 1:numel(f); P.(f{k}) = C.(s).(f{k}); end
end
cd_ = []; evalc('cd_ = load_comm_delay_matrix(P);');
P.comm_delay = cd_; P.comm_delay_base = cd_;
P.quiet_actual = true;
if ~isfield(P, 'r_min'); P.r_min = 0.08; end
end

function RY = cellify_(RY)
if ~iscell(RY); RY = num2cell(RY); end
end

function m = metrics_(d, r)
%% 期末指标, 口径与 sensitivity_v8/collect_sensitivity 一致(资产回收缺口含通信路由)
m = struct('npv', NaN, 'inv', NaN, 'eff', NaN, 'irr', NaN, 'gap', NaN);
f = fullfile(d, 'summary.csv');
if exist(f, 'file') ~= 2 || exist(fullfile(d, 'asset_recovery.csv'), 'file') ~= 2; return; end
S = readmatrix(f, 'NumHeaderLines', 1); if isempty(S); return; end
m.npv = S(end, 13); m.inv = sum(S(:, 7), 'omitnan'); m.eff = m.npv / max(m.inv, eps); m.irr = 100 * S(end, 15);
CF = read_cf_(fullfile(d, 'asset_recovery.csv'));
if ~isempty(CF)
    disc = (1 + r) .^ -(1:size(CF, 1))';
    m.gap = -sum(min(0, sum(CF .* disc, 1, 'omitnan')));
end
end

function CF = read_cf_(fn)
CF = zeros(0, 7); C = {};
try; C = readcell(fn, 'Delimiter', ',', 'Encoding', 'UTF-8'); catch; try; C = readcell(fn, 'Delimiter', ','); catch; end; end
for i = 2:size(C, 1)
    x = C{i, 1};
    if isa(x, 'missing'); continue; end
    s = strtrim(char(string(x)));
    if startsWith(s, 'Y')
        y = str2double(regexprep(s, '[^0-9]', ''));
        if isfinite(y) && y >= 1
            v = nan(1, 7);
            for c = 2:min(8, size(C, 2))
                z = C{i, c};
                if isnumeric(z); v(c-1) = double(z); elseif ~isa(z, 'missing'); v(c-1) = str2double(string(z)); end
            end
            CF(y, :) = v;
        end
    end
end
end

function write_results_(od0, rows, schemes)
fid = fopen(fullfile(od0, 'oos_results.csv'), 'w', 'n', 'UTF-8');
fprintf(fid, 'scheme,sample,cum_npv_1e8CNY,cum_investment_1e8CNY,capital_efficiency,irr_pct,asset_recovery_gap_1e8CNY\n');
for i = 1:numel(rows)
    r = rows(i);
    fprintf(fid, '%s,%d,%.2f,%.2f,%.4f,%.2f,%.2f\n', r.scheme, r.k, r.npv, r.inv, r.eff, r.irr, r.gap);
end
fclose(fid);
% 分布统计与配对比较(以 Proposed 为基准, 同一样本配对)
sc = schemes(ismember(schemes, unique({rows.scheme}, 'stable')));
iP = strcmp({rows.scheme}, 'Proposed'); vP = [rows(iP).npv]; kP = [rows(iP).k];
fid = fopen(fullfile(od0, 'oos_stats.csv'), 'w', 'n', 'UTF-8');
fprintf(fid, ['scheme,n,mean_npv,std_npv,p5_npv,p50_npv,p95_npv,mean_worst10pct_npv,mean_gap,' ...
              'proposed_win_rate_pct,mean_paired_lead_pct,min_paired_lead_pct\n']);
fprintf('\n[样本外汇总] 累计NPV(亿元)\n  %-18s %5s %8s %8s %8s %8s %8s %9s %9s\n', '方案', 'n', '均值', '标准差', 'P5', 'P95', '最差10%', '本文胜率', '平均领先');
for i = 1:numel(sc)
    s = sc{i}; ii = strcmp({rows.scheme}, s); v = [rows(ii).npv]; kk = [rows(ii).k]; gp = [rows(ii).gap];
    ok = isfinite(v); v = v(ok); kk = kk(ok);
    if isempty(v); continue; end
    vs = sort(v); nw10 = max(1, round(0.1 * numel(vs)));
    q = quantile(v, [0.05 0.5 0.95]);
    win = NaN; lead = NaN; lmin = NaN;
    if ~strcmp(s, 'Proposed') && ~isempty(vP)
        [~, a, b] = intersect(kP, kk);
        if ~isempty(a)
            d = vP(a) - v(b); win = 100 * mean(d > 0);
            rel = 100 * d ./ abs(v(b)); lead = mean(rel); lmin = min(rel);
        end
    end
    fprintf(fid, '%s,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.1f,%.2f,%.2f\n', s, numel(v), mean(v), std(v), q(1), q(2), q(3), ...
            mean(vs(1:nw10)), mean(gp(isfinite(gp))), win, lead, lmin);
    fprintf('  %-18s %5d %8.1f %8.1f %8.1f %8.1f %8.1f %8.1f%% %8.1f%%\n', s, numel(v), mean(v), std(v), q(1), q(3), mean(vs(1:nw10)), win, lead);
end
fclose(fid);
fprintf('  明细: %s\n  统计: %s\n', fullfile(od0, 'oos_results.csv'), fullfile(od0, 'oos_stats.csv'));
end
