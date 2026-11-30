%% =========================================================================
%
%% =========================================================================
function mu_new = lagrange_update(mu, solW, x_sol, scen_s, r_viol, lr_k, P, UB, LB)
if nargin < 8 || isempty(UB); UB = 0;    end
if nargin < 9 || isempty(LB); LB = -1e6; end

NI = P.N_west;
T  = P.T;

g_train = solW.P_train - repmat(x_sol.W_T(:), 1, T);
g_renew = solW.P_renew - repmat(x_sol.G(:),   1, T) .* squeeze(scen_s.CF_renew);
g_stor  = solW.E_soc(:, 1:T) - repmat(x_sol.E_w(:), 1, T);

gap_val  = max(abs(UB(1) - LB(1)), 1e-3);
g_norm2  = sum(g_train(:).^2) + sum(g_renew(:).^2) + sum(g_stor(:).^2);
alpha_k  = 0.7 * gap_val / max(g_norm2, 1e-6);
alpha_k  = max(1e-5, min(alpha_k, P.alpha0_LR(1)));
alpha_k  = min(alpha_k, 1.0 / max(sqrt(g_norm2), 1.0));

mu_new = mu;
mu_new.train = max(0, min(P.mu_train_max, mu.train + alpha_k .* g_train));
mu_new.renew = max(0, min(P.mu_renew_max, mu.renew + alpha_k .* g_renew));
mu_new.stor  = max(0, min(P.mu_stor_max,  mu.stor  + alpha_k .* g_stor));
end
