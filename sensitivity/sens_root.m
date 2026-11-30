function [root, pkg] = sens_root()
%% 定位 v8 工程根目录(含 main_15year_simulation.m)
%  本程序包位于代码包根目录下的 sensitivity/
pkg = fileparts(mfilename('fullpath'));
cand = {pkg, fileparts(pkg)};
for k = 1:numel(cand)
    if exist(fullfile(cand{k}, 'main_15year_simulation.m'), 'file') == 2
        root = cand{k}; return;
    end
end
error('sens:root', ['未找到 main_15year_simulation.m。请保持 sensitivity 文件夹位于代码包根目录下, ' ...
       '当前程序位置: %s'], pkg);
end
