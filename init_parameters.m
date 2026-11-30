%% =========================================================================
%  
%  
%% =========================================================================
function P = init_parameters()

P.I_west = [1, 2, 3, 4];
P.J_east = [89, 100, 110];
P.N_west = 4;
P.N_east = 3;
P.west_names = {'内蒙古','甘肃','宁夏','贵州'};
P.east_names = {'京津冀','长三角','粤港澳'};

P.hub_names = {'北京','上海','广州','成渝','内蒙','宁夏','甘肃'};
P.west_hub_idx = [5, 7, 6, 4];
P.east_hub_idx = [1, 2, 3];

P.N_year = 15;
P.T_life = 20;
P.N_hour_year = 8760;
P.N_hour_typical = 168;
P.N_scen = 15;
P.T = P.N_hour_typical;

P.eta_PUE_west = [1.20, 1.25, 1.23, 1.20];
P.eta_PUE_east = [1.25, 1.32, 1.38];
P.kappa_GPU = 0.7;                              % kW/GPU (H100 TDP)

P.eta_token = 2000;

P.delta_comm = [0.92, 0.95, 0.90, 0.88];

P.task_ratio = [0.33, 0.23, 0.22, 0.22];
P.task_ratio_Y1  = P.task_ratio;
P.task_ratio_end = [0.36, 0.28, 0.22, 0.14];
P.task_shift_mid = 7;
P.task_shift_k   = 0.55;
P.enable_task_evolution = true;
P.use_workload_mix = true;
P.wl_share_Y1  = [0.466 0.254 0.280];
P.wl_share_Y6  = [0.290 0.426 0.284];
P.wl_share_end = [0.22  0.56  0.22];

P.SLA_floor_B = 0.65;
P.SLA_floor_C = 0.30;

P.Delta_up = 0.40;
P.Delta_down = 0.30;

P.B_thresh_B_ratio = 1.5;
P.B_thresh_C_ratio = 0.5;

P.C_train_fix = 1500;
P.C_gpu_ratio = 0.70;
P.T_gpu_life  = 4;
P.C_gpu_annual = P.C_train_fix * P.C_gpu_ratio / P.T_gpu_life;
P.C_om_annual  = 80;
P.C_infer_fix = 1200;
P.C_renew_wind = 0.35;
P.C_renew_pv = 0.22;
P.C_stor = 0.090;
P.T_stor_life = 10;
P.N_stor_cycle = 3000;
P.C_var_om_MWh = 130;
P.C_stor_op = 25;

P.lambda_compute_base = 0.007125;
P.pi_service_R = 0.80;
P.lambda_token_base = 0.0059;
P.pi_service_T = 0.80;
P.pi_service_B = 0.30;
P.delta_infer_price = 0.10;
P.delta_train_price = 0.05;
P.lambda_GEC = 50;
P.lambda_flex = 80;

P.pi_B_viol = 0.25;
P.pi_C_viol = 0.075;

P.C_curt_op = 5;
P.C_var_om_MWh = 130;
P.C_stor_op = 25;

P.lambda_energy_west = 280;
P.lambda_energy_east = 420;
P.lambda_cap_west = 30;
P.lambda_cap_east = 50;
P.lambda_trans_west = 60;
P.lambda_trans_east = 80;

P.lam_w_west = [285, 310, 295, 240];

P.eta_token_Y1  = 2000;
P.eta_token_gr_schedule = [0.28*ones(1,5), 0.18*ones(1,5), 0.10*ones(1,5)];
P.eta_token_gr  = 0.28;
P.spot_token_discount = 0.65;
P.share_max_WT   = 0.45;
%   OpenAI GPT-4o-mini: ¥1.1/4.3 | GPT-4o: ¥18/72
%   Anthropic Haiku: ¥1.8/9 | Sonnet: ¥22/108
%   Google Gemini Flash: ¥0.55/2.2 | Pro: ¥9/36
P.sku_ref_Y1 = [0.234, 0.343, 0.206, 0.124]/400;
P.pM_train = 0.55;  P.pM_rt = 0.85;
P.pM_batch = 0.42;  P.pM_mig = 0.18;
P.rev_calib = 1.0;

P.enable_wgf      = true;
P.wgf_tau0        = 0.35;
P.wgf_inertia     = 0.30;
P.enable_vufp     = true;
P.enable_gat_cut  = true;
P.enable_sinkhorn = true;
P.sinkhorn_eps    = 0.05;
P.sinkhorn_iters  = 60;
P.enable_wright     = true;
P.wright_T0         = 2e9;
P.wright_beta       = 0.10;
P.enable_endo_price = true;
P.enable_endo_demand= true;
P.sinkhorn_eps0     = 0.05;
P.eta_price_passthrough = 0.6;
P.pt_kappa_D   = 1.0;
P.pt_kappa_API = 0.0;
P.enable_recovery_feedback = true;
P.enable_route_invest = true;
P.route_delay_reduction = 0.40;
P.route_annual_max = 2;
P.w_rt = 1.0;
P.C_route_per_pair = [25000  60000  90000;
                      30000  55000  85000;
                      35000  50000  80000;
                      90000  80000  40000] ;
P.enable_B_reach   = true;
P.d_max_B_mig      = 20;
P.kappa_B_mig      = 0.35;
P.n1_emergency_ratio = 1.2;
P.func_compat = [0 1; 0.5 1; 1 1; 1 0];
P.enable_world_model = true;
P.world_model_kappa  = 0.5;
P.wm_horizon         = 5;
P.wm_ridge           = 1.0;
P.wm_action_frac     = 0.10;
P.wm_mode      = 'full';
P.wm_datagen   = true;
P.wm_pert_frac = 0.10;
P.wm_ensemble  = 5;
P.wm_hidden    = 32;
P.wm_epochs    = 400;
P.wm_lr        = 5e-3;
P.wm_critic_n  = 150;
P.wm_anchor_w  = 1.0;
P.wm_cem_pop   = 64;
P.wm_cem_elite = 8;
P.wm_cem_iter  = 8;
P.enable_RL_cut = false;
P.hvdc_mig_coupling = false;
P.wm_risk      = 0.5;
P.wm_fig       = true;
P.wm_inject    = true;
P.force_step   = 0.15;
P.enable_calib        = true;
P.calib_elec_east     = 1.0;
P.enable_calib_west   = false;
P.calib_rev_west      = 1.0;
P.enable_bankability  = true;
P.bank_weight         = 0.5;
P.enable_net_planning = true;
P.net_pen             = 30;
P.net_n_lines         = 120;
P.hvdc_arbitrage      = false;
P.hvdc_loss           = 0.07;
P.east_hvdc_offset    = false;
P.quiet_actual = false;
P.legacy_figs = false;
P.checkpoint    = true;
P.resume        = false;
P.stop_after_year = [];
P.seed = 20260101;
P.ckpt_keep_all = false;
P.capex_crf          = true;
P.benders_min_iter   = 10;
P.benders_stall_iter = 8;
P.benders_stall_tol  = 0.005;
P.spot_market_mult = 1.5;
P.WT_annual_add_min = 500;
P.WT_annual_add_frac = 0.6;
P.WI_ub_demand_mult = 1.5;
P.WI_annual_add_min = 800;
P.WI_annual_add_frac = 0.6;
P.enable_price_ar = true;

P.W_train_min = 80;
P.east_B_share = [0.38, 0.33, 0.29];
P.east_C_share = [0.27, 0.35, 0.38];
P.c_hvdc_op    = 12;
P.kappa_region_east = [1.30, 1.10, 0.90];
P.kappa_cluster_west= [1.50, 1.40, 1.30, 1.10];

% ══════════════════════════════════════════════════════════════════════
% ──────────────────────────────────────────────────────────────────────
P.water_percap_west   = [2053, 883, 570, 2754];
P.w_water_west        = [1.119, 0.936, 0.748, 1.300];
P.WUE_west            = [0.35, 0.45, 0.30, 1.10];
P.water_price_west    = [3.5, 3.2, 3.8, 2.5];
P.water_tax_west      = [2.0, 1.5, 1.5, 0.5];
P.enable_water_dim    = true;

% ══════════════════════════════════════════════════════════════════════
% ──────────────────────────────────────────────────────────────────────
% ══════════════════════════════════════════════════════════════════════
P.ieee118_scale = 20;
P.ieee118_bus_west = [5, 12, 23, 38];
P.ieee118_bus_east = [81, 95, 107];
P.tieline_cap = struct();
P.tieline_cap.west_send  = [3000, 2000, 3000, 1500];
P.tieline_cap.east_recv  = [4000, 3000, 2500];
P.use_dc_flow = false;
P.CF_wind_west = [0.22, 0.18, 0.24, 0.16];
P.CF_pv_west   = [0.18, 0.20, 0.19, 0.13];
P.W_infer_min = 100;                  % MW
P.W_infer_max = 20000;
P.K_max = 4;
P.W_train_max = 5000;
P.gamma_min = 0.80;
P.green_export_ratio = 1.5;
P.gamma_max = 2.5;
P.mu_min = 0.50;
P.dt_stor = 4;
P.expand_max = 3.0;
P.expand_max_annual = 0.50;
P.phi_reserve = 0.15;
P.r_min = 0.08;
P.GEC_ratio = 0.80;
% ══════════════════════════════════════════════════════════════════════
% ──────────────────────────────────────────────────────────────────────
P.east_local_green_ratio = [0.25, 0.35, 0.40];
P.east_green_CF = [0.16, 0.28, 0.32];
P.east_green_capex = [6500, 8000, 7500];
P.D_max_migrate = 35;
P.migrate_cap_ratio = 0.30;
P.comm_cost_base    = 0.002;
P.comm_cost_per_ms  = 0.0003;
P.P2_ratio          = 0.90;

P.lambda_GEC = 50;
P.GEC_fraction = 0.85;

P.pi_D_curtail = 15;
P.ratio_A = 0.35;
P.T_backup = 3;

P.eta_ch = 0.95;
P.eta_dis = 0.95;
P.sigma_stor = 0.001;
P.SOC_min_ratio = 0.10;
P.SOC_max_ratio = 0.95;
P.ch_rate = 0.25;

P.W_contract_D = [320, 320, 320, 320];

P.HVDC_cap = [150, 100,  50; ...
              100, 200,  80; ...
              300, 150, 100; ...
               50,  80, 200];
P.HVDC_cap_per_node = P.HVDC_cap;

P.HVDC_from = [1, 2, 3, 4];
P.HVDC_to   = [1, 2, 3];
P.c_hvdc_op = 12;
P.C_trans   = 0.60;
P.C_trans_per_node = [0.40, 0.90, 1.40; ...
                      0.75, 1.00, 1.25; ...
                      0.60, 0.90, 1.20; ...
                      1.00, 0.75, 0.35];
P.C_trans_per_node = P.C_trans_per_node * 1000 * 0.35;


P.d_max_A = 10;
P.d_max_B = 500;                      % ms
P.d_max_C = 86400000;

P.DRO.C_0 = 2.0;
P.DRO.d_dim = 2;
P.DRO.confidence = 0.95;

P.max_iter = 30;
P.enable_tr        = true;
P.tr_kappa0        = 0.3;
P.tr_delta_min     = 0.02;
P.tr_global_every  = 5;
P.recourse_lp      = true;
P.enable_warm_corners = true;
P.lp_engine        = 'sparse';
P.lp_rep_weeks     = 12;
P.east_backup_reserve = 0.8;
P.enable_z_enum    = true;
P.gap_glob_switch  = 0.03;
P.gap_accept       = 0.02;
P.min_glob_iter    = 15;
P.stall_gap_max    = 0.05;
P.lp_mig_share     = 0.3;
P.lp_boff_share    = 0.35;
P.hub_share_max    = 0.5;
P.hub_base_MW      = 400;
P.tol_gap = 0.01;
P.tol_gap_early = 0.02;
P.benders_tol = P.tol_gap;
% ══════════════════════════════════════════════════════════════════════
% ══════════════════════════════════════════════════════════════════════
P.ablation = 'M0';
% ══════════════════════════════════════════════════════════════════════
% ──────────────────────────────────────────────────────────────────────
P.price_sens_west = 0.15;
P.price_sens_east = 0.10;
P.price_base_load_w = 2000;
P.price_base_load_e = 3000;
P.enable_price_response = true;
P.enable_price_spikes   = true;
P.run_calibration = false;
P.calib_trials    = 15;
P.early_stop_win = 3;
P.early_stop_dLB = 0.005;

P.mu_train_max = 1.0;
P.mu_renew_max = 1.0;
P.mu_stor_max = 0.1;
P.alpha0_LR = 0.5;
P.beta_LR = 0.4;
P.n_LR_high = 8;
P.n_LR_mid = 4;
P.n_LR_low = 1;

P.solver = 'gurobi';
P.gurobi_MIPGap = 0.005;
P.gurobi_TimeLimit = 120;
P.n_cores = 4;

P.out_dir = 'simulation_output';
if ~exist(P.out_dir, 'dir'); mkdir(P.out_dir); end
sub_dirs = {'planning_results', 'hourly_operation', 'system_params', ...
            'market_data', 'sensitivity', 'figures'};
for k = 1:length(sub_dirs)
    d = fullfile(P.out_dir, sub_dirs{k});
    if ~exist(d, 'dir'); mkdir(d); end
end

fprintf('       参数初始化完成 | 单位制: 万元/MW/MWh/h\n');
fprintf('       规划期=%d年, 候选西部节点=%d, 东部=%d\n', ...
    P.N_year, P.N_west, P.N_east);
fprintf('       eta_token=%d百万tokens/MWh, lambda_token=%.2f元/千tokens\n', ...
    P.eta_token, P.lambda_token_base);
end
