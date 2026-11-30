function w = lz(v)
fs = 14; if isappdata(0, 'pf_fs'); fs = getappdata(0, 'pf_fs'); end
w = v * sqrt(fs / 8);
end
