function W = import_ninja_weather(rescale)
%% 读取 weather/raw/ 下的 Renewables.ninja 逐时出力文件, 生成样本外检验用的真实气象年 weather/weather_hist.mat
%  import_ninja_weather          % 默认按模型基准容量因子(P.CF_wind_west / P.CF_pv_west)对各枢纽整体等比缩放:
%                                 保留真实的逐时、季节与年际波动, 多年平均水平与模型一致, 使检验只反映气象波动本身
%  import_ninja_weather(false)   % 不缩放, 直接使用 Renewables.ninja 的容量因子
%  处理: UTC转北京时间(+8 h, 年内循环平移); 闰年删去2月29日; 风电截断于0.85、光伏截断于0.90(与运行层一致)
%  只保留四个枢纽、风光两类文件齐全的年份
if nargin < 1 || isempty(rescale); rescale = true; end
[root, pkg] = robustness_root();
rd = fullfile(pkg, 'weather', 'raw');
old = cd(root); P = init_parameters(); cd(old);
S = ninja_sites(); NI = numel(S); H = 8760;
d = [dir(fullfile(rd, 'wind_*.csv')); dir(fullfile(rd, 'pv_*.csv'))];
yrs = [];
for k = 1:numel(d)
    tk = regexp(d(k).name, '(\d{4})\.csv$', 'tokens', 'once');
    if ~isempty(tk); yrs(end+1) = str2double(tk{1}); end %#ok<AGROW>
end
yrs = unique(yrs(isfinite(yrs)));
W = struct('years', [], 'cf_wind', {{}}, 'cf_pv', {{}}, 'sites', {{S.name}}, 'raw_mean_wind', [], 'raw_mean_pv', [], ...
           'scale_wind', ones(1, NI), 'scale_pv', ones(1, NI), 'rescaled', rescale);
for y = yrs
    cw = nan(H, NI); cp = nan(H, NI); ok = true;
    for i = 1:NI
        fw = fullfile(rd, sprintf('wind_%s_%d.csv', S(i).key, y));
        fp = fullfile(rd, sprintf('pv_%s_%d.csv', S(i).key, y));
        if exist(fw, 'file') ~= 2 || exist(fp, 'file') ~= 2; ok = false; break; end
        cw(:, i) = to_local_(read_ninja_(fw), y);
        cp(:, i) = to_local_(read_ninja_(fp), y);
    end
    if ~ok; fprintf('[气象] %d 年文件不全, 跳过\n', y); continue; end
    W.years(end+1) = y; W.cf_wind{end+1} = cw; W.cf_pv{end+1} = cp;
end
if isempty(W.years); error('weather/raw/ 中没有齐全的年份, 请先下载'); end
mw = mean(cat(1, W.cf_wind{:}), 1, 'omitnan'); mp = mean(cat(1, W.cf_pv{:}), 1, 'omitnan');
W.raw_mean_wind = mw; W.raw_mean_pv = mp;
if rescale
    W.scale_wind = P.CF_wind_west(:)' ./ max(mw, eps);
    W.scale_pv   = P.CF_pv_west(:)'   ./ max(mp, eps);
end
for j = 1:numel(W.years)
    W.cf_wind{j} = max(0, min(0.85, W.cf_wind{j} .* W.scale_wind));
    W.cf_pv{j}   = max(0, min(0.90, W.cf_pv{j}   .* W.scale_pv));
    W.cf_wind{j}(~isfinite(W.cf_wind{j})) = 0; W.cf_pv{j}(~isfinite(W.cf_pv{j})) = 0;
end
save(fullfile(pkg, 'weather', 'weather_hist.mat'), 'W');
fprintf('[气象] 已生成 weather_hist.mat: %d-%d 共%d年\n', min(W.years), max(W.years), numel(W.years));
for i = 1:NI
    fprintf('  %-14s 原始年均容量因子 风电 %.3f 光伏 %.3f | 缩放系数 风电 %.2f 光伏 %.2f\n', S(i).name, mw(i), mp(i), W.scale_wind(i), W.scale_pv(i));
end
end

function v = read_ninja_(fn)
%% 解析 Renewables.ninja CSV(以#开头的说明行 + 表头 time,[local_time,]electricity); 返回逐时序列(UTC)
L = splitlines(fileread(fn)); L = L(~cellfun(@isempty, strtrim(L)));
L = L(~startsWith(strtrim(L), '#'));
hd = strtrim(split(L{1}, ','));
c = find(strcmpi(hd, 'electricity'), 1);
if isempty(c); c = find(strcmpi(hd, 'cf'), 1); end
if isempty(c); c = numel(hd); end
v = nan(numel(L) - 1, 1);
for k = 2:numel(L)
    p = split(L{k}, ',');
    if numel(p) >= c; v(k-1) = str2double(p{c}); end
end
v(~isfinite(v)) = 0;
if ~any(numel(v) == [8760 8784]); error('%s 行数为 %d, 应为 8760 或 8784(整年逐时)', fn, numel(v)); end
end

function x = to_local_(v, y)
%% UTC → 北京时间(UTC+8, 年内循环平移), 闰年删去2月29日, 返回8760×1
x = circshift(v(:), 8);
if numel(x) == 8784
    d0 = datenum(y, 2, 29) - datenum(y, 1, 1);           % 2月29日之前的天数
    x(d0*24 + (1:24)) = [];
end
end
