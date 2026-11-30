%% =========================================================================
%  
%% =========================================================================
function [solW, QW] = subproblem_DACS_west(x_sol, scen_s, mu, P, SKU, NI, T, dL_per_west)

if nargin < 8 || isempty(dL_per_west)
    dL_per_west = zeros(NI, 1);
end

solW = struct();
solW.P_train = zeros(NI, T);
solW.P_renew = zeros(NI, T);
solW.P_curt  = zeros(NI, T);
solW.P_grid  = zeros(NI, T);
solW.P_ch    = zeros(NI, T);
solW.P_dis   = zeros(NI, T);
solW.T_gen   = zeros(NI, T);
solW.E_soc   = zeros(NI, T+1);
solW.mode    = zeros(NI, T);
solW.mu_train_out = zeros(NI, T);
solW.mu_renew_out = zeros(NI, T);
solW.P_hvdc_out = zeros(NI, T);

QW = 0;
QW_pri = 0;
mode_cnt = zeros(3, 1);

for i = 1:NI
    if x_sol.W_T(i) < 1; continue; end
    eta_i = P.eta_PUE_west(i);
    del_i = P.delta_comm(i);
    Wi    = x_sol.W_T(i);
    Gi    = x_sol.G(i);
    Ei    = x_sol.E_w(i);
    Pc_min = P.W_contract_D(i) / eta_i;
    
    if isfield(scen_s,'soc_init') && length(scen_s.soc_init) >= i && scen_s.soc_init(i) > 0
        soc0_frac = max(P.SOC_min_ratio, min(P.SOC_max_ratio, scen_s.soc_init(i)));
    else
        soc0_frac = 0.50;
    end
    solW.E_soc(i, 1) = soc0_frac * Ei;
    
    for t = 1:T
        p_T_i   = SKU.p_T(min(i, length(SKU.p_T)));
        tok_shape = scen_s.lam_token(t) / max(1e-6, mean(scen_s.lam_token));
        lam_tok_wan = p_T_i * 0.1 * tok_shape;
        eta_tok_y   = SKU.eta_token;
        lam_w   = scen_s.lam_w(i, t);
        if isfield(P,'enable_price_response') && P.enable_price_response
            P_net_prev = 0;
            if t > 1
                P_net_prev = solW.P_grid(i, t-1);
            end
            lam_w = lam_w * (1 + P.price_sens_west * P_net_prev / P.price_base_load_w);
        end
        CF_it   = scen_s.CF_renew(i, t);
        Pr_avail = Gi * CF_it;
        SOC_i  = solW.E_soc(i, t);
        
        coef_rev = lam_tok_wan * eta_tok_y * del_i / eta_i;
        coef_elec = lam_w / 10000;
        pi_t = coef_rev - coef_elec;
        

        if isfield(P,'ablation') && strcmp(P.ablation,'M5')
            Pt = Pc_min;
            Pr = min(Pr_avail, Pt);
            Pg = max(0, Pt - Pr);
            Pc = max(0, Pr_avail - Pr);
            P_dis_t = 0; P_ch_t = 0;
            mode_t = 2;
            solW.P_train(i,t)=Pt; solW.P_renew(i,t)=Pr;
            solW.P_grid(i,t)=Pg;  solW.P_curt(i,t)=Pc;
            solW.P_ch(i,t)=0;     solW.P_dis(i,t)=0;
            solW.E_soc(i,t)=SOC_i;
            mode_cnt(mode_t) = mode_cnt(mode_t)+1;
            T_gen_t = Pt * SKU.eta_token / P.eta_PUE_west(i);
            solW.T_gen(i,t) = T_gen_t;
            continue;
        end

        if pi_t > 0 && Pr_avail >= 0.5 * Pc_min
            Pt = max(Pc_min, min(Wi, Pr_avail));
            Pr = min(Pr_avail, Pt);
            Pg = max(0, Pt - Pr);
            Pc = max(0, Pr_avail - Pr);
            P_dis_t = 0;
            P_ch_t  = 0;
            if Pc > 0.1 && SOC_i < P.SOC_max_ratio*Ei
                P_ch_t = min(Pc, min(P.ch_rate*Ei, P.SOC_max_ratio*Ei - SOC_i));
                Pc = Pc - P_ch_t;
            end
            mode_t = 1;
            HVDC_cap_i = dL_per_west(i);
            if Pc > 0.01 && HVDC_cap_i > 0.1
                P_hvdc_i_t = min(Pc, HVDC_cap_i);
                solW.P_hvdc_out(i, t) = P_hvdc_i_t;
                Pc = Pc - P_hvdc_i_t;
            end
            sat_spot = false;
            if isfield(SKU,'spot_cap_tok_h')
                Tg_sur_now = eta_tok_y * (max(0,Pt-Pc_min)/eta_i) * del_i;
                sat_spot = (Tg_sur_now >= SKU.spot_cap_tok_h - 1e-6);
            end
            if (Wi - Pt) < 0.5 && ~sat_spot
                mu_new = coef_rev;
            else
                mu_new = 0;
            end
            if Pc < 0.01 && ~sat_spot
                mu_renew_new = coef_rev;
            else
                mu_renew_new = 0;
            end
        elseif pi_t > 0 && Pr_avail < 0.5 * Pc_min
            Pt = min(Wi, max(Pc_min, Pr_avail*1.3));
            Pr = Pr_avail;
            Pg = max(0, Pt - Pr);
            Pc = 0;
            SOC_min_i = P.SOC_min_ratio * Ei;
            dis_avail = max(0, (SOC_i - SOC_min_i) * P.eta_dis);
            lam_w_threshold = mean(scen_s.lam_w(i,:)) * 1.10;
            if lam_w > lam_w_threshold && dis_avail > 0.01 && Pg > 0.01
                P_dis_t = min(dis_avail, Pg);
                Pg = max(0, Pg - P_dis_t);
                P_ch_t = 0;
            else
                P_dis_t = 0;
                P_ch_t = max(0, min(P.ch_rate*Ei, P.SOC_max_ratio*Ei - SOC_i));
            end
            mode_t = 2;
            lam_e_avg_mode = mean(scen_s.lam_e(:));
            c_hvdc_op = P.c_hvdc_op;
            east_infer_demand = sum(x_sol.W_I) * 0.70 / P.N_west;
            HVDC_cap_i = dL_per_west(i);
            if HVDC_cap_i > 0.1 && (lam_e_avg_mode - lam_w - c_hvdc_op) > 10 ...
                    && isfield(P,'hvdc_arbitrage') && P.hvdc_arbitrage
                P_hvdc_i_t = min(HVDC_cap_i, east_infer_demand);
                solW.P_hvdc_out(i, t) = P_hvdc_i_t;
            end
            mu_new = max(0, coef_rev - coef_elec);
            mu_renew_new = coef_elec;
        else
            Pt_max = min(Wi, max(Pc_min, Pr_avail));
            Pt = Pt_max;
            Pr = min(Pr_avail, Pt);
            Pg = max(0, Pt - Pr);
            Pc = 0;
            SOC_min_i = P.SOC_min_ratio * Ei;
            dis_avail = max(0, (SOC_i - SOC_min_i) * P.eta_dis);
            if dis_avail > 0.01 && Pt < Pc_min
                P_dis_t = min(dis_avail, Pc_min - Pt);
                Pt = Pt + P_dis_t;
                P_ch_t = 0;
            else
                P_dis_t = 0;
                P_ch_t = max(0, min(P.ch_rate*Ei, P.SOC_max_ratio*Ei - SOC_i));
            end
            mode_t = 3;
            mu_new = 0;
            mu_renew_new = 0;
        end
        
        SOC_next = SOC_i*(1-P.sigma_stor) + P.eta_ch*P_ch_t - P_dis_t/P.eta_dis;
        solW.E_soc(i, t+1) = max(P.SOC_min_ratio*Ei, min(P.SOC_max_ratio*Ei, SOC_next));
        
        Tg = eta_tok_y * (Pt/eta_i) * del_i;
        
        solW.P_train(i,t) = Pt;
        solW.P_renew(i,t) = Pr;
        solW.P_curt(i,t)  = Pc;
        solW.P_grid(i,t)  = Pg;
        solW.P_ch(i,t)    = P_ch_t;
        solW.P_dis(i,t)   = P_dis_t;
        solW.T_gen(i,t)   = Tg;
        solW.mode(i,t)    = mode_t;
        solW.mu_train_out(i,t) = mu_new;
        solW.mu_renew_out(i,t) = mu_renew_new;
        mode_cnt(mode_t) = mode_cnt(mode_t) + 1;
        
        spot_disc = 0.65;
        if isfield(P,'spot_token_discount'); spot_disc = P.spot_token_discount; end
        Pt_contract = min(Pt, Pc_min);
        Pt_surplus  = max(0, Pt - Pc_min);
        Tg_contract = eta_tok_y * (Pt_contract/eta_i) * del_i;
        Tg_surplus  = eta_tok_y * (Pt_surplus /eta_i) * del_i;
        spot_cap_h = inf;
        if isfield(SKU,'spot_cap_tok_h'); spot_cap_h = SKU.spot_cap_tok_h; end
        Tg_surplus_sold = min(Tg_surplus, spot_cap_h);
        rev_wan  = lam_tok_wan * (Tg_contract + spot_disc * Tg_surplus_sold);
        elec_wan = lam_w/10000 * Pg;
        curt_wan = P.C_curt_op/10000 * Pc;
        stor_wan = P.C_stor_op/10000 * (P_ch_t + P_dis_t);
        lam_e_avg_hvdc = mean(scen_s.lam_e(:));
        c_hvdc_unit = P.c_hvdc_op;
        hvdc_rev_wan = max(0, lam_e_avg_hvdc - lam_w - c_hvdc_unit) / 10000 ...
                       * solW.P_hvdc_out(i, t);
        green_gen_t  = CF_it * Gi;
        rev_gec_wan  = green_gen_t * P.lambda_GEC * P.GEC_fraction / 10000;

        profit_wan = rev_wan - elec_wan - curt_wan - stor_wan + hvdc_rev_wan + rev_gec_wan;

        if mode_t == 3 && isfield(P,'pi_D_curtail')
            pen_curtail = P.pi_D_curtail * max(0, Pc_min - Pt);
        else
            pen_curtail = 0;
        end
        
        pen_wan = mu.train(i,t)*(Pt - Wi) + ...
                  mu.renew(i,t)*(Pr - Pr_avail) + ...
                  mu.stor(i,t)*(SOC_i - Ei);
        
        QW = QW - profit_wan + pen_wan + pen_curtail;
        QW_pri = QW_pri - profit_wan + pen_curtail;
        solW.QW_primal = QW_pri;
    end
end

total_cnt = sum(mode_cnt);
if total_cnt > 0
    solW.mode_freq = mode_cnt' / total_cnt;
else
    solW.mode_freq = [0.33, 0.33, 0.34];
end
end
