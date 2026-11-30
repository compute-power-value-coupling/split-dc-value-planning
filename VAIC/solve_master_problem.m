%% =========================================================================
%  
%% =========================================================================
function [x_sol, LB] = solve_master_problem(P, AEMF, demand_y, state, cuts, year)

NI = P.N_west; NJ = P.N_east;

yalmip('clear');
z   = binvar(NI, 1);
W_T = sdpvar(NI, 1);
W_I = sdpvar(NJ, 1);
G   = sdpvar(NI, 1);
E_w = sdpvar(NI, 1);
E_e = sdpvar(NJ, 1);
dL  = sdpvar(NI, NJ);
theta = sdpvar(1, 1);
rt = []; rtc = zeros(NI, NJ);
if ~isfield(P,'enable_route_invest') || P.enable_route_invest
    rt = binvar(NI, NJ, 'full');
    if isfield(state,'rt_cum') && ~isempty(state.rt_cum); rtc = state.rt_cum; end
end

if numel(state.dL_cum) == NJ
    dL_cum_mat = zeros(NI, NJ);
elseif isequal(size(state.dL_cum), [NI, NJ])
    dL_cum_mat = state.dL_cum;
else
    dL_cum_mat = zeros(NI, NJ);
end

C_infer_eff = P.C_infer_fix * max(0.65, (1 - 0.05 * min(year-1, 8)));
hvdc_invest = sum(sum(P.C_trans_per_node .* (dL - dL_cum_mat)));
route_invest = 0;
if ~isempty(rt)
    route_invest = sum(sum(P.C_route_per_pair .* (rt - rtc)));
end
F1 = P.C_train_fix * sum(W_T) + P.C_renew_wind * 1000 * sum(G) * 0.5 + P.C_renew_pv * 1000 * sum(G) * 0.5 + P.C_stor * 1000 * sum(E_w) + C_infer_eff * sum(W_I) + P.C_stor * 1000 * sum(E_e) + hvdc_invest + route_invest;

F1_stor_w = P.C_stor * 1000 * sum(E_w);
F1_stor_e = P.C_stor * 1000 * sum(E_e);
F1_nonstor = F1 - F1_stor_w - F1_stor_e;
%   epsilon_w ∈ [F1_diff_lower/w_diff/W_T_max, F1_diff_upper/w_diff/W_T_min]
%   = [554/(0.94×5000), 2000/(0.94×260)] = [0.00012, 0.0082]
epsilon_w = 0.0010;
if isfield(AEMF,'w_density') && ~any(isnan(AEMF.w_density)) && length(AEMF.w_density) >= NI
    w_safe = max(0.1, AEMF.w_density(:));
else
    w_safe = ones(NI, 1);
end
if ~isfield(P,'capex_crf') || P.capex_crf
    xs_ = struct('W_T',W_T,'W_I',W_I,'G',G,'E_w',E_w,'E_e',E_e,'dL',dL,'rt',rt);
    F1_ann_expr = capex_annual(xs_, state, P, year);
    F1_nonstor = F1_ann_expr * P.T_life; F1_stor_w = 0; F1_stor_e = 0;
end
objective = F1_nonstor / P.T_life ...
          + F1_stor_w / P.T_stor_life ...
          + F1_stor_e / P.T_stor_life ...
          + theta ...
          - epsilon_w * sum(w_safe .* W_T);
if (~isfield(P,'enable_world_model') || P.enable_world_model) && isfield(P,'wm') ...
        && isstruct(P.wm) && isfield(P.wm,'active') && P.wm.active && numel(P.wm.adj) == 7
    kw = 0.5; if isfield(P,'world_model_kappa'); kw = P.world_model_kappa; end
    adj = P.wm.adj(:);
    K_new = [sum(W_T) - sum(state.W_T_cum); sum(W_I) - sum(state.W_I_cum); ...
             sum(G) - sum(state.G_cum); sum(E_w) - sum(state.E_w_cum); ...
             sum(E_e) - sum(state.E_e_cum); sum(dL(:)) - sum(dL_cum_mat(:))];
    objective = objective - kw * (adj(1:6)' * K_new);
    if ~isempty(rt)
        objective = objective - kw * adj(7) * (sum(rt(:)) - sum(rtc(:)));
    end
end

cons = [];
cons_hub = [];

for i = 1:NI
    if state.z_cum(i) >= 0.5
        cons = [cons, z(i) == 1];
    end
end

cons = [cons, W_T >= P.W_train_min * z];
cons = [cons, W_T <= P.W_train_max * z];

cons = [cons, W_T >= state.W_T_cum];

cons = [cons, sum(z) <= P.K_max];

BIG_M = 3000;
D_peak_C = max(demand_y(3, :));
cons = [cons, dL >= 0];
cons = [cons, dL >= dL_cum_mat];

for i = 1:NI
    for j = 1:NJ
        cap_ij = P.HVDC_cap_per_node(i, j);
        cons = [cons, dL(i,j) <= dL_cum_mat(i,j) + BIG_M * z(i)];
        cons = [cons, dL(i,j) <= dL_cum_mat(i,j) + P.expand_max * cap_ij * z(i)];
        annual_inc_max = P.expand_max_annual * cap_ij;
        cons = [cons, dL(i,j) - dL_cum_mat(i,j) <= annual_inc_max * z(i)];
        mig_need = 0.30 * D_peak_C / (NI * NJ);
        needed = max(0, mig_need - cap_ij * 0.7);
        needed = min(needed, annual_inc_max * 0.95);
        if needed > 0 && isfield(P,'hvdc_mig_coupling') && P.hvdc_mig_coupling
            cons = [cons, dL(i,j) >= dL_cum_mat(i,j) + needed * z(i)];
        end
    end
end

for i = 1:NI
    if length(AEMF.gamma_econ) >= NI
        gamma_i = AEMF.gamma_econ(i);
    else
        gamma_i = AEMF.gamma_econ(1);
    end
    cons = [cons, G(i) >= gamma_i * W_T(i)];
    ge_ = 0; if isfield(P,'green_export_ratio'); ge_ = P.green_export_ratio; end
    if ge_ > 0
        hv_i  = sum(P.HVDC_cap_per_node(i,:)) + sum(dL(i,:));
        hv_c  = sum(P.HVDC_cap_per_node(i,:)) + sum(dL_cum_mat(i,:));
        exc_i = max(0, 1.02*state.G_cum(i) - (P.gamma_max*state.W_T_cum(i) + ge_*hv_c));
        cons = [cons, G(i) <= P.gamma_max * W_T(i) + ge_ * hv_i + exc_i];
    else
        cons = [cons, G(i) <= max(P.gamma_max * W_T(i), state.G_cum(i) * 1.02)];
    end
end
cons = [cons, G >= state.G_cum];

cons = [cons, E_w >= P.mu_min * G * P.dt_stor];

for i = 1:NI
    Pc_min_i = P.W_contract_D(i) / P.eta_PUE_west(i);
    cons = [cons, W_T(i) >= Pc_min_i * z(i)];
end

for i = 1:NI
    cons = [cons, E_w(i) >= AEMF.E_C17(i) * z(i)];
end

D_peak_A    = max(demand_y(1, :));
D_median_B  = median(demand_y(2, :)) * 0.8;
D_peak_infer = D_peak_A + D_median_B;
W_I_target = min((1 + P.phi_reserve) * D_peak_infer, NJ * P.W_infer_max * 0.98);
cons = [cons, W_I >= state.W_I_cum];
cons = [cons, W_I >= P.W_infer_min];
cons = [cons, W_I <= P.W_infer_max];
WI_ub_mult = 1.5; if isfield(P,'WI_ub_demand_mult'); WI_ub_mult = P.WI_ub_demand_mult; end
W_I_ub_demand = (1 + P.phi_reserve) * D_peak_infer * WI_ub_mult;
cons = [cons, sum(W_I) <= max(W_I_ub_demand, sum(state.W_I_cum))];
sum_cum_WI = sum(state.W_I_cum);
if sum_cum_WI > 1
    WI_add_min = 800; WI_add_frac = 0.6;
    if isfield(P,'WI_annual_add_min');  WI_add_min  = P.WI_annual_add_min;  end
    if isfield(P,'WI_annual_add_frac'); WI_add_frac = P.WI_annual_add_frac; end
    cons = [cons, sum(W_I) - sum_cum_WI <= max([WI_add_min, WI_add_frac * sum_cum_WI, W_I_target - sum_cum_WI])];
end

for j = 1:NJ
    cons = [cons, E_e(j) >= P.ratio_A * W_I(j) / P.eta_PUE_east(j) * P.T_backup];
end
cons = [cons, E_e >= state.E_e_cum];

D_peak_total = max(sum(demand_y, 1));
D_peak_train = max(demand_y(4, :));
W_T_lb_soft = min(max(0.8 * D_peak_train, 0.15 * D_peak_total), P.K_max * P.W_train_max * 0.95);
D_peak_train_y = max(demand_y(4,:));
W_T_ub_demand  = max(D_peak_train_y * 3.0, P.W_train_min * P.K_max);
W_T_ub_soft = min(W_T_ub_demand, P.K_max * P.W_train_max * 0.98);
cons = [cons, sum(W_T) >= W_T_lb_soft];
cons = [cons, sum(W_T) <= W_T_ub_soft];

share_max = 0.45; if isfield(P,'share_max_WT'); share_max = P.share_max_WT; end
sum_cum_WT = sum(state.W_T_cum);
for i = 1:NI
    s_hub = 0.5;  if isfield(P,'hub_share_max'); s_hub = P.hub_share_max; end
    b_hub = 400;  if isfield(P,'hub_base_MW');   b_hub = P.hub_base_MW;   end
    exc_h = max(0, state.W_T_cum(i) - (s_hub*sum_cum_WT + b_hub));
    cons_hub = [cons_hub, W_T(i) <= s_hub * sum(W_T) + b_hub + exc_h];
    cons = [cons, W_T(i) >= state.W_T_cum(i)];
end
if ~isempty(rt)
    cons = [cons, rt(:) >= rtc(:)];
    rmax = 2; if isfield(P,'route_annual_max'); rmax = P.route_annual_max; end
    cons = [cons, sum(rt(:)) - sum(rtc(:)) <= rmax];
    for i = 1:NI
        cons = [cons, rt(i,:) <= z(i)];
    end
end
WI_relief = 0;
if ~isfield(P,'enable_B_reach') || P.enable_B_reach
    Pr_ = P; if isfield(P,'plan_d_max_B') && ~isempty(P.plan_d_max_B); Pr_.d_max_B_mig = P.plan_d_max_B; end
    [B0r, Ur] = reach_potential(Pr_);
    reach = sdpvar(NJ, 1);
    cons = [cons, 0 <= reach <= 1];
    for j = 1:NJ
        rexpr = B0r(:,j)' * z;
        if ~isempty(rt); rexpr = rexpr + Ur(:,j)' * rt(:,j); end
        cons = [cons, reach(j) <= rexpr];
    end
    kB = 0.35; if isfield(P,'kappa_B_mig'); kB = P.kappa_B_mig; end
    shB = P.east_B_share(:);
    WI_relief = (1 + P.phi_reserve) * kB * D_median_B * (shB' * reach);
end
cons = [cons, sum(W_I) >= W_I_target - WI_relief];
if sum_cum_WT > 1
    add_min_ = 500; add_frac_ = 0.6;
    if isfield(P,'WT_annual_add_min');  add_min_  = P.WT_annual_add_min;  end
    if isfield(P,'WT_annual_add_frac'); add_frac_ = P.WT_annual_add_frac; end
    cons = [cons, sum(W_T) - sum_cum_WT <= max([add_min_, add_frac_ * sum_cum_WT, W_T_lb_soft - sum_cum_WT])];
end

cons = [cons, theta >= -1e10];


for k = 1:length(cuts)
    cut = cuts{k};
    if ~isfield(cut,'Q_star'); continue; end
    if isfield(cut,'type') && strcmp(cut.type,'lp')
        xs = cut.x_star; g = cut.g;
        expr = cut.Q_star + g.W_T(:)'*(W_T - xs.W_T) + g.W_I(:)'*(W_I - xs.W_I) + g.G(:)'*(G - xs.G) ...
             + g.E_w(:)'*(E_w - xs.E_w) + g.E_e(:)'*(E_e - xs.E_e) + g.z(:)'*(z - xs.z) ...
             + sum(sum(g.dL .* (dL - xs.dL)));
        if ~isempty(rt) && isequal(size(rt), size(g.rt)); expr = expr + sum(sum(g.rt .* (rt - xs.rt))); end
        cons = [cons, theta >= expr];
        if isfield(cut,'L') && isfinite(cut.L); cons = [cons, theta >= cut.L]; end
        continue;
    end
    if isfield(cut,'type') && strcmp(cut.type,'wLL')
        % θ ≥ Q* − (Q*−L)·Σ w̃ᵢ·devᵢ,  devᵢ=zᵢ*(1−zᵢ)+(1−zᵢ*)zᵢ
        dev_expr = 0;
        for i = 1:NI
            dev_expr = dev_expr + cut.w_tilde(i) * ...
                ( cut.z_star(i)*(1 - z(i)) + (1 - cut.z_star(i))*z(i) );
        end
        expr = cut.Q_star - cut.LLcoef * dev_expr;
        if ~isempty(rt) && isfield(cut,'rt_star') && isfield(cut,'U_rt') ...
                && isequal(size(cut.U_rt), size(rt))
            expr = expr - sum(sum(cut.U_rt .* (1 - cut.rt_star) .* rt));
        end
        if isfield(cut,'W_T_star') && isfield(cut,'dQ')
            uT = sdpvar(NI,1); bT = binvar(NI,1);
            dWT_ = W_T - cut.W_T_star(:);
            cons = [cons, uT >= 0, uT >= dWT_, ...
                    uT <= dWT_ + P.W_train_max*(1-bT), uT <= P.W_train_max*bT];
            if isfield(cut,'capT')
                qT = sdpvar(NI,1); cons = [cons, qT >= 0, qT <= uT, sum(qT) <= cut.capT];
                expr = expr - cut.dQ(:)' * qT;
            else
                expr = expr - cut.dQ(:)' * uT;
            end
        end
        if isfield(cut,'W_I_star') && isfield(cut,'dW_I')
            uI = sdpvar(NJ,1); bI = binvar(NJ,1);
            dWI_ = W_I - cut.W_I_star(:);
            cons = [cons, uI >= 0, uI >= dWI_, ...
                    uI <= dWI_ + P.W_infer_max*(1-bI), uI <= P.W_infer_max*bI];
            if isfield(cut,'capI')
                qI = sdpvar(NJ,1); cons = [cons, qI >= 0, qI <= uI, sum(qI) <= cut.capI];
                expr = expr - cut.dW_I(:)' * qI;
            else
                expr = expr - cut.dW_I(:)' * uI;
            end
        end
    else
        expr = cut.Q_star;
        for i = 1:NI
            expr = expr + cut.w(i) * cut.dQ(i) * (cut.z_star(i) - z(i));
        end
    end
    if isfield(cut,'dG') && length(cut.dG) == NI && isfield(cut,'G_star')
        uG = sdpvar(NI,1); bG = binvar(NI,1); MG = 1e5;
        dGx = G - cut.G_star(:);
        cons = [cons, uG >= 0, uG >= dGx, uG <= dGx + MG*(1-bG), uG <= MG*bG];
        expr = expr - cut.dG(:)' * uG;
    end
    if isfield(cut,'dL_grad') && isequal(size(cut.dL_grad), [NI, NJ]) ...
            && isfield(cut,'dL_star') && isequal(size(cut.dL_star), [NI, NJ])
        sL_ = max(0, -min(cut.dL_grad, [], 2));
        if any(sL_ > 0)
            uL = sdpvar(NI,1); bL = binvar(NI,1); ML = 1e5;
            dLx = sum(dL,2) - sum(cut.dL_star,2);
            cons = [cons, uL >= 0, uL >= dLx, uL <= dLx + ML*(1-bL), uL <= ML*bL];
            expr = expr - sL_' * uL;
        end
    end
    cons = [cons, theta >= expr];
end


ops = sdpsettings('solver', P.solver, 'verbose', 0, ...
    'savesolveroutput', 1, ...
    'gurobi.MIPGap', P.gurobi_MIPGap, ...
    'gurobi.TimeLimit', P.gurobi_TimeLimit);
if isfield(P,'gurobi_threads') && P.gurobi_threads > 0; ops = sdpsettings(ops, 'gurobi.Threads', P.gurobi_threads); end

LB = -1e8;

Kinc = [sum(W_T) - sum(state.W_T_cum); sum(W_I) - sum(state.W_I_cum); sum(G) - sum(state.G_cum); ...
        sum(E_w) - sum(state.E_w_cum); sum(E_e) - sum(state.E_e_cum); sum(dL(:)) - sum(dL_cum_mat(:)); 0];
if ~isempty(rt); Kinc(7) = sum(rt(:)) - sum(rtc(:)); end
if (~isfield(P,'enable_bankability') || P.enable_bankability) && isfield(P,'wm') && isstruct(P.wm) ...
        && isfield(P.wm,'rho_mg') && numel(P.wm.rho_mg) == 7
    bw_ = 0.5; if isfield(P,'bank_weight'); bw_ = P.bank_weight; end
    rm_ = P.wm.rho_mg(:); rm_(~isfinite(rm_)) = 0;
    pen_ = bw_ * max(0, -rm_) .* capex_unit_annual(P, year)';
    objective = objective + pen_' * Kinc;
end
ov_net = [];
if (~isfield(P,'enable_net_planning') || P.enable_net_planning) && isfield(P,'net') && ~isempty(P.net)
    nl_ = numel(P.net.rate); ov_net = sdpvar(nl_, 1);
    dP_ = [P.net.cfw(:) .* G(:) - W_T(:); -W_I(:)];
    fl_ = P.net.f0(:) + P.net.H * dP_;
    cons = [cons, ov_net >= 0, fl_ <= P.net.rate(:) + ov_net, -fl_ <= P.net.rate(:) + ov_net];
    np_ = 30; if isfield(P,'net_pen'); np_ = P.net_pen; end
    objective = objective + np_ * sum(ov_net);
end

if isfield(P,'proj_target') && isstruct(P.proj_target)
    xt = P.proj_target; au_ = capex_unit_annual(P, year); bigw = 1e3 * max(au_);
    qT_ = sdpvar(NI,1); qI_ = sdpvar(NJ,1); qG_ = sdpvar(NI,1); qW_ = sdpvar(NI,1); qE_ = sdpvar(NJ,1);
    cons = [cons, qT_ >= W_T - xt.W_T(:), qT_ >= xt.W_T(:) - W_T, qI_ >= W_I - xt.W_I(:), qI_ >= xt.W_I(:) - W_I, ...
                  qG_ >= G - xt.G(:), qG_ >= xt.G(:) - G, qW_ >= E_w - xt.E_w(:), qW_ >= xt.E_w(:) - E_w, ...
                  qE_ >= E_e - xt.E_e(:), qE_ >= xt.E_e(:) - E_e];
    objective = au_(1)*sum(qT_) + au_(2)*sum(qI_) + au_(3)*sum(qG_) + au_(4)*sum(qW_) + au_(5)*sum(qE_);
    if isfield(xt,'dL') && isequal(size(xt.dL), size(dL))
        qL_ = sdpvar(NI,NJ,'full'); cons = [cons, qL_ >= dL - xt.dL, qL_ >= xt.dL - dL];
        objective = objective + au_(6)*sum(qL_(:));
    end
    zt_ = double(xt.z(:) > 0.5); objective = objective + bigw * sum(z .* (1 - zt_) + zt_ .* (1 - z));
    if ~isempty(rt) && isfield(xt,'rt') && isequal(size(xt.rt), size(rt))
        objective = objective + bigw * sum(sum(rt .* (1 - xt.rt) + xt.rt .* (1 - rt)));
    end
end
cons_tr = []; obj_tr = 0;
if isfield(P,'tr') && isstruct(P.tr) && isfield(P.tr,'on') && P.tr.on && isfield(P.tr,'x')
    xc = P.tr.x; kp_ = P.tr.kappa; au_ = capex_unit_annual(P, year);
    try
        sT_ = sdpvar(NI,1); sI_ = sdpvar(NJ,1); sG_ = sdpvar(NI,1); sW_ = sdpvar(NI,1); sE_ = sdpvar(NJ,1);
        cons_tr = [sT_ >= W_T - xc.W_T(:), sT_ >= xc.W_T(:) - W_T, sI_ >= W_I - xc.W_I(:), sI_ >= xc.W_I(:) - W_I, ...
                   sG_ >= G - xc.G(:), sG_ >= xc.G(:) - G, sW_ >= E_w - xc.E_w(:), sW_ >= xc.E_w(:) - E_w, ...
                   sE_ >= E_e - xc.E_e(:), sE_ >= xc.E_e(:) - E_e];
        obj_tr = kp_ * (au_(1)*sum(sT_) + au_(2)*sum(sI_) + au_(3)*sum(sG_) + au_(4)*sum(sW_) + au_(5)*sum(sE_));
        if isfield(xc,'dL') && isequal(size(xc.dL), size(dL))
            sL_ = sdpvar(NI,NJ,'full');
            cons_tr = [cons_tr, sL_ >= dL - xc.dL, sL_ >= xc.dL - dL];
            obj_tr = obj_tr + kp_ * au_(6) * sum(sL_(:));
        end
        if isfield(P.tr,'grad') && numel(P.tr.grad) == 7 && isfield(P.tr,'Qc') && isfinite(P.tr.Qc)
            g_ = P.tr.grad(:); g_(~isfinite(g_)) = 0;
            rtc_ = 0; if isfield(xc,'rt') && ~isempty(xc.rt); rtc_ = sum(xc.rt(:)); end
            dLc_ = 0; if isfield(xc,'dL'); dLc_ = sum(xc.dL(:)); end
            Kv_ = [sum(W_T); sum(W_I); sum(G); sum(E_w); sum(E_e); sum(dL(:)); 0];
            if ~isempty(rt); Kv_(7) = sum(rt(:)); end
            Kc_ = [sum(xc.W_T); sum(xc.W_I); sum(xc.G); sum(xc.E_w); sum(xc.E_e); dLc_; rtc_];
            cons_tr = [cons_tr, theta >= P.tr.Qc - g_' * (Kv_ - Kc_)];
        end
    catch
        cons_tr = []; obj_tr = 0;
    end
end
try
    ok_ = @(dg) dg.problem == 0 || dg.problem == 3;
    diag = optimize([cons, cons_hub, cons_tr], objective + obj_tr, ops);
    if ~ok_(diag) && ~isempty(cons_tr)
        diag = optimize([cons, cons_hub], objective, ops);
    end
    if ~ok_(diag) && ~isempty(cons_hub)
        diag = optimize(cons, objective, ops);
        if ok_(diag); fprintf('  [诊断] 枢纽集中度约束与其余约束冲突, 本轮已放松\n'); end
    end
    if diag.problem ~= 0 && diag.problem ~= 3
        warning('主问题求解状态异常(problem=%d): %s, 使用fallback', diag.problem, diag.info);
        try
            ops2 = ops; ops2.gurobi.DualReductions = 0;
            diag2 = optimize(cons, objective, ops2);
            fprintf('  [诊断] DualReductions=0复解: problem=%d (%s)\n', ...
                diag2.problem, diag2.info);
        catch; end
        fprintf('  [审计] W_T: lb_soft=%.0f ub_soft=%.0f 锁定和=%.0f\n', ...
            W_T_lb_soft, W_T_ub_soft, sum(state.W_T_cum));
        fprintf('  [审计] W_I: target=%.0f 上界和=%.0f 锁定和=%.0f\n', ...
            W_I_target, NJ*P.W_infer_max, sum(state.W_I_cum));
        fprintf('  [审计] G锁定和=%.0f E_w锁定=%.0f E_e锁定=%.0f dL锁定=%.0f\n', ...
            sum(state.G_cum), sum(state.E_w_cum), sum(state.E_e_cum), sum(state.dL_cum(:)));
        x_sol = make_fallback_solution(state, P, cuts, W_T_lb_soft);
        return;
    end
catch ME
    warning('主问题求解失败: %s', ME.message);
    x_sol = make_fallback_solution(state, P, cuts, W_T_lb_soft);
    return;
end

x_sol = struct();
x_sol.z   = round(value(z));
x_sol.W_T = max(0, value(W_T));
x_sol.net_ov = 0; if ~isempty(ov_net); x_sol.net_ov = sum(max(0, value(ov_net))); end
if ~isempty(rt); x_sol.rt = round(value(rt)); else; x_sol.rt = rtc; end
x_sol.W_I = max(0, value(W_I));
x_sol.G   = max(0, value(G));
x_sol.E_w = max(0, value(E_w));
x_sol.E_e = max(0, value(E_e));
x_sol.dL  = max(0, value(dL));
x_sol.theta = value(theta);
x_sol.F1_total = value(F1);

dW_T_inc = max(0, value(W_T) - state.W_T_cum(:));
dG_inc   = max(0, value(G)   - state.G_cum(:));
dEw_inc  = max(0, value(E_w) - state.E_w_cum(:));
dWI_inc  = max(0, value(W_I) - state.W_I_cum(:));
dEe_inc  = max(0, value(E_e) - state.E_e_cum(:));
dL_inc   = max(0, value(dL)  - dL_cum_mat);
x_sol.F1_incremental = ...
    P.C_train_fix * sum(dW_T_inc) ...
    + (P.C_renew_wind + P.C_renew_pv) * 1000 * sum(dG_inc) * 0.5 ...
    + P.C_stor * 1000 * sum(dEw_inc) ...
    + C_infer_eff * sum(dWI_inc) ...
    + P.C_stor * 1000 * sum(dEe_inc) ...
    + sum(sum(P.C_trans_per_node .* dL_inc));

LB = value(objective);
ob_bound = NaN;
try; ob_bound = diag.solveroutput.result.objbound; catch; end
if isfinite(ob_bound); LB = min(LB, ob_bound); end
if diag.problem ~= 0 || (isfinite(ob_bound) && abs(value(objective)-ob_bound) > 0.01*abs(ob_bound)+1)
    fprintf('    [master诊断] problem=%d t=%.1fs incumbent=%.1f objbound=%.1f\n', ...
        diag.problem, diag.solvertime, value(objective), ob_bound);
end
end


function F1_cum = compute_cumulative_F1(state, P)
F1_cum = P.C_train_fix * sum(state.W_T_cum) ...
       + P.C_renew_wind * 1000 * sum(state.G_cum) * 0.5 ...
       + P.C_renew_pv * 1000 * sum(state.G_cum) * 0.5 ...
       + P.C_stor * 1000 * sum(state.E_w_cum) ...
       + P.C_infer_fix * sum(state.W_I_cum) ...
       + P.C_stor * 1000 * sum(state.E_e_cum) ...
       + sum(sum(P.C_trans_per_node .* state.dL_cum));
end


function x_sol = make_fallback_solution(state, P, cuts, W_T_lb_soft)
if nargin < 3; cuts = {}; end
if nargin < 4; W_T_lb_soft = 0; end
NI = P.N_west; NJ = P.N_east;
x_sol = struct();
x_sol.z = state.z_cum;
x_sol.rt = zeros(P.N_west, P.N_east);
if isfield(state,'rt_cum'); x_sol.rt = state.rt_cum; end
if all(x_sol.z == 0)
    if isfield(P,'CF_wind_west') && isfield(P,'CF_pv_west')
        CF_avg = (P.CF_wind_west(:) + P.CF_pv_west(:)) / 2;
        [~, best_i] = max(CF_avg);
        x_sol.z(best_i) = 1;
    else
        x_sol.z(1) = 1;
    end
end
n_sel = max(1, sum(x_sol.z));
W_T_need_per = max(0, (W_T_lb_soft - sum(state.W_T_cum))) / n_sel;
x_sol.W_T  = max(state.W_T_cum, state.W_T_cum + W_T_need_per * x_sol.z);
x_sol.W_T  = max(x_sol.W_T, 300 * x_sol.z);
x_sol.W_I  = max(state.W_I_cum, 1000 * ones(NJ,1));
x_sol.G    = max(state.G_cum, 1.8 * x_sol.W_T);
x_sol.E_w  = max(state.E_w_cum, P.mu_min * x_sol.G * P.dt_stor);
x_sol.E_e  = max(state.E_e_cum, 200 * ones(NJ,1));
dL_cum_fallback = state.dL_cum;
if ~isequal(size(dL_cum_fallback), [NI, NJ])
    dL_cum_fallback = zeros(NI, NJ);
end
x_sol.dL   = dL_cum_fallback;
theta_fb = -1e6;
if ~isempty(cuts)
    Qs = [];
    for kk = 1:numel(cuts)
        if isfield(cuts{kk},'Q_star'); Qs(end+1) = cuts{kk}.Q_star; end
    end
    if ~isempty(Qs); theta_fb = min(Qs); end
end
x_sol.theta = theta_fb;
x_sol.F1_total = 1e6;
x_sol.F1_incremental = 1e5;
end
