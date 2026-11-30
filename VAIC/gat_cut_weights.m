function [w_att, att_info] = gat_cut_weights(w_local, P, x_sol, SKU, AEMF, year)
%% GAT-VAIC — Graph Attention for Value-Aware Cut weight generation
%
%
%

NI = P.N_west;
d_model = 6;
n_head  = 3;

H = zeros(NI, d_model);
CF = 0.19*ones(NI,1);
if isfield(P,'CF_wind_west')&&isfield(P,'CF_pv_west')
    CF = (P.CF_wind_west(:)+P.CF_pv_west(:))/2;
end
kap = P.kappa_cluster_west(:);
del = P.delta_comm(:);
wd  = ones(NI,1); if isfield(P,'w_water_west'); wd = P.w_water_west(:); end
dem_share = P.W_contract_D(:) / max(1, sum(P.W_contract_D));
unc = ones(NI,1); if isstruct(AEMF)&&isfield(AEMF,'epsilon_1'); unc = unc*AEMF.epsilon_1; end
zc = @(v) (v - mean(v)) / (std(v)+1e-9);
H(:,1)=zc(w_local(:)); H(:,2)=zc(CF); H(:,3)=zc(kap);
H(:,4)=zc(del);        H(:,5)=zc(dem_share); H(:,6)=zc(unc);

head_proj = { [1 0 0 0 1 0; 0 0 0 0 1 0; 1 0 0 0 0 0],  ...
              [0 1 1 0 0 0; 0 1 1 0 0 0; 0 1 0 0 0 0],  ...
              [0 0 0 1 0 1; 0 0 0 1 0 1; 0 0 0 0 0 1] };
d_k = 2;
att_stack = zeros(NI, NI, n_head);
v_out = zeros(NI, n_head);
for hh = 1:n_head
    Wq = head_proj{hh}(1,:); Wk = head_proj{hh}(2,:); Wv = head_proj{hh}(3,:);
    Q = H * diag(Wq);  K = H * diag(Wk);  V = H * Wv';
    scores = (Q * K') / sqrt(d_k);
    scores = scores - max(scores,[],2);
    E = exp(scores); Att = E ./ sum(E,2);
    att_stack(:,:,hh) = Att;
    v_out(:,hh) = Att * V;
end
v_fused = mean(v_out, 2);

beta_att = 0.25;
v_fused_pos = v_fused - min(v_fused) + 0.1;
v_fused_norm = v_fused_pos / mean(v_fused_pos);
w_att = w_local(:) .* ((1-beta_att) + beta_att * v_fused_norm);
w_att = max(w_att, 0.1 * w_local(:));

att_info = struct();
att_info.att_matrix = mean(att_stack, 3);
att_info.head_att = att_stack;
att_info.w_shift = w_att - w_local(:);
att_info.v_fused = v_fused_norm;
end
