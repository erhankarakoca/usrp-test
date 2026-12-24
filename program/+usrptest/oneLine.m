function t = oneLine(t)
%ONELINE An error message as one readable line, without links.
t = regexprep(char(t), '<[^>]*>', ' ');
t = strtrim(regexprep(t, '\s+', ' '));
if numel(t) > 260, t = [t(1:257) '...']; end
end
