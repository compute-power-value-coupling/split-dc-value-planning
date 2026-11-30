function [B0, U] = reach_potential(P)
Dbase = P.comm_delay;
if isfield(P,'comm_delay_base'); Dbase = P.comm_delay_base; end
red  = 0.40; if isfield(P,'route_delay_reduction'); red = P.route_delay_reduction; end
dmax = 20;   if isfield(P,'d_max_B_mig'); dmax = P.d_max_B_mig; end
NI = P.N_west; NJ = P.N_east;
B0 = zeros(NI,NJ); U = zeros(NI,NJ);
fc = 0.5; if isfield(P,'func_compat'); fc = P.func_compat(2,1); end
if fc <= 0; return; end
if fc >= 1; B0 = ones(NI,NJ); return; end
for i = 1:NI
    for j = 1:NJ
        d = Dbase(P.west_hub_idx(i), P.east_hub_idx(j));
        B0(i,j) = d <= dmax;
        U(i,j)  = (~B0(i,j)) && (d*(1-red) <= dmax);
    end
end
end
