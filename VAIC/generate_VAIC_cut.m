%% =========================================================================
%
%
%
%
%% =========================================================================
function cut = generate_VAIC_cut(x_sol, Q_total, mu_all_scen, scen_weights, P, SKU, AEMF, year, scen_data)
persistent last_rec_year
if nargin < 7;  AEMF = struct(); end
if nargin < 8;  year = 1; end
if nargin < 9;  scen_data = {}; end
if (~isfield(P,'recourse_lp') || P.recourse_lp) && ~isempty(mu_all_scen) && isstruct(mu_all_scen{1}) ...
        && isfield(mu_all_scen{1},'grad') && ~isempty(mu_all_scen{1}.grad)
    w_ = scen_weights(:) / max(1e-12, sum(scen_weights(:)));
    fn_ = {'W_T','W_I','G','E_w','E_e','z','dL','rt'}; g_ = struct();
    for q_ = 1:numel(fn_)
        acc_ = 0;
        for s_ = 1:numel(mu_all_scen)
            if isstruct(mu_all_scen{s_}) && isfield(mu_all_scen{s_},'grad') && ~isempty(mu_all_scen{s_}.grad)
                acc_ = acc_ + w_(s_) * mu_all_scen{s_}.grad.(fn_{q_});
            end
        end
        g_.(fn_{q_}) = acc_;
    end
    cut = struct('type','lp', 'Q_star', Q_total, 'g', g_, 'year', year);
    try
        Ek = zeros(1,4); fnl = {'Lambda_A','Lambda_B','Lambda_C','Lambda_D'};
        for s_ = 1:numel(scen_data)
            for k_ = 1:4
                v_ = scen_data{s_}.(fnl{k_})(:); Ek(k_) = max(Ek(k_), sum(max(v_,0)) * 8760/numel(v_));
            end
        end
        pm_ = min([P.eta_PUE_west(:); P.eta_PUE_east(:)]); sm_ = 1.5; if isfield(P,'spot_market_mult'); sm_ = P.spot_market_mult; end
        crw_ = 1; if isfield(P,'calib_rev_west'); crw_ = P.calib_rev_west; end
        vR_ = max(SKU.p_R(:)) * 0.1 * SKU.eta_token / pm_; vT_ = crw_ * max([SKU.p_T(:); SKU.p_B_s(:)]) * 0.1 * SKU.eta_token / pm_;
        ex_ = 0.5; if isfield(P,'expand_max_annual'); ex_ = P.expand_max_annual; end
        hv_ = sum((1+ex_)*P.HVDC_cap_per_node(:)) * 8760 * max(scen_data{1}.lam_e(:)) / 1e4;
        if isfield(x_sol,'dL'); hv_ = hv_ + sum(x_sol.dL(:)) * 8760 * max(scen_data{1}.lam_e(:)) / 1e4; end
        cut.L = -1.2 * (vR_*(Ek(1) + Ek(2) + Ek(3)) + vT_*Ek(4)*(1 + sm_) + hv_);
    catch
        cut.L = -1e10;
    end
    cut.x_star = struct('W_T', x_sol.W_T(:), 'W_I', x_sol.W_I(:), 'G', x_sol.G(:), 'E_w', x_sol.E_w(:), ...
        'E_e', x_sol.E_e(:), 'z', double(x_sol.z(:) > 0.5), 'dL', zeros(P.N_west,P.N_east), 'rt', zeros(P.N_west,P.N_east));
    if isfield(x_sol,'dL') && isequal(size(x_sol.dL), [P.N_west P.N_east]); cut.x_star.dL = x_sol.dL; end
    if isfield(x_sol,'rt') && isequal(size(x_sol.rt), [P.N_west P.N_east]); cut.x_star.rt = x_sol.rt; end
    fprintf('     [LP割] Q*=%.2f亿 | dQ/dW_T=[%s] dQ/dG=[%s] 万元/MW\n', Q_total/1e4, ...
        num2str(round(g_.W_T(:)'),'%d '), num2str(round(g_.G(:)'),'%d '));
    return;
end

NI = P.N_west;
T_plan = 52;

w_local = compute_value_density(x_sol, [], P, SKU, AEMF);

unc_local0 = ones(P.N_west + P.N_east, 1);
if isstruct(AEMF) && isfield(AEMF,'epsilon_1')
    unc_local0 = unc_local0 * AEMF.epsilon_1;
end
w_stage = w_local;
if ~isfield(P,'enable_wgf') || P.enable_wgf
    w_prev_f = [];
    if isstruct(AEMF) && isfield(AEMF,'w_field_prev'); w_prev_f = AEMF.w_field_prev; end
    [w_stage, wgf_info] = wgf_value_evolution(w_stage, w_prev_f, P, AEMF);
    if ~wgf_info.cold_start
        fprintf('     [WGF] τ=%.2f μ=%.2f 阶跃=%.2f Dirichlet降=%.1f%%\n', ...
            wgf_info.tau, wgf_info.mu, wgf_info.step, 100*wgf_info.dirichlet_drop);
    end
end
if ~isfield(P,'enable_vufp') || P.enable_vufp
    [w_stage, ~, vufp_info] = vufp_propagate(w_stage, unc_local0, P, x_sol, AEMF, year);
    fprintf('     [VUFP] L=%d跳 α=%.2f 价值场修正=[%s]\n', ...
        vufp_info.L_hops, vufp_info.alpha, num2str(vufp_info.w_shift(:)','%.2f '));
end
if ~isfield(P,'enable_gat_cut') || P.enable_gat_cut
    [w_stage, gat_info] = gat_cut_weights(w_stage, P, x_sol, SKU, AEMF, year);
    fprintf('     [GAT-VAIC] 注意力修正=[%s]\n', num2str(gat_info.w_shift(:)','%.2f '));
end
w = w_stage;
if (~isfield(P,'enable_recovery_feedback') || P.enable_recovery_feedback) ...
        && isfield(P,'recovery_gap') && numel(P.recovery_gap) >= 6
    gEw = min(0, P.recovery_gap(4));  gHV = min(0, P.recovery_gap(6));
    nw = numel(w); shEw = ones(nw,1)/nw; shHV = shEw;
    if isfield(x_sol,'E_w') && sum(x_sol.E_w) > 1e-6; shEw = x_sol.E_w(:)/sum(x_sol.E_w); end
    if isfield(x_sol,'dL') && sum(x_sol.dL(:)) > 1e-6
        shHV = sum(x_sol.dL,2); shHV = shHV(:)/sum(shHV); end
    pen_i = max(0.92, 1 + 0.02*nw*(gEw*shEw + gHV*shHV)/500);
    w = w(:) .* pen_i;
    if isempty(last_rec_year) || last_rec_year ~= year
        last_rec_year = year;
        fprintf('     [回收反馈] 西储缺口%.0f亿 HVDC缺口%.0f亿 → 节点调制=[%s]\n', ...
            -gEw, -gHV, num2str(pen_i','%.3f '));
    end
end

train_annual = [1,1.08,1.08,1.08,1.08,1.08, 0.95,0.95,0.95,0.95,0.95,0.95,0.95,0.95,0.95];
train_factor_yr = prod(train_annual(1:year));
lam_tok_yr = P.lambda_token_base * train_factor_yr;
eta_c = P.eta_token; if isfield(SKU,'eta_token') && ~isempty(SKU.eta_token); eta_c = SKU.eta_token; end
if isfield(SKU,'p_T') && ~isempty(SKU.p_T); lam_tok_yr = max(SKU.p_T(:)); end
lam_w_yr   = P.lambda_energy_west / 10000;
lam_e_yr   = P.lambda_energy_east / 10000;
if isfield(AEMF,'lam_w_avg_hist') && AEMF.lam_w_avg_hist > 0
    lam_w_yr = AEMF.lam_w_avg_hist;
end
if isfield(AEMF,'lam_e_avg_hist') && AEMF.lam_e_avg_hist > 0
    lam_e_yr = AEMF.lam_e_avg_hist;
end
net_elec_diff = max(0, lam_e_yr - lam_w_yr);

CF_avg = 0.19;
if isfield(AEMF,'CF_avg_hist') && AEMF.CF_avg_hist > 0
    CF_avg = AEMF.CF_avg_hist;
end

dQ = zeros(NI, 1);
for i = 1:NI

    dQ_lagrange_i = 0;
    for s = 1:length(mu_all_scen)
        if isfield(mu_all_scen{s},'train') && size(mu_all_scen{s}.train,1) >= i
            dQ_lagrange_i = dQ_lagrange_i + scen_weights(s) * sum(mu_all_scen{s}.train(i,:));
        end
    end
    dQ_lagrange_i = dQ_lagrange_i * T_plan;

    kappa_i    = P.kappa_cluster_west(min(i, length(P.kappa_cluster_west)));
    kappa_mean = mean(P.kappa_cluster_west);
    lam_tok_node = lam_tok_yr * kappa_i / kappa_mean;

    coef_rev = lam_tok_node * eta_c * P.delta_comm(i) / P.eta_PUE_west(i) * 0.1;
    dQ_econ_i = max(0, coef_rev - lam_w_yr) * 8760;
    comm_idx  = P.comm_delay(P.east_hub_idx, P.west_hub_idx(i));
    c_comm    = 0.002 + 0.0003 * max(0, mean(comm_idx) - 5);
    dQ_econ_i = dQ_econ_i + max(0, net_elec_diff - c_comm) * 8760 * 0.5;

    dQ(i) = max(dQ_lagrange_i, dQ_econ_i);
end
if all(dQ < 1.0); dQ = w * 5.0; end

dG = zeros(NI, 1);
for i = 1:NI

    dG_lagrange_i = 0;
    for s = 1:length(mu_all_scen)
        if isfield(mu_all_scen{s},'renew') && size(mu_all_scen{s}.renew,1) >= i
            if ~isempty(scen_data) && isfield(scen_data{s},'CF_renew') ...
                    && size(scen_data{s}.CF_renew,1) >= i
                CF_s = scen_data{s}.CF_renew(i,:);
            else
                CF_s = CF_avg * ones(1, size(mu_all_scen{s}.renew,2));
            end
            dG_lagrange_i = dG_lagrange_i ...
                + scen_weights(s) * sum(mu_all_scen{s}.renew(i,:) .* CF_s);
        end
    end
    dG_lagrange_i = dG_lagrange_i * T_plan;

    if isfield(P,'CF_wind_west') && isfield(P,'CF_pv_west') && length(P.CF_wind_west) >= i
        CF_node_i = (P.CF_wind_west(i) + P.CF_pv_west(i)) / 2;
    else
        CF_node_i = CF_avg;
    end
    loss_g = 0.07; if isfield(P,'hvdc_loss'); loss_g = P.hvdc_loss; end
    vD_ = lam_tok_node * eta_c / P.eta_PUE_west(i) * 0.1;
    dG_econ_i = CF_node_i * 8760 * max([lam_e_yr*(1-loss_g), lam_w_yr, vD_]);

    dG(i) = max(max(dG_lagrange_i, 0), dG_econ_i);
end

c_hvdc_loss  = 5 / 10000;
hvdc_net     = max(0, lam_e_yr - lam_w_yr - c_hvdc_loss);
NI_g = P.N_west; NJ_g = P.N_east;
dL_grad = zeros(NI_g, NJ_g);
for ig = 1:NI_g
    for jg = 1:NJ_g
        dist_factor = max(0.40, 1.0 - 0.0001 * P.C_trans_per_node(ig,jg));
        dL_grad(ig, jg) = -hvdc_net * dist_factor * 8760;
    end
end

cut = struct();
cut.z_star    = x_sol.z;
cut.W_T_star  = x_sol.W_T;
cut.G_star    = x_sol.G;
cut.E_w_star  = x_sol.E_w;
cut.dL_star   = x_sol.dL;
cut.Q_star    = Q_total;
cut.timestamp = now;
cut.w         = w;
cut.dQ        = dQ;

w_pos = w(w > 1e-9);
if isempty(w_pos); w_pos = 1; end
cut.w_tilde = max(1, w / min(w_pos));

D_hint = 0;
if isfield(P,'D_peak_hint'); D_hint = P.D_peak_hint; end
if D_hint > 0
    WT_cap = min(P.K_max * P.W_train_max, 6 * D_hint);
    WI_cap = min(P.W_infer_max * P.N_east, 1.3 * (1 + P.phi_reserve) * D_hint);
else
    WT_cap = P.K_max * P.W_train_max;
    WI_cap = P.W_infer_max * P.N_east;
end
rev_cap_west = WT_cap / min(P.eta_PUE_west) ...
             * max(SKU.p_T) * 0.1 * SKU.eta_token * max(P.delta_comm) * 8760;
rev_cap_east = WI_cap / min(P.eta_PUE_east) ...
             * max(SKU.p_R) * 0.1 * SKU.eta_token * 8760;
L_glob = -1.5 * (rev_cap_west + rev_cap_east);
if D_hint > 0
    v_max = max([max(SKU.p_T), max(SKU.p_R), max(SKU.p_B_s)]) * 0.1 * SKU.eta_token / min([P.eta_PUE_west(:); P.eta_PUE_east(:)]);
    hv_b  = 4 * sum(P.HVDC_cap_per_node(:)) * 8760 * 1.5 * P.lambda_energy_east / 1e4;
    L_dem = -1.5 * (1.5 * D_hint * 8760 * v_max + hv_b);
    L_glob = max(L_glob, L_dem);
end
sm_c = 1.5; if isfield(P,'spot_market_mult'); sm_c = P.spot_market_mult; end
try
    Ek = zeros(1,4); fn = {'Lambda_A','Lambda_B','Lambda_C','Lambda_D'};
    for s_ = 1:numel(scen_data)
        for k_ = 1:4
            if isfield(scen_data{s_}, fn{k_})
                v_ = scen_data{s_}.(fn{k_})(:); Ek(k_) = max(Ek(k_), sum(max(v_,0)) * 8760/numel(v_));
            end
        end
    end
    pue_m = min([P.eta_PUE_west(:); P.eta_PUE_east(:)]);
    vRT = 1.5 * max(SKU.p_R(:)) * 0.1 * SKU.eta_token / pue_m;
    vC  = max([SKU.p_B_s(:); SKU.p_T(:)]) * 0.1 * SKU.eta_token / pue_m;
    vD  = max(SKU.p_T(:)) * 0.1 * SKU.eta_token / pue_m;
    hvc = P.HVDC_cap_per_node; if isfield(x_sol,'dL') && isequal(size(x_sol.dL), size(hvc)); hvc = hvc + x_sol.dL; end
    ex_ = 0.5; if isfield(P,'expand_max_annual'); ex_ = P.expand_max_annual; end
    hv_e = sum(hvc(:) + ex_*P.HVDC_cap_per_node(:)) * 8760 * 0.6 * 1.5 * P.lambda_energy_east / 1e4;
    if all(Ek > 0)
        L_cls = -1.5 * (vRT*(Ek(1)+Ek(2)) + vC*Ek(3) + vD*Ek(4)*(1 + sm_c) + hv_e);
        L_glob = max(L_glob, L_cls);
    end
catch
end
cut.L_glob  = L_glob;
cut.LLcoef  = max(0, Q_total - L_glob);        % (Q*−L) ≥ 0
cut.W_T_star = x_sol.W_T(:);
if isfield(x_sol,'rt'); cut.rt_star = x_sol.rt; end
try
    [~, Ur_] = reach_potential(P);
    kB_ = 0.35; if isfield(P,'kappa_B_mig'); kB_ = P.kappa_B_mig; end
    pcap_ = 2500; if isfield(P,'price_cap_east'); pcap_ = P.price_cap_east; end
    red_ = 0.40; if isfield(P,'route_delay_reduction'); red_ = P.route_delay_reduction; end
    Dh_ = 1000; if isfield(P,'D_peak_hint'); Dh_ = P.D_peak_hint; end
    Bpk_ = Dh_ * P.task_ratio(2) * P.east_B_share(:)';
    Cpk_ = Dh_ * P.task_ratio(3) / P.N_east * ones(1, P.N_east);
    Db_ = P.comm_delay; if isfield(P,'comm_delay_base'); Db_ = P.comm_delay_base; end
    U = zeros(P.N_west, P.N_east);
    for i_ = 1:P.N_west
        for j_ = 1:P.N_east
            dms = Db_(P.west_hub_idx(i_), P.east_hub_idx(j_)) * red_;
            U(i_,j_) = Ur_(i_,j_) * kB_ * Bpk_(j_) * 8760 * pcap_/1e4 ...
                     + dms * P.comm_cost_per_ms * (Bpk_(j_) + Cpk_(j_)) * 8760;
        end
    end
    cut.U_rt = U;
catch
end
cut.W_I_star = x_sol.W_I(:);
Dh_c = 1000; if isfield(P,'D_peak_hint'); Dh_c = P.D_peak_hint; end
tr_c = P.task_ratio; kB_c = 0.35; if isfield(P,'kappa_B_mig'); kB_c = P.kappa_B_mig; end
sm_c = 1.5; if isfield(P,'spot_market_mult'); sm_c = P.spot_market_mult; end
U_T = 1.5 * (1.2*Dh_c*(tr_c(4) + tr_c(3) + kB_c*tr_c(2)) + sm_c*tr_c(4)*Dh_c);
U_I = 1.5 * 1.2*(1 + P.phi_reserve)*Dh_c*(tr_c(1) + tr_c(2) + tr_c(3));
cut.capT = max(0, U_T - sum(x_sol.W_T));
cut.capI = max(0, U_I - sum(x_sol.W_I));
cut.dW_I = ones(P.N_east,1) * max(SKU.p_R) * 0.1 * SKU.eta_token ...
           / min(P.eta_PUE_east) * 8760;
cut.type    = 'wLL';

if (isfield(P,'ablation') && strcmp(P.ablation,'M1')) ...
        || (isfield(P,'vaic_force_classic') && P.vaic_force_classic)
    cut.w_tilde = ones(size(w));
end
cut.dG        = dG;
cut.dL_grad   = dL_grad;
cut.valid     = all(dQ >= 0) && all(w > 0) && all(dG >= 0);

fprintf('     [VAIC割] Q*=%.2f亿 w=[%.2f,%.2f,%.2f,%.2f] dQ=[%.0f,%.0f,%.0f,%.0f]万元/MW dG=[%.1f,%.1f,%.1f,%.1f]万元/MW\n', ...
    Q_total/1e4, w(1), w(2), w(3), w(4), ...
    dQ(1), dQ(2), dQ(3), dQ(4), ...
    dG(1), dG(2), dG(3), dG(4));
end
