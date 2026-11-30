function [root, pkg] = robustness_root()
%% 定位代码包根目录(含 main_15year_simulation.m); 本文件夹位于根目录下的 robustness/
pkg = fileparts(mfilename('fullpath'));
cand = {fileparts(pkg), pkg};
for k = 1:numel(cand)
    if exist(fullfile(cand{k}, 'main_15year_simulation.m'), 'file') == 2
        root = cand{k}; return;
    end
end
error('robustness:root', '未找到 main_15year_simulation.m, 请保持 robustness 文件夹位于代码包根目录下。当前位置: %s', pkg);
end
