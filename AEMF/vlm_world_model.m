function wm = vlm_world_model(A, V, results_yearly, P, year, growth_forecast)
%
NA = numel(A.assets);
wm = struct('active',false,'adj',zeros(NA,1),'mv_fwd',zeros(NA,1),'mv_frz',zeros(NA,1), ...
            'rho_hat',zeros(NA,1),'m_fore',[],'year',year,'coef',[], ...
            'rank_fwd',[],'rank_frz',[]);
H = 5;      if isfield(P,'wm_horizon'); H = P.wm_horizon; end
lam_r = 1;  if isfield(P,'wm_ridge');   lam_r = P.wm_ridge; end
dKf = 0.10; if isfield(P,'wm_action_frac'); dKf = P.wm_action_frac; end
Yr = min(year, size(A.REV,1));
if Yr < 3; return; end

D = zeros(Yr,1); eta = zeros(Yr,1); mix = zeros(Yr,1);
for y = 1:Yr
    R = results_yearly{y};
    D(y) = max(1, max(sum(R.demand_y,1)));
    eta(y) = P.eta_token_Y1;
    if isfield(R,'ben_info') && isfield(R.ben_info,'SKU') && isfield(R.ben_info.SKU,'eta_token')
        eta(y) = R.ben_info.SKU.eta_token;
    end
    tr = task_ratio_at(y, P); mix(y) = tr(1) + tr(2);
end
c = A.c_unit(:)'; K = A.K(1:Yr,:); Lf = A.life(:)';
g = V.m(1:Yr,:) ./ max(c, 1e-9);
live = find(any(K > 1e-6, 1));
kbar = ones(1,NA);
for a = live
    rr = K(:,a) ./ D; kbar(a) = max(1e-6, mean(rr(rr > 0)));
end
cross_of = [2 1 2 2 1 2 2];

coef = zeros(NA,6); mu = zeros(NA,5); sd = ones(NA,5);
for a = live
    X = zeros(Yr,5);
    for y = 1:Yr; X(y,:) = feat(D(y), eta(y), mix(y), K(y,:), a, kbar, cross_of); end
    mu_ = mean(X,1); sd_ = std(X,0,1); sd_(sd_ < 1e-9) = 1;
    Xs = [ones(Yr,1), (X - mu_) ./ sd_];
    Rg = lam_r*eye(6); Rg(1,1) = 0;
    b = (Xs'*Xs + Rg) \ (Xs'*g(:,a));
    if b(5) > 0
        kp = [1 2 3 4 6];
        b2 = (Xs(:,kp)'*Xs(:,kp) + Rg(kp,kp)) \ (Xs(:,kp)'*g(:,a));
        b = zeros(6,1); b(kp) = b2;
    end
    coef(a,:) = b'; mu(a,:) = mu_; sd(a,:) = sd_;
end
M = struct('coef',coef,'mu',mu,'sd',sd,'c',c,'live',live,'kbar',kbar,'cross_of',cross_of);

Ntot = numel(growth_forecast);
Dp = zeros(H,1); ep = zeros(H,1); mp = zeros(H,1);
eg = (eta(Yr)/eta(Yr-2))^(1/2);
Dc = D(Yr); ec = eta(Yr);
for h = 1:H
    t = year + h;
    gr = growth_forecast(min(t, Ntot));
    Dc = Dc * (1 + gr);  ec = ec * max(1, 1 + (eg - 1) * 0.85^h);
    Dp(h) = Dc; ep(h) = ec;
    tr = task_ratio_at(min(t, P.N_year), P); mp(h) = tr(1) + tr(2);
end
beta = 1/(1+A.r);
crf = @(n) A.r*(1+A.r)^n/((1+A.r)^n-1);

mvf = zeros(NA,1); mvz = zeros(NA,1);
for b = live
    dK = dKf * K(Yr,b); if dK <= 0; continue; end
    for mode = 1:2
        dW = zeros(H,1);
        for h = 1:H
            if mode == 1
                Kb = K(Yr,:) * (Dp(h)/D(Yr)); Kb(7) = K(Yr,7);
                Dv = Dp(h); ev = ep(h); mx = mp(h);
            else
                Kb = K(Yr,:); Dv = D(Yr); ev = eta(Yr); mx = mix(Yr);
            end
            Ka = Kb; Ka(b) = Ka(b) + dK;
            dW(h) = sysval(Ka, Dv, ev, mx, M) - sysval(Kb, Dv, ev, mx, M);
        end
        tailw = sum(beta.^((H+1):Lf(b)));
        PV = sum(beta.^(1:H)' .* dW) + dW(H) * tailw;
        if mode == 1; mvf(b) = PV / dK; else; mvz(b) = PV / dK; end
    end
end
adj = zeros(NA,1); rho_hat = zeros(NA,1);
for b = live
    cap_ = 0.5 * c(b) * crf(Lf(b));
    adj(b) = max(-cap_, min(cap_, (mvf(b) - mvz(b)) * crf(Lf(b))));
    rho_hat(b) = mvf(b)/max(c(b),1e-9) - 1;
end
m_fore = zeros(H, NA);
for h = 1:H
    Kb = K(Yr,:) * (Dp(h)/D(Yr)); Kb(7) = K(Yr,7);
    for a = live
        m_fore(h,a) = predict(a, feat(Dp(h), ep(h), mp(h), Kb, a, kbar, cross_of), M) * c(a);
    end
end
[~, o1] = sort(rho_hat(live), 'descend');            rank_fwd = live(o1);
[~, o2] = sort(mvz(live)./max(c(live)',1e-9), 'descend'); rank_frz = live(o2);
wm.active = true; wm.adj = adj; wm.mv_fwd = mvf; wm.mv_frz = mvz; wm.rho_hat = rho_hat;
wm.m_fore = m_fore; wm.coef = coef; wm.rank_fwd = rank_fwd; wm.rank_frz = rank_frz;

names = {'训练','推理','绿电','西储','东储','HVDC','通信'};
fmt = @(rk, vals) strjoin(arrayfun(@(a) sprintf('%s%+.2f', names{a}, vals(a)), ...
                   rk(1:min(4,numel(rk))), 'Uni', 0), ' > ');
fprintf('  [VLM-WM] Y%d 前瞻学习力: %s\n', year, fmt(rank_fwd, rho_hat));
if ~isequal(rank_fwd(1:min(3,end)), rank_frz(1:min(3,end)))
    fprintf('  [VLM-WM] 前瞻与近视排序不同(近视: %s) → 前瞻修正生效\n', ...
        strjoin(names(rank_frz(1:min(3,end))), ' > '));
end
end

function x = feat(Dv, ev, mx, Kv, a, kbar, cross_of)
ca = cross_of(a);
x = [log(Dv), log(ev), mx, log(1 + Kv(a)/(Dv*kbar(a))), log(1 + Kv(ca)/(Dv*kbar(ca)))];
end

function gh = predict(a, x, M)
xs = (x - M.mu(a,:)) ./ M.sd(a,:);
gh = min(1.0, max(-0.5, M.coef(a,:) * [1, xs]'));
end

function W = sysval(Kv, Dv, ev, mx, M)
W = 0;
for a = M.live
    W = W + predict(a, feat(Dv, ev, mx, Kv, a, M.kbar, M.cross_of), M) * M.c(a) * Kv(a);
end
end
