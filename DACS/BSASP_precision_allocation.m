%% =========================================================================
%
%
%
%% =========================================================================
function precisions = BSASP_precision_allocation(scenarios, iter, P, current_gap, gbr_model)

N_s = scenarios.N_scen;
precisions = cell(N_s, 1);

if iter <= 3
    for s = 1:N_s; precisions{s} = 'high'; end
    return;
end

cf_global_mean  = mean(scenarios.cf_combined(:));
price_global_mean = mean(scenarios.price_west(:));
X_feat = zeros(N_s, 5);   % [CF_std, CF_dev, price_dev, demand_dev, extreme_frac]

for s = 1:N_s
    cf_s = scenarios.cf_combined(s,:);
    X_feat(s,1) = std(cf_s);
    X_feat(s,2) = abs(mean(cf_s) - cf_global_mean);
    p_s = mean(scenarios.price_west(s,:),'all');
    X_feat(s,3) = max(0, p_s - price_global_mean)/max(1,price_global_mean);
    if isfield(scenarios,'demand_factor')
        X_feat(s,4) = abs(scenarios.demand_factor(s) - 1);
    end
    X_feat(s,5) = sum(cf_s < 0.08) / max(1,length(cf_s));
end

if nargin >= 5 && ~isempty(gbr_model) && isa(gbr_model,'RegressionEnsemble')
    risk_score = predict(gbr_model, X_feat);
else
    risk_score = 0.30*X_feat(:,1)/max(eps,max(X_feat(:,1))) ...
               + 0.25*X_feat(:,2)/max(eps,max(X_feat(:,2))) ...
               + 0.20*X_feat(:,3) ...
               + 0.15*X_feat(:,4) ...
               + 0.10*X_feat(:,5);
end
risk_score = risk_score(:);
risk_score = (risk_score - min(risk_score)) / max(eps, max(risk_score)-min(risk_score));

gap_factor = 0;
if nargin >= 4 && isnumeric(current_gap)
    gap_factor = min(1.0, current_gap / 0.10);
    if current_gap < 0.02
        for s=1:N_s; precisions{s}='low'; end; return;
    elseif current_gap < 0.05
        for s=1:N_s; precisions{s}='mid'; end; return;
    end
end

progress = min(1.0, (iter-3)/20);
n_high = max(1, round(N_s * (0.40 - 0.15*progress + 0.15*gap_factor)));
n_mid  = max(1, round(N_s * (0.35 + 0.10*progress)));
n_low  = max(0, N_s - n_high - n_mid);

[~, sorted_idx] = sort(risk_score,'descend');
for k = 1:N_s
    s = sorted_idx(k);
    if     k <= n_high;           precisions{s} = 'high';
    elseif k <= n_high + n_mid;   precisions{s} = 'mid';
    else;                         precisions{s} = 'low';
    end
end
end


%% =========================================================================
%
%% =========================================================================
function gbr_model = train_BSASP_GBR(X_history, Y_history)

if size(X_history,1) < 5
    gbr_model = [];
    return;
end

template = templateTree('MaxNumSplits', 4, 'MinLeafSize', 2);
try
    gbr_model = fitrensemble(X_history, Y_history, ...
        'Method',           'LSBoost', ...
        'NumLearningCycles', 50, ...
        'Learners',          template, ...
        'LearnRate',         0.10, ...
        'CrossVal',          'off');
    fprintf('  [BSASP-GBR] 模型训练完成：%d样本, MSE=%.4f\n', ...
        size(X_history,1), resubLoss(gbr_model));
catch ME
    warning('GBR训练失败(%s)，使用启发式兜底', ME.message);
    gbr_model = [];
end
end
