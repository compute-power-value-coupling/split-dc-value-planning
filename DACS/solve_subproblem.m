%% =========================================================================
%  
%  
%  
%% =========================================================================
function [Q_s, mu_out, info] = solve_subproblem(x_sol, scen_s, P, SKU, mu_in, precision)
if ~isfield(P,'recourse_lp') || P.recourse_lp
    if isfield(P,'lp_engine') && strcmpi(P.lp_engine,'yalmip')
        [Q_s, mu_out, info] = solve_subproblem_lp(x_sol, scen_s, P, SKU);
    else
        [Q_s, mu_out, info] = solve_subproblem_lp_fast(x_sol, scen_s, P, SKU);
    end
    return;
end

NI = P.N_west; NJ = P.N_east; T = P.T;
if nargin < 6; precision = 'high'; end
if isfield(SKU,'eta_token') && ~isempty(SKU.eta_token); P.eta_token = SKU.eta_token; end

T_planning = 52;

if all(x_sol.W_T <= 0.1) && all(x_sol.W_I <= 0.1)
    Q_s = 1e6;
    mu_out = struct('train',zeros(NI,T),'renew',zeros(NI,T),'stor',zeros(NI,T));
    info = struct('precision',precision,'time',0,'r_viol',1,...
        'mode_freq',[0,0,1],'migr_rate',0,'mu_train_out',zeros(NI,T));
    return;
end

if isempty(mu_in)
    mu_in = struct('train',zeros(NI,T),'renew',zeros(NI,T),'stor',zeros(NI,T));
end
mu = mu_in;
tic_sub = tic;

switch precision
    case 'high'; n_lr = P.n_LR_high;
    case 'mid';  n_lr = P.n_LR_mid;
    case 'low';  n_lr = P.n_LR_low;
end

Q_best = Inf;
UB_sub = Inf;
LB_sub = -Inf;
mu_best      = mu_in;
mu_dual_best = mu_in;
Q_lr_max     = -Inf;
solW_best = []; solE_best = []; solR_best = [];

for lr_k = 1:n_lr
    dL_per_west = zeros(NI, 1);
    dL_mat = x_sol.dL;
    if ~isequal(size(dL_mat), [NI, P.N_east])
        dL_mat = zeros(NI, P.N_east);
    end
    for i = 1:NI
        dL_per_west(i) = sum(P.HVDC_cap_per_node(i,:)) + sum(dL_mat(i,:));
    end
    
    [solW, QW] = subproblem_DACS_west(x_sol, scen_s, mu, P, SKU, NI, T, dL_per_west);
    
    P_hvdc_total = sum(solW.P_hvdc_out, 1);   % 1×T
    Lambda_j_sum = zeros(NJ, 1);
    for j = 1:NJ
        b_s = P.east_B_share(min(j, length(P.east_B_share)));
        Lambda_j_sum(j) = max(1, mean(scen_s.Lambda_B) * b_s * NJ);
    end
    w_j = Lambda_j_sum / sum(Lambda_j_sum);
    hvdc_recv_per_j = zeros(NJ, T);
    for j = 1:NJ
        hvdc_recv_per_j(j, :) = P_hvdc_total * w_j(j);
    end
    
    [solE, QE] = subproblem_DACS_east(x_sol, scen_s, P, SKU, NJ, T, hvdc_recv_per_j);
    [solR, QR] = solve_minimum_cost_flow(solW, solE, scen_s, x_sol, P, SKU, NI, NJ, T);
    QE_corr    = update_QE_after_migration(solE, solR, scen_s, P, NJ, T, SKU);
    
    Q_lr = QW + QE_corr + QR;

    QW_p = QW; if isfield(solW,'QW_primal'); QW_p = solW.QW_primal; end
    Q_primal = QW_p + QE_corr + QR;
    if lr_k == 1
        UB_sub = Q_primal;
    else
        UB_sub = min(UB_sub, Q_primal);
    end

    if Q_primal < Q_best
        Q_best = Q_primal;
        mu_best  = mu;
        solW_best = solW; solE_best = solE; solR_best = solR;
    end
    if Q_lr > Q_lr_max
        Q_lr_max     = Q_lr;
        mu_dual_best = mu;
    end
    
    LB_sub = max(LB_sub, Q_lr);

    try
        mu_next = lagrange_update(mu, solW, x_sol, scen_s, solE.r_viol, lr_k, P, UB_sub, LB_sub);
    catch ME_lr
        if contains(ME_lr.message,'输入参数') || contains(ME_lr.message,'input')
            mu_next = lagrange_update(mu, solW, x_sol, scen_s, solE.r_viol, lr_k, P);
        else
            mu_next = mu;
        end
    end
    if Q_lr > Q_lr_max
        Q_lr_max     = Q_lr;
        mu_dual_best = mu_next;
    end

    if lr_k < n_lr
        mu = mu_next;
    end
end

Q_s = Q_best * T_planning;

mu_out      = mu_dual_best;
info.mu_primal = mu_best;
info.precision = precision;
info.time = toc(tic_sub);
info.r_viol = solE_best.r_viol;
info.mode_freq = solW_best.mode_freq;
info.migr_rate = solR_best.migr_rate;
info.mu_train_out = mu_best.train;
info.Q_west = QW * T_planning;
if exist('solW_best','var') && isfield(solW_best,'QW_primal'); info.Q_west = solW_best.QW_primal * T_planning; end
info.Q_east = QE_corr * T_planning;
info.Q_route = QR * T_planning;
if exist('solE_best','var') && isfield(solE_best,'dbg'); info.east_dbg = solE_best.dbg * T_planning; end
end


function QE_corr = update_QE_after_migration(solE, solR, scen_s, P, NJ, T, SKU)
eta_PUE_avg = mean(P.eta_PUE_east);
Lambda_C_tok = scen_s.Lambda_C * P.eta_token / eta_PUE_avg;

QE_corr = solE.QE_base;
shC = ones(1,NJ)/NJ; if isfield(P,'east_C_share'); shC = P.east_C_share / sum(P.east_C_share); end
for j = 1:NJ
    B_C_new = solE.B_C(j, :);
    B_thr_C = P.B_thresh_C_ratio * scen_s.mean_C * P.eta_token / eta_PUE_avg * shC(j);
    
    for t = 1:T
        W_out = sum(solR.W_route(j, :, t));
        if t < T
            B_C_new(t+1) = max(0, B_C_new(t) + scen_s.Lambda_C(t) ...
                * P.eta_token / eta_PUE_avg * shC(j) - solE.S_C(j,t) - W_out);
        end
    end

    if nargin >= 7 && isfield(SKU,'p_B')
        f_out_j = sum(sum(solR.f_migrate(j,:,:)));
        p_B_j = SKU.p_B(min(j, length(SKU.p_B)));
        QE_corr = QE_corr + p_B_j * f_out_j * 0.1;
    end
    
    C_old = P.pi_C_viol/10000 * sum(max(0, solE.B_C(j,1:T) - B_thr_C));
    C_new = P.pi_C_viol/10000 * sum(max(0, B_C_new(1:T) - B_thr_C));
    QE_corr = QE_corr - C_old + C_new;
end
end
