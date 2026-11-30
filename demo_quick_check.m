function demo_quick_check(scheme)
%% DEMO_QUICK_CHECK  Quick test of the installation with the released results.
%  demo_quick_check              % checks dependencies, re-runs the operating layer of the
%                                % proposed approach and redraws the main-text figures
%  demo_quick_check('S4_MRP')    % the same check for another scheme folder (cmp_<scheme>/)
%
%  Prerequisite: download the results archive (Zenodo, see README) and copy its folders
%  (simulation_output/, cmp_*/) into the repository root.
%  Step 1 checks MATLAB toolboxes, YALMIP, Gurobi and MATPOWER.
%  Step 2 holds the realised 15-year investment of the scheme fixed and re-runs the
%  8,760-h operating layer of every year; the re-computed cumulative NPV must equal the
%  reported value (701.8 x 10^8 CNY for the proposed approach).
%  Step 3 redraws the main-text simulation figures from the saved results.
if nargin < 1 || isempty(scheme); scheme = 'Proposed'; end
root = fileparts(mfilename('fullpath'));
old = cd(root); c = onCleanup(@() cd(old));

fprintf('\n=== Step 1/3: dependencies ===\n');
ok = true;
tb = {'Optimization Toolbox', 'optimization_toolbox'; 'Deep Learning Toolbox', 'neural_network_toolbox'; ...
      'Statistics and Machine Learning Toolbox', 'statistics_toolbox'};
for k = 1:size(tb, 1)
    f = license('test', tb{k, 2}) == 1; ok = ok && f;
    fprintf('  %-42s %s\n', tb{k, 1}, yn_(f));
end
f = exist('yalmip', 'file') > 0;  ok = ok && f; fprintf('  %-42s %s\n', 'YALMIP', yn_(f));
f = exist('case118', 'file') > 0; ok = ok && f; fprintf('  %-42s %s\n', 'MATPOWER (case118)', yn_(f));
f = exist('gurobi', 'file') > 0;  fprintf('  %-42s %s\n', 'Gurobi (optional, faster)', yn_(f));
if ~ok
    warning('demo:deps', 'Some dependencies were not detected; if the steps below fail, install them (see README, Installation).');
end

if strcmp(scheme, 'Proposed'); d = 'simulation_output'; else; d = ['cmp_' scheme]; end
ck = fullfile(root, d, 'checkpoint', 'ckpt_latest.mat');
if exist(ck, 'file') ~= 2
    error('demo:data', ['Saved results not found: %s\nDownload the results archive from Zenodo ' ...
          'and copy its folders into %s'], ck, root);
end

fprintf('\n=== Step 2/3: re-run the operating layer of %s (15 years x 8,760 h) ===\n', scheme);
addpath(fullfile(root, 'robustness'));
t0 = tic;
run_oos_evaluation('replay', {scheme});
fprintf('  Expected: the re-run cumulative NPV equals the original value (console line "原累计NPV ... | 运行层重跑 ...").\n');
fprintf('  Step 2 finished in %.1f min.\n', toc(t0) / 60);

fprintf('\n=== Step 3/3: redraw main-text figures from %s ===\n', d);
t0 = tic;
plot_paper_figures(d, false);
fprintf('  Figures written to %s\n', fullfile(root, d, 'paper_figs'));
fprintf('  Step 3 finished in %.1f min.\n', toc(t0) / 60);
fprintf('\nDemo completed.\n');
end

function s = yn_(f)
if f; s = 'found'; else; s = 'MISSING'; end
end
