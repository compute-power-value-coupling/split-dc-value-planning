function rebuild_all_reports()
rebuild_reports('simulation_output');
C = comparison_cases(); f = fieldnames(C);
for k = 1:numel(f); rebuild_reports(['cmp_' f{k}]); end
compare_cases();
end
