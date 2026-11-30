function x = wm_feat(D, eta, mix, cur, pm, K, kbar)
s = zeros(7,1);
for a = 1:6
    s(a) = log(1 + max(0, K(a)) / (max(D,1) * max(kbar(a),1e-9)));
end
s(7) = log(1 + max(0, K(7)));
x = [log(max(D,1)); log(max(eta,1)); mix; cur; pm; s];
end
