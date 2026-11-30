%% =========================================================================
%  
%% =========================================================================
function scenarios = generate_representative_scenarios(hist_data, P)

T = P.N_hour_typical;
N_s = P.N_scen;
N_west = P.N_west;
N_east = P.N_east;

total_hours = size(hist_data.cf_wind, 1);
N_days = floor(total_hours / 24);

cf_combined = mean((hist_data.cf_wind + hist_data.cf_pv)/2, 2);

feat_days = zeros(N_days, 9);
cf_global = mean(mean((hist_data.cf_wind + hist_data.cf_pv)/2, 2));

for d = 1:N_days
    idx = (d-1)*24 + (1:24);
    
    cf_d = cf_combined(idx);
    feat_days(d, 1) = mean(cf_d);
    feat_days(d, 2) = min(cf_d);
    feat_days(d, 3) = max(cf_d);
    feat_days(d, 4) = std(cf_d);
    
    if isfield(hist_data,'price') && size(hist_data.price,2) >= P.N_west
        pw_d = mean(mean(hist_data.price(idx, 1:P.N_west), 2));
        feat_days(d, 5) = pw_d;
    else
        feat_days(d, 5) = 280;
    end
    
    if isfield(hist_data,'price') && size(hist_data.price,2) > P.N_west
        pe_d = mean(mean(hist_data.price(idx, P.N_west+1:end), 2));
        feat_days(d, 6) = pe_d;
    else
        feat_days(d, 6) = 420;
    end
    
    feat_days(d, 7) = feat_days(d,6) - feat_days(d,5);
    
    feat_days(d, 8) = feat_days(d,5) * (1 - feat_days(d,1));
    
    night_idx = mod(idx-1, 24) < 6 | mod(idx-1, 24) >= 20;
    cf_night = mean(cf_d(night_idx));
    feat_days(d, 9) = cf_night / max(0.01, feat_days(d,1));
    season_idx = min(4, floor((d-1)/91) + 1);
    feat_days(d, 10) = season_idx * 2.5;
end

feat_norm = (feat_days - mean(feat_days)) ./ (std(feat_days) + 1e-9);

try
    [idx_cluster, ~] = kmeans(feat_norm, N_s, 'Replicates', 5, ...
        'MaxIter', 100, 'Display', 'off');
catch
    idx_cluster = randi(N_s, N_days, 1);
end

pi_s = zeros(N_s, 1);
for s = 1:N_s
    pi_s(s) = sum(idx_cluster == s) / N_days;
end
pi_s = pi_s / sum(pi_s);

rep_day_idx = zeros(N_s, 1);
for s = 1:N_s
    members = find(idx_cluster == s);
    if isempty(members)
        rep_day_idx(s) = randi(N_days);
        continue;
    end
    cluster_center = mean(feat_norm(members, :), 1);
    dists = sum((feat_norm(members,:) - cluster_center).^2, 2);
    [~, min_idx] = min(dists);
    rep_day_idx(s) = members(min_idx);
end

scenarios = struct();
scenarios.N_scen = N_s;
scenarios.pi_s = pi_s;
scenarios.cf_wind = zeros(N_s, N_west, T);     % s × i × t
scenarios.cf_pv = zeros(N_s, N_west, T);
scenarios.price_west = zeros(N_s, N_west, T);
scenarios.price_east = zeros(N_s, N_east, T);
scenarios.cf_combined = zeros(N_s, T);

for s = 1:N_s
    d_center = rep_day_idx(s);
    d_start = max(1, min(N_days-6, d_center-3));
    h_start = (d_start-1)*24 + 1;
    h_end = h_start + T - 1;
    
    if h_end > total_hours
        h_end = total_hours;
        h_start = h_end - T + 1;
    end
    
    idx_t = h_start : h_end;
    
    scenarios.cf_wind(s,:,:)   = hist_data.cf_wind(idx_t, :)';
    scenarios.cf_pv(s,:,:)     = hist_data.cf_pv(idx_t, :)';
    scenarios.cf_combined(s,:) = mean(hist_data.cf_renew(idx_t, :), 2)';
    
    scenarios.price_west(s,:,:) = hist_data.price(idx_t, 1:N_west)';
    scenarios.price_east(s,:,:) = hist_data.price(idx_t, N_west+1:end)';

    if ~isfield(P,'enable_price_spikes') || P.enable_price_spikes
        n_spike = 2 + randi(3);
        for sp = 1:n_spike
            t_sp = randi(T-2);
            spike_mag = 3 + 2*rand();
            scenarios.price_west(s,:,t_sp:t_sp+1) = ...
                scenarios.price_west(s,:,t_sp:t_sp+1) * spike_mag;
            scenarios.price_east(s,:,t_sp:t_sp+1) = ...
                scenarios.price_east(s,:,t_sp:t_sp+1) * spike_mag;
        end
    end
end

has_low_event = false;
for s = 1:N_s
    daily_min = min(reshape(scenarios.cf_combined(s,:), 24, [])');
    if min(daily_min) < 0.10
        has_low_event = true; break;
    end
end
if ~has_low_event
    warning('代表情景中未发现连续低出力事件, 强制构造一个');
    scenarios.cf_combined(N_s,:) = max(0.02, scenarios.cf_combined(N_s,:)*0.2);
    scenarios.cf_wind(N_s,:,:) = scenarios.cf_wind(N_s,:,:)*0.2;
    scenarios.cf_pv(N_s,:,:) = scenarios.cf_pv(N_s,:,:)*0.2;
end

rng_state = rng;
rng(42 + N_s);
demand_noise_std = 0.12;
scenarios.demand_factor = 1 + demand_noise_std * randn(N_s, 1);
scenarios.demand_factor = max(0.75, min(1.35, scenarios.demand_factor));
low_cf_scen = find(mean(scenarios.cf_combined, 2) < 0.10);
for s = low_cf_scen'
    scenarios.demand_factor(s) = min(1.35, scenarios.demand_factor(s) * 1.15);
end
rng(rng_state);

end
