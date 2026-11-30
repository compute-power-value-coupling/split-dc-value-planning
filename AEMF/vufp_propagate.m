function [w_field, unc_field, info] = vufp_propagate(w_local, unc_local, P, state, AEMF, year)
%% VUFP — Value-Uncertainty Field Propagation on the Compute-Power Graph
%
%
%        w^{(l+1)}_i = (1-α) w^{(l)}_i + α Σ_j ã_{j→i} w^{(l)}_j
%        u^{(l+1)}_i = (1-α) u^{(l)}_i + α Σ_j ã_{j→i} (u^{(l)}_j · κ_unc)
%

NI = P.N_west; NJ = P.N_east; N = NI + NJ;

A = zeros(N, N);
D0 = 15;
OD = zeros(NJ, NI);
if isstruct(AEMF) && isfield(AEMF,'migration_OD_prev')
    OD = AEMF.migration_OD_prev;
end
use_prior = (sum(OD(:)) < 1);
for jj = 1:NJ
    for ii = 1:NI
        Dji = P.comm_delay(P.east_hub_idx(jj), P.west_hub_idx(ii));
        reach = exp(-Dji / D0);
        hvdc = P.HVDC_cap_per_node(ii, jj) / max(1, sum(P.HVDC_cap_per_node(:,jj)));
        if use_prior
            migr = 1 / NI;
        else
            migr = OD(jj, ii) / max(1, sum(OD(jj, :)));
        end
        A(NI + jj, ii) = reach * hvdc * migr;
    end
end
rowsum = sum(A, 2);
A_norm = A ./ max(rowsum, 1e-9);

mig_maturity = 0;
if ~use_prior; mig_maturity = min(1, sum(OD(:)) / (1e4 * year)); end
L_hops = 1 + round(2 * mig_maturity);
alpha  = 0.03 + 0.05 * mig_maturity;
kappa_unc = 0.6;

w_vec = zeros(N, 1); w_vec(1:NI) = w_local(:);
if isfield(AEMF,'east_value_proxy') && numel(AEMF.east_value_proxy)>=NJ
    w_vec(NI+1:end) = AEMF.east_value_proxy(:);
else
    w_vec(NI+1:end) = mean(w_local) * ones(NJ,1);
end
u_vec = zeros(N,1);
if numel(unc_local) >= N; u_vec = unc_local(:);
else; u_vec(:) = mean(unc_local); end

w0 = w_vec; u0 = u_vec;
for l = 1:L_hops
    msg_w = A_norm * w_vec;
    msg_u = A_norm * u_vec;
    w_vec = (1-alpha)*w_vec + alpha*msg_w;
    u_vec = (1-alpha)*u_vec + alpha*kappa_unc*msg_u;
end

w_field   = max(w_vec(1:NI), 0.1*w0(1:NI));
unc_field = u_vec;
info = struct();
info.A_norm = A_norm;
info.L_hops = L_hops;
info.alpha  = alpha;
info.mig_maturity = mig_maturity;
info.spectral_radius = max(abs(eig(A_norm)));
info.w_shift = w_field - w0(1:NI);
end
