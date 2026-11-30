%% =========================================================================
%  
%    E_stor,i >= max_{[t1,t2]} ∫[t1,t2] [W_contract_D,i/eta_PUE,i - P_renew,i(τ)]+ dτ
%  
%% =========================================================================
function E_C17 = compute_C17_storage_lower(hist_data, P)

E_C17 = zeros(P.N_west, 1);

for i = 1:P.N_west
    Pc_min = P.W_contract_D(i) / P.eta_PUE_west(i);
    
    G_min = P.gamma_min * Pc_min;
    
    cf_i = (hist_data.cf_wind(:,i) + hist_data.cf_pv(:,i)) / 2;
    
    P_renew_i = G_min * cf_i;
    
    gap_hourly = max(0, Pc_min - P_renew_i);
    
    max_gap_energy = 0;
    cur_gap_energy = 0;
    for h = 1:length(gap_hourly)
        if gap_hourly(h) > 0.1
            cur_gap_energy = cur_gap_energy + gap_hourly(h);
            if cur_gap_energy > max_gap_energy
                max_gap_energy = cur_gap_energy;
            end
        else
            cur_gap_energy = 0;
        end
    end
    
    E_C17(i) = max_gap_energy;
end

for i = 1:P.N_west
    Pc_i = P.W_contract_D(i) / P.eta_PUE_west(i);
    E_max_i = Pc_i * P.dt_stor * 1.0;
    E_C17(i) = min(E_C17(i), E_max_i);
end
end
