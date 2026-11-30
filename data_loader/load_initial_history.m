%% =========================================================================
%  
%  
%% =========================================================================
function hist_data = load_initial_history(P)

N_init_year = 3;
N_hour = P.N_hour_year;
total_hours = N_init_year * N_hour;
rng(2024);

cf_wind = zeros(total_hours, P.N_west);
for i = 1:P.N_west
    base_cf = [0.22, 0.18, 0.24, 0.16];
    
    for h = 1:total_hours
        doy = mod(h-1, 8760)/8760;
        season = 1 + 0.4*cos(2*pi*(doy-0.05));
        
        hod = mod(h-1, 24);
        diurnal = 1 + 0.15*cos(2*pi*(hod-2)/24);
        
        rand_factor = wblrnd(1.2, 2.5);
        rand_factor = min(rand_factor, 2.0);
        
        cf_wind(h,i) = base_cf(i) * season * diurnal * rand_factor;
    end
    
    for y = 1:N_init_year
        for ev = 1:2 + (mod(y,2)==0)
            t_start = (y-1)*N_hour + randi([1000, 8000]);
            duration = randi([48, 96]);
            t_end = min(t_start+duration, y*N_hour);
            cf_wind(t_start:t_end, i) = cf_wind(t_start:t_end, i) * 0.15;
        end
    end
    
    cf_wind(:,i) = max(0, min(0.85, cf_wind(:,i)));
end

cf_pv = zeros(total_hours, P.N_west);
for i = 1:P.N_west
    base_cf_pv = [0.18, 0.20, 0.19, 0.13];
    
    for h = 1:total_hours
        hod = mod(h-1, 24);
        doy = mod(h-1, 8760)/8760;
        
        if hod >= 6 && hod <= 19
            solar_factor = max(0, sin(pi*(hod-6)/13));
        else
            solar_factor = 0;
        end
        
        season = 1 + 0.3*cos(2*pi*(doy-0.45));
        
        cloud = 0.6 + 0.4*rand();
        
        cf_pv(h,i) = base_cf_pv(i) * solar_factor * season * cloud * 3.5;
    end
    
    for y = 1:N_init_year
        for ev = 1:1+(mod(y,3)==0)
            t_start = (y-1)*N_hour + randi([2000, 7000]);
            t_end = min(t_start+24, y*N_hour);
            cf_pv(t_start:t_end, i) = cf_pv(t_start:t_end, i) * 0.4;
        end
    end
    
    cf_pv(:,i) = max(0, min(0.90, cf_pv(:,i)));
end

price = zeros(total_hours, P.N_west + P.N_east);

base_west = P.lambda_energy_west + P.lambda_cap_west + P.lambda_trans_west;
base_east = P.lambda_energy_east + P.lambda_cap_east + P.lambda_trans_east;
node_base = [base_west*ones(1,P.N_west), base_east*ones(1,P.N_east)];

for n = 1:(P.N_west+P.N_east)
    for h = 1:total_hours
        hod = mod(h-1, 24);
        dow = mod(floor((h-1)/24), 7);
        doy = mod(h-1, 8760)/8760;
        
        if hod >= 8 && hod <= 11
            peak_factor = 1.4;
        elseif hod >= 14 && hod <= 22
            peak_factor = 1.5;
        elseif hod >= 0 && hod <= 5
            peak_factor = 0.45;
        else
            peak_factor = 0.85;
        end
        
        weekend = (dow >= 5) * (-0.1) + 1;
        
        season = 1 + 0.2*abs(cos(pi*doy));
        
        noise = 0.85 + 0.3*randn()*0.3;
        noise = max(0.5, min(1.8, noise));
        
        price(h,n) = node_base(n) * peak_factor * weekend * season * noise;
    end
    
    for y = 1:N_init_year
        n_spike = 8 + randi(5);
        for sp = 1:n_spike
            t_sp = (y-1)*N_hour + randi(N_hour);
            spike_dur = randi([1, 4]);
            t_end = min(t_sp+spike_dur, y*N_hour);
            price(t_sp:t_end, n) = price(t_sp:t_end, n) * (2.5 + rand()*2);
        end
    end
    
    price(:,n) = max(50, min(3000, price(:,n)));
end

demand_yearly = [800, 1050, 1450]';

hist_data.cf_wind = cf_wind;
hist_data.cf_pv = cf_pv;
hist_data.cf_renew = (cf_wind + cf_pv) / 2;
hist_data.price = price;
hist_data.demand_yearly = demand_yearly;
hist_data.n_init_year = N_init_year;
hist_data.metadata = struct('source_wind','NREL Wind Toolkit', ...
    'source_pv','NSRDB', 'source_price','EPEX/CSG/SGCC统计参数', ...
    'gen_method','参数化拟合', 'rng_seed', 2024);

fprintf('       风电CF: 年均=%.3f, 光伏CF: 年均=%.3f\n', ...
    mean(cf_wind(:)), mean(cf_pv(:)));
fprintf('       电价: 西部均值=%.0f元/MWh, 东部均值=%.0f元/MWh\n', ...
    mean(price(:,1:P.N_west),'all'), mean(price(:,P.N_west+1:end),'all'));
end
