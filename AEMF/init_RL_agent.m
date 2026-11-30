%% =========================================================================
%
%
%    [agent, env] = init_RL_agent(P);
%    trainOpts = rlTrainingOptions('MaxEpisodes',200,'StopTrainingCriteria','EpisodeCount');
%    trainingStats = train(agent, env, trainOpts);
%    save('rl_agent_pretrained.mat','agent');
%% =========================================================================
function [agent, env] = init_RL_agent(P)

env = BendersRLEnvironment(P);
obsInfo = getObservationInfo(env);
actInfo = getActionInfo(env);

nObs     = prod(obsInfo.Dimension);   % = 4
nActions = numel(actInfo.Elements);

criticNet = [
    featureInputLayer(nObs, 'Normalization','none', 'Name','obs')
    fullyConnectedLayer(64,       'Name','fc1')
    reluLayer(                    'Name','relu1')
    fullyConnectedLayer(32,       'Name','fc2')
    reluLayer(                    'Name','relu2')
    fullyConnectedLayer(nActions, 'Name','qout')
];
criticDlNet = dlnetwork(criticNet);

critic = rlVectorQValueFunction(criticDlNet, obsInfo, actInfo);

agentOpts = rlDQNAgentOptions(...
    'UseDoubleDQN',             true,   ...
    'TargetUpdateFrequency',    10,     ...
    'ExperienceBufferLength',   2000,   ...
    'MiniBatchSize',            64,     ...
    'DiscountFactor',           0.90);

agentOpts.EpsilonGreedyExploration.Epsilon      = 0.30;
agentOpts.EpsilonGreedyExploration.EpsilonDecay = 0.995;
agentOpts.EpsilonGreedyExploration.EpsilonMin   = 0.05;

agent = rlDQNAgent(critic, agentOpts);

fprintf('[RL-DQN] 智能体初始化完成\n');
fprintf('  观测空间: [%s] %s\n', num2str(obsInfo.Dimension), obsInfo.Name);
fprintf('  动作空间: %d个离散动作\n', numel(actInfo.Elements));
fprintf('  网络: 4→64(ReLU)→32(ReLU)→4, Double DQN, ε=0.30→0.05\n');
end
