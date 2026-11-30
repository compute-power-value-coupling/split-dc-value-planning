%% =========================================================================
%  
%  
%% =========================================================================
function [demand, fac] = scale_demand_by_growth(template, rho_growth, year, P, fac_prev)

D_peak_0 = 1000;
T = P.N_hour_typical;

persistent demand_cum_factor;
if isempty(demand_cum_factor) || length(demand_cum_factor) ~= P.N_year || year == 1
    demand_cum_factor = ones(P.N_year, 1);
end
if year == 1
    demand_cum_factor(year) = 1 + rho_growth;
elseif nargin >= 5 && ~isempty(fac_prev)
    demand_cum_factor(year) = fac_prev * (1 + rho_growth);
else
    demand_cum_factor(year) = demand_cum_factor(year-1) * (1 + rho_growth);
end
fac = demand_cum_factor(year);

D_peak_y = D_peak_0 * demand_cum_factor(year);

task_peak = D_peak_y * P.task_ratio;     % [A,B,C,D]

demand = zeros(4, T);
for d = 1:7
    for hod = 1:24
        t_idx = (d-1)*24 + hod;
        for k = 1:4
            demand(k, t_idx) = task_peak(k) * template(k, hod);
        end
    end
end

for d = 1:7
    if d == 6 || d == 7
        idx = (d-1)*24+1 : d*24;
        demand(1, idx) = demand(1, idx) * 0.85;
        demand(2, idx) = demand(2, idx) * 0.80;
        demand(3, idx) = demand(3, idx) * 1.15;
    end
end

end
