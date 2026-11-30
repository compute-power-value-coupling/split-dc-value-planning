%% =========================================================================
%
%
%
%% =========================================================================
function [solR, QR, dual_sup, dual_dem] = solve_minimum_cost_flow(solW, solE, scen_s, x_sol, P, SKU, NI, NJ, T)

solR.f_migrate   = zeros(NJ, NI, T);
solR.Q_migrate   = zeros(NJ, NI, T);
solR.comm_delay  = zeros(NJ, NI);
solR.mu_sup      = zeros(NI, 1);
solR.mu_dem      = zeros(NJ, 1);
solR.migr_rate   = 0;
solR.W_route     = zeros(NJ, NI, T);
QR = 0;
dual_sup = zeros(NI, 1);
dual_dem = zeros(NJ, 1);

if isfield(P,'ablation') && strcmp(P.ablation,'M4')
    solR.migr_rate = 0;
    return;
end

n_var = NI * NJ * 2;
idx  = @(j,i) (i-1)*NJ + j;
idx2 = @(j,i) NI*NJ + (i-1)*NJ + j;

D_mat = zeros(NJ, NI);
for j = 1:NJ
    for i = 1:NI
        if isfield(P,'comm_delay') && all(size(P.comm_delay) >= [NJ NI])
            D_mat(j,i) = P.comm_delay(j,i);
        else
            D_mat(j,i) = 20 + 5*(i+j);
        end
    end
end

for t = 1:T
    lam_e = mean(scen_s.lam_e(:,t));
    lam_w = mean(scen_s.lam_w(:,t));
    b_dem_ref = zeros(NJ,1);
    for j2 = 1:NJ
        b_dem_ref(j2) = max(1, scen_s.Lambda_C(t) * P.eta_token ...
                        / P.eta_PUE_east(j2) / NJ * 3);
    end

    c_vec = zeros(n_var, 1);
    pr_on = isfield(P,'enable_price_response') && P.enable_price_response;
    curt_frac = zeros(NI,1);
    if isfield(solW,'P_curt') && isfield(solW,'P_renew')
        for i2 = 1:NI
            tot_re = solW.P_renew(i2,t) + solW.P_curt(i2,t);
            if tot_re > 0.1
                curt_frac(i2) = solW.P_curt(i2,t) / tot_re;
            end
        end
    end
    urg = zeros(NJ,1);
    if isfield(solE,'B_C')
        for j2 = 1:NJ
            B_ref = max(1, b_dem_ref(j2));
            urg(j2) = min(1, solE.B_C(j2,t) / B_ref);
        end
    end
    for i = 1:NI
        for j = 1:NJ
            c_comm_ij = (P.comm_cost_base + P.comm_cost_per_ms * D_mat(j,i)) ...
                        * P.eta_PUE_west(i) / (P.eta_token * P.delta_comm(i));
            lam_w_marg = lam_w * (1 - 0.85*curt_frac(i));
            urg_premium = (P.pi_C_viol/10000/P.eta_token) * 0.3 * urg(j);
            net_benefit1 = (lam_e - lam_w_marg)/10000/P.eta_token ...
                         + urg_premium - c_comm_ij;
            if pr_on
                gap_shrink = (P.price_sens_west + P.price_sens_east) * 0.5;
                net_benefit2 = ((lam_e - lam_w_marg)*(1-gap_shrink))/10000/P.eta_token ...
                             + urg_premium - c_comm_ij;
            else
                net_benefit2 = net_benefit1;
            end
            c_vec(idx(j,i))  = -net_benefit1;
            c_vec(idx2(j,i)) = -net_benefit2;
        end
    end

    A_sup = zeros(NI, n_var);
    for i = 1:NI
        for j = 1:NJ
            A_sup(i, idx(j,i)) = 1; A_sup(i, idx2(j,i)) = 1;
        end
    end
    eta_PUE_avg_w = mean(P.eta_PUE_west);
    b_sup = max(0, x_sol.W_T(:) * P.P2_ratio - solW.P_train(:,t)) ...
            * P.eta_token ./ P.eta_PUE_west(:) .* P.delta_comm(:);
    b_sup = max(0, b_sup);

    A_dem = zeros(NJ, n_var);
    for j = 1:NJ
        for i = 1:NI
            A_dem(j, idx(j,i)) = 1; A_dem(j, idx2(j,i)) = 1;
        end
    end
    b_dem = zeros(NJ, 1);
    for j = 1:NJ
        eta_j = P.eta_PUE_east(j);
        b_dem(j) = max(0, solE.B_C(j, t)) ...
                 + scen_s.Lambda_C(t) * P.eta_token / eta_j / NJ;
    end

    lb = zeros(n_var, 1);
    ub = zeros(n_var, 1);
    for j = 1:NJ
        for i = 1:NI
            if D_mat(j,i) <= P.D_max_migrate
                if isequal(size(x_sol.dL), [NI, NJ])
                    hvdc_cap_ij = P.HVDC_cap_per_node(i,j) + x_sol.dL(i,j);
                else
                    hvdc_cap_ij = P.HVDC_cap_per_node(i,j);
                end
                seg_cap = max(0, b_dem(j)) / 2 + hvdc_cap_ij * 0;
                ub(idx(j,i))  = seg_cap;
                ub(idx2(j,i)) = seg_cap;
            else
                ub(idx(j,i)) = 0; ub(idx2(j,i)) = 0;
            end
        end
    end

    A_ineq = [A_sup; A_dem];
    b_ineq = [b_sup; b_dem];
    opts = optimoptions('linprog','Display','off','Algorithm','dual-simplex');
    [f_opt, fval, eflag, ~, lambda_lp] = linprog(c_vec, A_ineq, b_ineq, [], [], lb, ub, opts);

    if eflag > 0 && ~isempty(f_opt)
        if ~isempty(lambda_lp) && isfield(lambda_lp,'ineqlin') ...
                && length(lambda_lp.ineqlin) >= NI+NJ
            mu_sup_t = -lambda_lp.ineqlin(1:NI);
            mu_dem_t = -lambda_lp.ineqlin(NI+1:NI+NJ);
            dual_sup = dual_sup + mu_sup_t / T;
            dual_dem = dual_dem + mu_dem_t / T;
        end
        total_flow_t = 0;
        for j = 1:NJ
            for i = 1:NI
                fij = max(0, f_opt(idx(j,i))) + max(0, f_opt(idx2(j,i)));
                solR.f_migrate(j,i,t) = fij;
                solR.W_route(j,i,t)   = fij;
                total_flow_t = total_flow_t + fij;
            end
        end
        QR = QR + fval;
    else
        QR = QR + 0;
    end
end

solR.mu_sup = dual_sup;
solR.mu_dem = dual_dem;

total_migration = sum(solR.f_migrate(:));
Lambda_C_cap    = sum(x_sol.W_T) * P.eta_token * P.task_ratio(3) * T;
solR.migr_rate  = min(0.95, total_migration / max(1, Lambda_C_cap));
end
