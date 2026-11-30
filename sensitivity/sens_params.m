function SP = sens_params(mode)
if nargin < 1 || isempty(mode); mode = 'expost'; end
SP = struct();
switch mode
    case 'expost'
        SP.disc  = struct('name', 'Discount rate', 'levels', [0.06 0.10], 'rel', false, 'base', 0.08);
        SP.stor  = struct('name', 'Storage cost',  'levels', [0.8 1.2],   'rel', true,  'base', 1.0);
        SP.comp  = struct('name', 'Computing cost', 'levels', [0.8 1.2],   'rel', true,  'base', 1.0);
        SP.green = struct('name', 'Green power cost', 'levels', [0.8 1.2],   'rel', true,  'base', 1.0);
    case 'replan'
        SP.demand = struct('name', 'Demand growth', 'levels', [0.8 1.2],   'rel', true,  'base', 1.0);
        SP.token  = struct('name', 'Token efficiency growth', 'levels', [0.8 1.2],   'rel', true,  'base', 1.0);
        SP.stor   = struct('name', 'Storage cost',  'levels', [0.8 1.2],   'rel', true,  'base', 1.0);
        SP.disc   = struct('name', 'Discount rate', 'levels', [0.06 0.10], 'rel', false, 'base', 0.08);
    otherwise
        error('sens:mode', '未知模式: %s (可选 expost / replan)', mode);
end
end
