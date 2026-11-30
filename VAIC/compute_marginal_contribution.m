%% =========================================================================
%
%    L(x, y, μ) = f(y) + μ_train^T(P_train - W_T)
%                       + μ_renew^T(P_renew - G·CF)
%                       + μ_stor^T(E_soc - E_w)
%
%
%% =========================================================================
function [dQ_dWT, dQ_dG, dQ_dEw] = compute_marginal_contribution(mu_all_scen, scen_weights, scen_data, P)

NI = P.N_west;
N_s = length(mu_all_scen);

dQ_dWT = zeros(NI, 1);
dQ_dG  = zeros(NI, 1);
dQ_dEw = zeros(NI, 1);

for s = 1:N_s
    w_s  = scen_weights(s);
    mu_s = mu_all_scen{s};

    for i = 1:NI
        dQ_dWT(i) = dQ_dWT(i) - w_s * sum(mu_s.train(i, :));
    end

    % ∂g/∂G(i) = -CF(i,t) → ∂Q/∂G(i) = -Σ_t μ_renew(i,t)·CF(i,t)
    if ~isempty(scen_data) && isfield(scen_data{s}, 'CF_renew')
        CF_s = squeeze(scen_data{s}.CF_renew);  % NI×T
        if size(CF_s,1) == NI
            for i = 1:NI
                dQ_dG(i) = dQ_dG(i) - w_s * sum(mu_s.renew(i,:) .* CF_s(i,:));
            end
        end
    end

    for i = 1:NI
        dQ_dEw(i) = dQ_dEw(i) - w_s * sum(mu_s.stor(i, :));
    end
end

T_planning = 52;
dQ_dWT = dQ_dWT * T_planning;
dQ_dG  = dQ_dG  * T_planning;
dQ_dEw = dQ_dEw * T_planning;



end
