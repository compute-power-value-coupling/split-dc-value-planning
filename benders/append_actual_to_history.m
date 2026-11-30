%% =========================================================================
%  
%% =========================================================================
function hist_data = append_actual_to_history(hist_data, actual_y, year)

hist_data.cf_wind = [hist_data.cf_wind; actual_y.cf_wind];
hist_data.cf_pv   = [hist_data.cf_pv;   actual_y.cf_pv];
hist_data.cf_renew = [hist_data.cf_renew; (actual_y.cf_wind + actual_y.cf_pv)/2];

hist_data.price = [hist_data.price; actual_y.price];

hist_data.demand_yearly(end+1, 1) = actual_y.demand_realized_peak;

end
