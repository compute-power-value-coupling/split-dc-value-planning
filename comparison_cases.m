function C = comparison_cases()
C = struct();
C.S1_AHGF = struct('plan_value_mode','uniform', 'plan_d_max_B',30, 'enable_route_invest',false);
C.S2_PO_VFS_FBR   = struct('value_model','power_only');
C.S3_AFZ_VFS_SHAP       = struct('value_model','shapley');
C.S4_MRP    = struct('enable_world_model',false);
C.S5_WM          = struct('wm_mode','no_value', 'force_step',0);
end
