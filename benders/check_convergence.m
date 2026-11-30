%% =========================================================================
%% =========================================================================
function [converged, early_stop] = check_convergence(LB_hist, UB_hist, gap_hist, iter, P)

converged = false;
early_stop = false;

if gap_hist(end) < P.tol_gap
    converged = true;
    return;
end

if iter > P.early_stop_win
    LB_recent = LB_hist(end-P.early_stop_win:end);
    dLB_rate = abs(LB_recent(end) - LB_recent(1)) / max(abs(LB_recent(end)), 1);
    if dLB_rate < P.early_stop_dLB && gap_hist(end) < P.tol_gap_early
        early_stop = true;
    end
end
end
