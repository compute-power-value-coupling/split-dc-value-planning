function C = benchmark_cases()
%% 传统规划基准 CP(由 run_comparison 点名运行, 输出 cmp_CP_conventional/)
%  数据中心按本地负荷配置, 以统一单位算力价值计量, B类时延为30 ms固定门限且路由不可投资,
%  规划不计跨域迁移与B类跨域服务, 逐年近视规划, 不做资产价值反馈与回收闭合; 与其他方案在同一8760 h运行层上评估
C = struct();
C.CP_conventional = struct('plan_value_mode', 'uniform', 'plan_d_max_B', 30, 'enable_route_invest', false, ...
                           'plan_no_migration', true, 'enable_world_model', false, ...
                           'enable_recovery_feedback', false, 'enable_bankability', false);
end
