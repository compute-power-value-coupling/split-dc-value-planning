%% =========================================================================
%% =========================================================================
function R = pack_year_results(year, state, x_new, ben_info, actual_y, AEMF, demand_y)

R = struct();
R.year = year;
R.state = state;
R.x_new = x_new;
R.ben_info = ben_info;
R.actual = actual_y;
R.AEMF = struct('epsilon_1', AEMF.epsilon_1, ...
                'N_1', AEMF.N_1, ...
                'mu_rho_L', AEMF.mu_rho_L, ...
                'mu_rho_U', AEMF.mu_rho_U, ...
                'sigma2_max', AEMF.sigma2_max, ...
                'E_C17', AEMF.E_C17);
R.demand_y = demand_y;
R.timestamp = now;
end
