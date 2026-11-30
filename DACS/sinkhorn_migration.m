function [plan, sk_info] = sinkhorn_migration(supply_j, capacity_i, cost_ji, P)
%
%     min_T <T,C> + ε·H(T)   s.t. T·1=μ, Tᵀ·1=ν
%
%

NJ = numel(supply_j); NI = numel(capacity_i);
eps_reg = 0.05; if isfield(P,'sinkhorn_eps');   eps_reg = P.sinkhorn_eps; end
n_iter  = 60;   if isfield(P,'sinkhorn_iters'); n_iter  = P.sinkhorn_iters; end

mu = max(supply_j(:), 0);  nu = max(capacity_i(:), 0);
M_mu = sum(mu); M_nu = sum(nu);
plan = zeros(NJ, NI);
sk_info = struct('iters',0,'mass',0,'converged',false);
if M_mu < 1e-9 || M_nu < 1e-9; return; end

mass = min(M_mu, M_nu);
a = mu / M_mu;  b = nu / M_nu;

C = cost_ji;  C(~isfinite(C)) = 1e6;
C = C - min(C(:));
K = exp(-C / eps_reg);
K = max(K, 1e-300);

u = ones(NJ,1)/NJ;  v = ones(NI,1)/NI;
for it = 1:n_iter
    u_new = a ./ max(K * v, 1e-300);
    v_new = b ./ max(K' * u_new, 1e-300);
    delta = max(abs(u_new - u)) + max(abs(v_new - v));
    u = u_new; v = v_new;
    if delta < 1e-8; sk_info.converged = true; break; end
end
sk_info.iters = it;
sk_info.u = u;  sk_info.v = v;

plan = diag(u) * K * diag(v) * mass;
plan = max(plan, 0);
sk_info.mass = sum(plan(:));
sk_info.transport_cost = sum(sum(plan .* min(C,1e5)));
p_n = plan / max(sum(plan(:)),1e-12);
sk_info.plan_entropy = -sum(p_n(p_n>0) .* log(p_n(p_n>0)));
end
