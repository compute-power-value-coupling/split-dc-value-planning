function [w_ev, wgf_info] = wgf_value_evolution(w_target, w_prev, P, AEMF)
%
%     ρ_{t+1} = argmin_ρ  E(ρ) + W₂²(ρ, ρ_t)/(2τ)
%
%

NI = P.N_west;
w_target = w_target(:);
if nargin < 2 || isempty(w_prev) || numel(w_prev) ~= NI
    w_ev = w_target; wgf_info = struct('tau',0,'mu',0,'cold_start',true); return;
end
w_prev = w_prev(:);

S = zeros(NI, NI);
for jj = 1:P.N_east
    r = zeros(NI,1);
    for ii = 1:NI
        Dji = P.comm_delay(P.east_hub_idx(jj), P.west_hub_idx(ii));
        r(ii) = exp(-Dji/15) * P.HVDC_cap_per_node(ii,jj) ...
                / max(1, sum(P.HVDC_cap_per_node(:,jj)));
    end
    S = S + r * r';
end
S = S - diag(diag(S));
d = sum(S,2); Dm = diag(max(d,1e-9));
L = eye(NI) - Dm^(-0.5) * S * Dm^(-0.5);

step = 0; if isstruct(AEMF)&&isfield(AEMF,'step_intensity'); step=AEMF.step_intensity; end
tau0 = 0.6;  if isfield(P,'wgf_tau0');    tau0 = P.wgf_tau0;    end
mu0  = 0.30; if isfield(P,'wgf_inertia'); mu0  = P.wgf_inertia; end
tau = tau0 / (1 + 2*step);
mu  = mu0  / (1 + step);

w_blend = (1-mu)*w_target + mu*w_prev;
w_ev = (eye(NI) + tau*L) \ w_blend;
w_ev = max(w_ev, 0.15*w_target);

E0 = w_blend' * L * w_blend;
E1 = w_ev'    * L * w_ev;
wgf_info = struct('tau',tau,'mu',mu,'step',step, ...
                  'dirichlet_drop',(E0-E1)/max(E0,1e-9),'cold_start',false);
end
