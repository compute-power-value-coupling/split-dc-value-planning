function s = fz(v, nofloor)
fs = 14; if isappdata(0, 'pf_fs'); fs = getappdata(0, 'pf_fs'); end
s = v * fs / 8;
if nargin < 2 || ~nofloor; s = max(s, fs); end
end
