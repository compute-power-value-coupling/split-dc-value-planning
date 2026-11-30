%
%
%
function w = compute_value_density(x_sol, scen_s, P, SKU, AEMF)

NI = P.N_west;
w  = zeros(NI, 1);

if nargin >= 5 && isstruct(AEMF) && isfield(AEMF,'gamma_econ') && length(AEMF.gamma_econ) >= NI
    gamma_est = AEMF.gamma_econ(:);
else
    if isfield(P,'CF_wind_west') && isfield(P,'CF_pv_west')
        CF = (P.CF_wind_west(:) + P.CF_pv_west(:)) / 2;
    else
        CF = 0.20 * ones(NI,1);
    end
    gamma_est = max(1.8, 0.60 * 0.7 ./ CF);
end

for i = 1:NI
    eta_i = P.eta_PUE_west(i);
    del_i = P.delta_comm(i);

    Pc_min_i = P.W_contract_D(i) / eta_i;
    Wi_base  = max(P.W_train_min, Pc_min_i);

    p_T_i = SKU.p_T(i);
    T_gen = P.eta_token * Wi_base / eta_i * del_i * 0.5;
    annual_rev = p_T_i * T_gen * 0.1 * 8760;

    G_est  = gamma_est(i) * Wi_base;
    E_est  = P.mu_min * G_est * P.dt_stor;
    invest = P.C_train_fix * Wi_base ...
           + (P.C_renew_wind + P.C_renew_pv) * 1000 * G_est * 0.5 ...
           + P.C_stor * 1000 * E_est;

    if invest < 1; w(i) = 0; continue; end

    w(i) = annual_rev * P.T_life / invest;

    if isfield(P,'enable_water_dim') && P.enable_water_dim ...
            && isfield(P,'w_water_west') && length(P.w_water_west) >= NI
        w(i) = w(i) * P.w_water_west(i);

        if isfield(P,'WUE_west') && isfield(P,'water_price_west')
            IT_annual_kWh = Wi_base * 8760 * 1000;   % MW→kWh
            water_m3 = P.WUE_west(i) * IT_annual_kWh / 1000;
            water_cost = water_m3 * P.water_price_west(i) / 1e4;
            w(i) = w(i) * max(0.85, 1 - water_cost / max(annual_rev, 1));
        end
    end

    if nargin >= 4 && isstruct(SKU) && isfield(SKU,'sla_viol_rate')
        vr = SKU.sla_viol_rate(min(i, length(SKU.sla_viol_rate)));
        w(i) = w(i) * max(0.70, 1.0 - 2.5 * vr);
    end
end

if max(w) > 1e-6
    w = w / max(w) * 10.0;
end
end
