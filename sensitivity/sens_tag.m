function t = sens_tag(p, lev, s)
t = sprintf('%s_%s_%s', p, strrep(sprintf('%.2f', lev), '.', 'p'), s);
end
