function s = worst(statuses)
%WORST The most serious status in a list ('' for an empty list).
s = '';
for level = {'FAIL','SKIP','WARN','PASS','INFO','N/A'}
    if any(strcmp(statuses, level{1})), s = level{1}; return; end
end
end
