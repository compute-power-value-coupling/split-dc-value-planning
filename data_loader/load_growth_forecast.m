%% =========================================================================
%  
%  
%% =========================================================================
function growth_forecast = load_growth_forecast(P)

growth_forecast = [
    0.45;
    0.40;
    0.38;
    0.42;
    0.35;
    0.28;
    0.22;
    0.18;
    0.14;
    0.11;
    0.09;
    0.07;
    0.06;
    0.05;
    0.04
];
if isfield(P, 'growth_scale') && ~isempty(P.growth_scale)
    growth_forecast = growth_forecast * P.growth_scale;
end

if length(growth_forecast) ~= P.N_year
    error('growth_forecast长度(%d)与规划期(%d)不一致', ...
        length(growth_forecast), P.N_year);
end

cum_growth = prod(1 + growth_forecast);
fprintf('       增长预测: Y1=%.0f%%, Y7=%.0f%%, Y15=%.0f%% | 15年累积=%.0f倍\n', ...
    growth_forecast(1)*100, growth_forecast(7)*100, growth_forecast(end)*100, cum_growth);
end
