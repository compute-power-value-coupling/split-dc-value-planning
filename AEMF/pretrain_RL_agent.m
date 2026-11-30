%% =========================================================================
%
%
%    P = init_parameters();
%% =========================================================================
function pretrain_RL_agent(P, n_episodes)
if nargin < 2; n_episodes = 500; end

fprintf('================================================================\n');
fprintf('  DQN智能体离线预训练 (%d轮)\n', n_episodes);
fprintf('================================================================\n');

addpath(fileparts(mfilename('fullpath')));

[agent, env] = init_RL_agent(P);

trainOpts = rlTrainingOptions(...
    'MaxEpisodes',          n_episodes, ...
    'MaxStepsPerEpisode',   15, ...
    'ScoreAveragingWindowLength', 50, ...
    'StopTrainingCriteria', 'EpisodeCount', ...
    'Verbose',              true, ...
    'Plots',                'none', ...
    'SaveAgentCriteria',    'EpisodeReward', ...
    'SaveAgentValue',       -0.05);

fprintf('\n开始训练...\n');
trainingStats = train(agent, env, trainOpts);

save('rl_agent_pretrained.mat', 'agent', 'trainingStats');
fprintf('\n[预训练完成] 模型已保存: rl_agent_pretrained.mat\n');
fprintf('  训练轮数: %d\n', n_episodes);
fprintf('  最终平均奖励: %.4f\n', mean(trainingStats.EpisodeReward(end-50:end)));
end
