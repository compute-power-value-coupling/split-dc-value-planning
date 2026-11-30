function R = reach_matrix(P, z)
NI = P.N_west; NJ = P.N_east;
dmax = 20; if isfield(P,'d_max_B_mig'); dmax = P.d_max_B_mig; end
if nargin < 2 || isempty(z); z = ones(NI,1); end
R = zeros(NI, NJ);
fc = 0.5; if isfield(P,'func_compat'); fc = P.func_compat(2,1); end
if fc <= 0; return; end
ungated = fc >= 1;
for i = 1:NI
    if z(i) < 0.5; continue; end
    for j = 1:NJ
        R(i,j) = ungated || P.comm_delay(P.west_hub_idx(i), P.east_hub_idx(j)) <= dmax;
    end
end
end
