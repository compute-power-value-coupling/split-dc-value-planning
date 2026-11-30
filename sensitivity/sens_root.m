function [root, pkg] = sens_root()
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
