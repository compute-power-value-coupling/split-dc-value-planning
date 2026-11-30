function [growth_embed, tg_info] = tempgraph_encode(hist_demand, year, P, prev_embed)
%% TempGraph — Temporal Graph Encoding of stepwise compute growth
%
%
%

m = 4;
if nargin < 4 || isempty(prev_embed); prev_embed = zeros(m,1); end

if isvector(hist_demand); d = hist_demand(:); else; d = mean(hist_demand,2); end
d = d(~isnan(d)); if numel(d)<2; d=[1;1]; end
level = d(end);
velocity = (d(end)-d(max(1,end-1)));
if numel(d)>=3; accel = d(end)-2*d(end-1)+d(end-2); else; accel=0; end
vol = std(d(max(1,end-4):end));

phi = [level; velocity; accel; vol];
phi = phi ./ (abs(phi)+1);

hist_vel = mean(abs(diff(d)));
step_intensity = min(1, abs(velocity) / (hist_vel+1e-6) / 3);
g = 0.3 + 0.5 * step_intensity;

growth_embed = (1-g)*prev_embed + g*phi;

tg_info = struct();
tg_info.step_intensity = step_intensity;
tg_info.gate = g;
tg_info.velocity = velocity;
tg_info.accel = accel;
tg_info.eps_modulation = 1 + 0.5*step_intensity;
end
