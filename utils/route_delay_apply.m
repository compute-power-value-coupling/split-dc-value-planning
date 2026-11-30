function D = route_delay_apply(P, rt)
D = P.comm_delay_base;
red = 0.4; if isfield(P,'route_delay_reduction'); red = P.route_delay_reduction; end
if isempty(rt); return; end
for i = 1:P.N_west
    for j = 1:P.N_east
        if rt(i,j) > 0.5
            a = P.west_hub_idx(i); b = P.east_hub_idx(j);
            D(a,b) = P.comm_delay_base(a,b) * (1 - red);
            D(b,a) = D(a,b);
        end
    end
end
end
