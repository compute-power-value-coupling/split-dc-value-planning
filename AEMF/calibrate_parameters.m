%% =========================================================================
%
%
%
%% =========================================================================
function P_calibrated = calibrate_parameters(P, hist_data, n_trials)

if nargin < 3; n_trials = 20; end

fprintf('[BayesOpt] 开始参数校准 (%d次试验)...\n', n_trials);

params = [
    optimizableVariable('C_0',     [0.05, 0.50], 'Type','real')
    optimizableVariable('d_dim',   [3,   12],    'Type','integer')
    optimizableVariable('alpha_g', [0.02, 0.15], 'Type','real')
];

objective = @(x) eval_benders_gap(x, P, hist_data);

results = bayesopt(objective, params, ...
    'MaxObjectiveEvaluations', n_trials, ...
    'IsObjectiveDeterministic', false, ...
    'ExplorationRatio', 0.5, ...
    'Verbose', 1, ...
    'PlotFcn', {});

best = bestPoint(results);
P_calibrated = P;
P_calibrated.DRO.C_0   = best.C_0;
P_calibrated.DRO.d_dim = best.d_dim;
P_calibrated.alpha_g   = best.alpha_g;

fprintf('[BayesOpt] 最优参数: C_0=%.3f, d_dim=%d, alpha_g=%.3f\n', ...
    best.C_0, best.d_dim, best.alpha_g);
fprintf('  最优目标值(gap): %.4f\n', min(results.ObjectiveTrace));
end


function gap = eval_benders_gap(x, P, hist_data)
P_try = P;
P_try.DRO.C_0   = x.C_0;
P_try.DRO.d_dim = x.d_dim;
P_try.alpha_g   = x.alpha_g;

try
    AEMF = update_AEMF(hist_data, 1, P_try, struct());
    task_template = load_task_template(P_try);
    demand_y = scale_demand_by_growth(task_template, 1.0, 1, P_try);
    state = struct('z_cum',zeros(P_try.N_west,1),'W_T_cum',zeros(P_try.N_west,1), ...
        'W_I_cum',zeros(P_try.N_east,1),'G_cum',zeros(P_try.N_west,1), ...
        'E_w_cum',zeros(P_try.N_west,1),'E_e_cum',zeros(P_try.N_east,1), ...
        'dL_cum',zeros(P_try.N_west,P_try.N_east));

    P_try.max_iter = 8;
    [~, ben_info] = inner_benders_loop(P_try, AEMF, demand_y, state, 1);
    gap = ben_info.final_gap;
catch
    gap = 1.0;
end
end
