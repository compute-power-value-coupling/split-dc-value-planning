%% =========================================================================
%
%
%
%    a=1: keep_fraction=1.0  a=2: keep_fraction=0.8
%    a=3: keep_fraction=0.6  a=4: keep_fraction=0.5
%
%    R = -gap_new/gap_old + conv_bonus × I(gap<tol) - time_penalty×(4-a)
%
%    env = BendersRLEnvironment(P);
%    agent = createDQNAgent(env);
%    [agent, trainingStats] = train(agent, trainOpts);
%% =========================================================================
classdef BendersRLEnvironment < rl.env.MATLABEnvironment

    properties
        P
        CurrentGap = 0.5
        PrevGap    = 0.5
        CurrentCuts = 0
        EpsRatio   = 1.0
        IterProgress = 0
        MaxCuts    = 30
        StepCount  = 0
        MaxSteps   = 15
    end

    properties (Access = protected)
        IsDone = false
    end

    methods
        function env = BendersRLEnvironment(P)
            obsInfo = rlNumericSpec([4 1], ...
                'LowerLimit', zeros(4,1), ...
                'UpperLimit', ones(4,1));
            obsInfo.Name        = 'Benders状态';
            obsInfo.Description = '[gap_norm, cuts_norm, eps_ratio, iter_prog]';

            actInfo = rlFiniteSetSpec({1,2,3,4});
            actInfo.Name = 'keep_fraction_idx';

            env = env@rl.env.MATLABEnvironment(obsInfo, actInfo);
            env.P = P;
        end

        function [obs, reward, isDone, info] = step(env, action)
            % action ∈ {1,2,3,4} → keep_fraction
            keep_fracs = [1.0, 0.8, 0.6, 0.5];
            keep = keep_fracs(action);

            gap_improve_factor = 0.3 + 0.4 * keep;
            new_gap = env.CurrentGap * (1 - gap_improve_factor * 0.25 + 0.05*randn());
            new_gap = max(0, min(1, new_gap));

            tol = env.P.tol_gap;
            gap_ratio = new_gap / max(env.CurrentGap, 1e-6);
            reward = (1 - gap_ratio) * 10;
            if new_gap < tol; reward = reward + 5; end
            time_save = (1 - keep) * 0.5;
            reward = reward + time_save;

            env.PrevGap     = env.CurrentGap;
            env.CurrentGap  = new_gap;
            env.CurrentCuts = min(env.MaxCuts, env.CurrentCuts + 1);
            env.StepCount   = env.StepCount + 1;
            env.IterProgress = env.StepCount / env.MaxSteps;

            isDone = (new_gap < tol) || (env.StepCount >= env.MaxSteps);
            env.IsDone = isDone;

            obs  = getObs(env);
            info = struct('gap', new_gap, 'keep_frac', keep);
        end

        function obs = reset(env)
            env.CurrentGap   = 0.4 + 0.3*rand();
            env.PrevGap      = env.CurrentGap;
            env.CurrentCuts  = round(5 + 10*rand());
            env.EpsRatio     = 0.8 + 0.4*rand();
            env.IterProgress = 0;
            env.StepCount    = 0;
            env.IsDone       = false;
            obs = getObs(env);
        end
    end

    methods (Access = private)
        function obs = getObs(env)
            obs = [min(1, env.CurrentGap);
                   env.CurrentCuts / env.MaxCuts;
                   min(1, env.EpsRatio);
                   env.IterProgress];
        end
    end
end
