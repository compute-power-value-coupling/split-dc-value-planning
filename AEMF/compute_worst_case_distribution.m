%% =========================================================================
%  
%  
%  
%  
%  
%% =========================================================================
function [P_worst, Q_worst] = compute_worst_case_distribution(Q_scen, pi_nominal, epsilon_1, scen_feat)
%
%  max  Σ_s p_s × Q_s
%       p_s ≥ 0
%

N_s = length(Q_scen);
Q_scen     = Q_scen(:);
pi_nominal = pi_nominal(:);

f_obj = [-Q_scen; zeros(N_s,1)];   % [−Q; 0]

Aeq = [ones(1,N_s), zeros(1,N_s)];
beq = 1;

% (1) p_s - d_s ≤ π_s   → d_s ≥ p_s - π_s
A1 = [eye(N_s), -eye(N_s)];
b1 = pi_nominal;
% (2) -p_s - d_s ≤ -π_s  → d_s ≥ π_s - p_s
A2 = [-eye(N_s), -eye(N_s)];
b2 = -pi_nominal;
A3 = [zeros(1,N_s), ones(1,N_s)];
b3 = 2 * epsilon_1;

A_ineq = [A1; A2; A3];
b_ineq = [b1; b2; b3];

if nargin >= 4 && ~isempty(scen_feat)
    feat = scen_feat(:);
    feat_mean = sum(pi_nominal .* feat);
    feat_std  = max(std(feat), 1e-6);
    A_ineq = [A_ineq;
              [feat',  zeros(1,N_s)];   % Σp×feat ≤ μ+2σ
              [-feat', zeros(1,N_s)]];  % -Σp×feat ≤ -(μ-2σ)
    b_ineq = [b_ineq;
              feat_mean + 2*feat_std;
              -(feat_mean - 2*feat_std)];
end

lb = zeros(2*N_s, 1);
ub = ones(2*N_s, 1);

opts = optimoptions('linprog','Display','off','Algorithm','dual-simplex');
try
    [x_opt, ~, exitflag] = linprog(f_obj, A_ineq, b_ineq, Aeq, beq, lb, ub, opts);
catch
    exitflag = -1;
end

if exitflag > 0 && ~isempty(x_opt)
    P_worst = max(0, x_opt(1:N_s));
    P_worst = P_worst / sum(P_worst);
else
    P_worst = pi_nominal;
    budget  = min(0.5, 2*epsilon_1);
    [~, idx_asc] = sort(Q_scen,'ascend');
    remaining = budget; lo = 1; hi = N_s;
    while remaining > 1e-9 && lo < hi
        s_lo = idx_asc(lo); s_hi = idx_asc(hi);
        t = min([remaining, P_worst(s_lo)]);
        if t <= 1e-12; lo = lo+1; hi = hi-1; continue; end
        P_worst(s_lo) = P_worst(s_lo) - t;
        P_worst(s_hi) = P_worst(s_hi) + t;
        remaining = remaining - t;
        if P_worst(s_lo) <= 1e-9; lo = lo+1; end
    end
    P_worst = max(0,P_worst)/sum(P_worst);
end

Q_worst = sum(P_worst .* Q_scen);
end
