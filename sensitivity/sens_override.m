function ov = sens_override(p, lev, P0)
ov = struct();
switch p
    case 'disc'
        ov.r_min = lev;
    case 'stor'
        ov.C_stor = P0.C_stor * lev;
    case 'comp'
        ov.C_train_fix = P0.C_train_fix * lev;
        ov.C_infer_fix = P0.C_infer_fix * lev;
        ov.C_gpu_annual = P0.C_gpu_annual * lev;
    case 'green'
        ov.C_renew_wind = P0.C_renew_wind * lev;
        ov.C_renew_pv = P0.C_renew_pv * lev;
    case 'demand'
        ov.growth_scale = lev;
    case 'token'
        ov.eta_token_gr_schedule = P0.eta_token_gr_schedule * lev;
        ov.eta_token_gr = P0.eta_token_gr * lev;
    otherwise
        error('sens:param', '未知参数: %s', p);
end
end
