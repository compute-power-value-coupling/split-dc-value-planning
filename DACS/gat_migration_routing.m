function [route_pref, gat_info] = gat_migration_routing(east_state, west_state, P, h_ctx)
%% GAT-Route — Bipartite Graph Attention for compute-task Migration Routing
%
%
%

NI = P.N_west; NJ = P.N_east;

Q = zeros(NJ, 3);
Q(:,1) = east_state.backlog(:);
Q(:,2) = east_state.urgency(:);
Q(:,3) = east_state.price(:);
zc = @(v)(v-mean(v))/(std(v)+1e-9);
for c=1:3; Q(:,c)=zc(Q(:,c)); end

Kf = zeros(NI, 3);
Kf(:,1) = west_state.green_surplus(:);
Kf(:,2) = -west_state.price(:);
Kf(:,3) = west_state.spare_cap(:);
for c=1:3; Kf(:,c)=zc(Kf(:,c)); end

d_k = 3;
scores = (Q * Kf') / sqrt(d_k);        % NJ×NI
for jj=1:NJ
    for ii=1:NI
        Dji = P.comm_delay(P.east_hub_idx(jj), P.west_hub_idx(ii));
        scores(jj,ii) = scores(jj,ii) - 0.05*Dji;
        if isfield(west_state,'reachable') && ~west_state.reachable(ii,jj)
            scores(jj,ii) = -inf;
        end
    end
end
scores = scores - max(scores,[],2);
E = exp(scores); E(isnan(E))=0;
route_pref = E ./ max(sum(E,2),1e-9);

gat_info = struct();
gat_info.scores = scores;
gat_info.route_pref = route_pref;
gat_info.entropy = -sum(route_pref.*log(route_pref+1e-9),2);
end
