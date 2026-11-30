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
