%% =========================================================================
%  
%% =========================================================================
function [solE, QE] = subproblem_DACS_east(x_sol, scen_s, P, SKU, NJ, T, hvdc_recv_per_j)

if nargin < 7 || isempty(hvdc_recv_per_j)
    hvdc_recv_per_j = zeros(1, T);
end

eta_PUE_avg = mean(P.eta_PUE_east);

EAST_B_SHARE = P.east_B_share;
EAST_C_SHARE = P.east_C_share;

solE = struct();
solE.B_B = zeros(NJ, T+1);
solE.B_C = zeros(NJ, T+1);
solE.S_B = zeros(NJ, T);
solE.S_C = zeros(NJ, T);
solE.dP_flex = zeros(NJ, T);
solE.r_viol = 0;
solE.dbg = zeros(1,7);

QE = 0;

for j = 1:NJ
    eta_j = P.eta_PUE_east(j);
    Wi_j  = x_sol.W_I(j);
    p_R_j   = SKU.p_R(j);
    p_RA_j  = p_R_j * 1.30;
    p_RB_j  = p_R_j;
    p_B_deg_j = isfield(SKU,'p_B_deg') * SKU.p_B_deg(min(j,end)) + ...
                ~isfield(SKU,'p_B_deg') * p_R_j * 0.60;
    p_B_j   = SKU.p_B_s;

    b_share_j = EAST_B_SHARE(min(j, length(EAST_B_SHARE))) * NJ;
    c_share_j = EAST_C_SHARE(min(j, length(EAST_C_SHARE))) * NJ;
    Lambda_B_tok = scen_s.Lambda_B * P.eta_token / eta_j / NJ * b_share_j;
    Lambda_C_tok = scen_s.Lambda_C * P.eta_token / eta_j / NJ * c_share_j;
    Lambda_A_tok = scen_s.Lambda_A * P.eta_token / eta_j / NJ;
    Rev_Boff = 0; C_Boff = 0;
    if (~isfield(P,'enable_B_reach') || P.enable_B_reach) && isfield(x_sol,'z')
        Rm = reach_matrix(P, x_sol.z);
        if any(Rm(:,j))
            iis = find(Rm(:,j));
            Dj = arrayfun(@(ii) P.comm_delay(P.west_hub_idx(ii), P.east_hub_idx(j)), iis);
            [Dmin, kk] = min(Dj); iw = iis(kk);
            kB = 0.35; if isfield(P,'kappa_B_mig'); kB = P.kappa_B_mig; end
            c_comm_tok = (P.comm_cost_base + P.comm_cost_per_ms*max(0,Dmin-5)) ...
                         * P.eta_PUE_west(iw) / (P.eta_token * P.delta_comm(iw));
            c_w_tok = P.lambda_energy_west/10000 * P.eta_PUE_west(iw) / P.eta_token;
            c_e_tok = scen_s.lam_e(j,:)/10000 * eta_j / P.eta_token;
            gate = reshape(c_e_tok > (c_w_tok + c_comm_tok), size(Lambda_B_tok));
            Boff = kB * Lambda_B_tok .* gate;
            Lambda_B_tok = Lambda_B_tok - Boff;
            Rev_Boff = p_RB_j * sum(Boff) * 0.1;
            C_Boff   = sum(Boff) * (c_w_tok + c_comm_tok);
        end
    end
    
    total_infer_cap = Wi_j * P.eta_token / eta_j;
    mu_max_B = max(0.40 * total_infer_cap, 1.2 * max(Lambda_B_tok));
    mu_max_C = max(0.35 * total_infer_cap, 1.2 * max(Lambda_C_tok));
    
    B_thr_B = P.B_thresh_B_ratio * prctile(Lambda_B_tok, 90);
    B_thr_C = P.B_thresh_C_ratio * prctile(Lambda_C_tok, 90) * 12;
    
    B_B = zeros(1, T+1);
    B_C = zeros(1, T+1);
    S_B = zeros(1, T);
    S_C = zeros(1, T);
    
    % ═══════════════════════════════════════════════════════════════════
    % ═══════════════════════════════════════════════════════════════════
    
    N_grid = 20;
    N_ctrl = 8;
    lam_e_j  = scen_s.lam_e(j, :);
    if isfield(P,'enable_price_response') && P.enable_price_response
        W_I_j = x_sol.W_I(min(j, length(x_sol.W_I)));
        load_frac = W_I_j / P.price_base_load_e;
        lam_e_j = lam_e_j * (1 + P.price_sens_east * load_frac);
    end
    lam_e_mean = mean(lam_e_j);
    p_R_j = SKU.p_R(j);
    p_B_deg_j = isfield(SKU,'p_B_deg') * SKU.p_B_deg(min(j,end)) + ...
                ~isfield(SKU,'p_B_deg') * p_R_j * 0.60;
    
    V_B = zeros(N_grid, T+1);
    S_opt_B = zeros(N_grid, T);
    
    B_max_B = 2 * B_thr_B;
    B_grid_B = linspace(0, B_max_B, N_grid);
    
    for t = T:-1:1
        Lambda_t = Lambda_B_tok(t);
        lam_t = lam_e_j(t);
        
        for ib = 1:N_grid
            b = B_grid_B(ib);
            
            S_lo_t = P.SLA_floor_B * Lambda_t;
            S_up_t = min(mu_max_B, b + Lambda_t);
            S_lo_t = min(S_lo_t, S_up_t);
            
            S_cands = linspace(S_lo_t, S_up_t, N_ctrl);
            best_val = -inf;
            best_s = S_lo_t;
            
            for ic = 1:N_ctrl
                s = S_cands(ic);
                b_next = max(0, min(B_max_B, b + Lambda_t - s));
                
                ib_next = (b_next / B_max_B) * (N_grid-1) + 1;
                ib_lo = max(1, floor(ib_next)); ib_hi = min(N_grid, ib_lo+1);
                alpha_interp = ib_next - ib_lo;
                V_next = (1-alpha_interp)*V_B(ib_lo,t+1) + alpha_interp*V_B(ib_hi,t+1);
                
                eff_price = p_R_j;
                if b > B_thr_B * 1.1
                    eff_price = p_B_deg_j;
                end
                r_infer  = s * eff_price * 0.1;
                r_elec   = -lam_t/10000 * s/P.eta_token * eta_j;
                r_sla    = -P.pi_B_viol/10000 * max(0, b - B_thr_B);
                r_wait   = -P.pi_B_viol/10000 * 0.05 * b_next;
                r_t = r_infer + r_elec + r_sla + r_wait;
                
                val = r_t + V_next;
                if val > best_val
                    best_val = val;
                    best_s = s;
                end
            end
            
            V_B(ib, t) = best_val;
            S_opt_B(ib, t) = best_s;
        end
    end
    
    S_B = zeros(1, T);
    B_B_curr = B_B(1);
    for t = 1:T
        ib_curr = min(N_grid, max(1, round(B_B_curr/B_max_B*(N_grid-1))+1));
        S_B(t) = S_opt_B(ib_curr, t);
        if t > 1
            S_B(t) = max(S_B(t-1)-P.Delta_down*mu_max_B, ...
                         min(S_B(t-1)+P.Delta_up*mu_max_B, S_B(t)));
        end
        B_B(t+1) = max(0, min(2*B_thr_B, B_B_curr + Lambda_B_tok(t) - S_B(t)));
        B_B_curr = B_B(t+1);
    end
    
    V_C = zeros(N_grid, T+1);
    S_opt_C = zeros(N_grid, T);
    B_max_C = 3 * B_thr_C;
    B_grid_C = linspace(0, B_max_C, N_grid);
    p_B_j = SKU.p_B(j);
    
    for t = T:-1:1
        Lambda_t = Lambda_C_tok(t);
        lam_t = lam_e_j(t);
        for ib = 1:N_grid
            b = B_grid_C(ib);
            S_lo_t = min(P.SLA_floor_C * Lambda_t, min(mu_max_C, b+Lambda_t));
            S_up_t = min(mu_max_C, b + Lambda_t);
            S_cands = linspace(S_lo_t, S_up_t, N_ctrl);
            best_val = -inf; best_s = S_lo_t;
            for ic = 1:N_ctrl
                s = S_cands(ic);
                b_next = max(0, min(B_max_C, b+Lambda_t-s));
                ib_next = (b_next/B_max_C)*(N_grid-1)+1;
                ib_lo=max(1,floor(ib_next)); ib_hi=min(N_grid,ib_lo+1);
                a2 = ib_next-ib_lo;
                V_next = (1-a2)*V_C(ib_lo,t+1)+a2*V_C(ib_hi,t+1);
                r_infer  = s * p_B_j * 0.1;
                r_elec   = -lam_t/10000 * s/P.eta_token * eta_j * 0.7;
                r_sla    = -P.pi_C_viol/10000 * max(0, b-B_thr_C);
                r_wait   = -P.pi_C_viol/10000 * 0.03 * b_next;
                val = r_infer+r_elec+r_sla+r_wait+V_next;
                if val>best_val; best_val=val; best_s=s; end
            end
            V_C(ib,t)=best_val; S_opt_C(ib,t)=best_s;
        end
    end
    S_C = zeros(1,T);
    B_C_curr = B_C(1);
    for t = 1:T
        ib_curr = min(N_grid,max(1,round(B_C_curr/B_max_C*(N_grid-1))+1));
        S_C(t) = S_opt_C(ib_curr,t);
        if t>1
            S_C(t)=max(S_C(t-1)-P.Delta_down*mu_max_C, ...
                       min(S_C(t-1)+P.Delta_up*mu_max_C, S_C(t)));
        end
        B_C(t+1)=max(0, B_C_curr+Lambda_C_tok(t)-S_C(t));
        B_C_curr=B_C(t+1);
    end
    
    dP = zeros(1, T);
    R_flex_wan = zeros(1, T);
    for t = 2:T
        dP(t) = (S_B(t-1) - S_B(t)) / P.eta_token * eta_j;
        price_dev_t = max(0, lam_e_j(t) - lam_e_mean) / 10000;
        R_flex_wan(t) = (P.lambda_flex / 10000 + price_dev_t) * abs(dP(t));
    end
    
    E_e_j = x_sol.E_e(min(j, size(x_sol.E_e,1)));
    P_stor_e = E_e_j / P.dt_stor;
    eta_stor = 0.92;
    SOC_e = 0.5 * E_e_j;
    P_ch_e = zeros(1, T);
    P_dis_e = zeros(1, T);
    C_stor_e = 0;
    for t = 1:T
        price_t = lam_e_j(t);
        if price_t > lam_e_mean * 1.2 && SOC_e > 0.2 * E_e_j
            dis_t = min(P_stor_e, (SOC_e - 0.2*E_e_j) / eta_stor);
            P_dis_e(t) = dis_t;
            SOC_e = SOC_e - dis_t * eta_stor;
        elseif price_t < lam_e_mean * 0.8 && SOC_e < 0.8 * E_e_j
            ch_t = min(P_stor_e, 0.8*E_e_j - SOC_e);
            P_ch_e(t) = ch_t;
            SOC_e = SOC_e + ch_t * eta_stor;
            C_stor_e = C_stor_e + ch_t * price_t / 10000;
        end
    end
    rev_stor_e = sum(P_dis_e .* lam_e_j / 10000) - C_stor_e;
    
    C_SLA_B = P.pi_B_viol/10000 * sum(max(0, B_B(1:T) - B_thr_B));
    C_SLA_C = P.pi_C_viol/10000 * sum(max(0, B_C(1:T) - B_thr_C));
    
    lam_w_avg   = P.lambda_energy_west / 10000;
    c_hvdc_unit = P.c_hvdc_op / 10000;
    hvdc_recv_j_avg = mean(hvdc_recv_per_j(min(j, size(hvdc_recv_per_j,1)), :));
    C_hvdc_buy_j = hvdc_recv_j_avg * T * (lam_w_avg + c_hvdc_unit);

    P_A_demand = mean(scen_s.Lambda_A) / NJ;
    P_A_net    = P_A_demand;
    if isfield(P,'east_hvdc_offset') && P.east_hvdc_offset; P_A_net = max(0, P_A_demand - hvdc_recv_j_avg); end
    E_total    = P_A_net * T;
    E_total    = E_total + (sum(S_B) + sum(S_C)) / P.eta_token * eta_j;
    
    E_green_required = P.GEC_ratio * E_total;

    if isfield(P,'east_local_green_ratio') && length(P.east_local_green_ratio) >= j
        local_ratio = P.east_local_green_ratio(j);
    else
        local_ratio = 0.50;
    end
    E_green_local = E_green_required * local_ratio;
    E_green_cert  = E_green_required * (1 - local_ratio);

    lam_green_raw = mean(scen_s.lam_e(j,:));
    lam_green_wan = lam_green_raw / 10000;
    if isfield(P,'east_green_capex') && length(P.east_green_capex) >= j
        base_premium = 0.005;
        capex_adj = (P.east_green_capex(j) - 8000) / 100000;
        lcoe_local_wan = lam_green_wan + base_premium + max(0, capex_adj);
    else
        lcoe_local_wan = lam_green_wan + 0.005;
    end
    C_elec_green_local = lcoe_local_wan * E_green_local;

    C_green = P.lambda_GEC/10000 * E_green_cert;
    C_elec_green_cert = lam_green_wan * E_green_cert;

    C_elec_green = C_elec_green_local + C_elec_green_cert;
    
    E_market = (1 - P.GEC_ratio) * E_total;
    lam_e_sorted = sort(scen_s.lam_e(j, :));
    lam_market_econ = mean(lam_e_sorted(1:max(1,round(0.5*T))));
    C_elec_market = lam_market_econ/10000 * E_market;
    
    C_elec = C_elec_green + C_elec_market;
    if isfield(P,'calib_elec_east'); C_elec = C_elec * P.calib_elec_east; end
    C_GEC = C_green;
    
    A_cap_j = Wi_j * P.eta_token / eta_j;
    Lambda_A_served = min(Lambda_A_tok, A_cap_j);
    Lambda_A_drop   = max(0, Lambda_A_tok - A_cap_j);
    pi_A_drop = p_RA_j * 2.0;
    pen_A_drop_wan = pi_A_drop * sum(Lambda_A_drop) * 0.1;

    Rev_A_wan = p_RA_j  * sum(Lambda_A_served) * 0.1;
    Rev_B_wan = p_RB_j  * sum(S_B) * 0.1;
    Rev_C_wan = p_B_j   * sum(S_C) * 0.1;
    Rev_flex  = sum(R_flex_wan);
    
    Profit_j = Rev_A_wan + Rev_B_wan + Rev_C_wan + Rev_flex + rev_stor_e + Rev_Boff - C_Boff ...
               - C_elec - C_GEC - C_SLA_B - C_SLA_C - pen_A_drop_wan - C_hvdc_buy_j;
    QE = QE - Profit_j;
    solE.dbg = solE.dbg + [Rev_A_wan, Rev_B_wan, Rev_C_wan, Rev_flex, Rev_Boff, C_elec, rev_stor_e];
    
    solE.B_B(j, :) = B_B;
    solE.B_C(j, :) = B_C;
    solE.S_B(j, :) = S_B;
    solE.S_C(j, :) = S_C;
    solE.dP_flex(j, :) = dP;
    
    viol_B_rate = mean(B_B(1:T) > B_thr_B);
    solE.r_viol = solE.r_viol + viol_B_rate / NJ;
end

solE.QE_base = QE;

solE.queue_stats = struct();
solE.queue_stats.B_B_max  = max(solE.B_B(:));
solE.queue_stats.B_C_max  = max(solE.B_C(:));
solE.queue_stats.B_B_avg  = mean(solE.B_B(:));
solE.queue_stats.B_C_avg  = mean(solE.B_C(:));
solE.queue_stats.nonzero_frac_B = mean(solE.B_B(:) > 1e-3);
solE.queue_stats.nonzero_frac_C = mean(solE.B_C(:) > 1e-3);
lam_B_avg = max(1e-6, mean(sum(solE.S_B,1)));
lam_C_avg = max(1e-6, mean(sum(solE.S_C,1)));
solE.queue_stats.wait_B_h = solE.queue_stats.B_B_avg * NJ / lam_B_avg;
solE.queue_stats.wait_C_h = solE.queue_stats.B_C_avg * NJ / lam_C_avg;
end
