function a = parseAdapters(text)
%PARSEADAPTERS Read lines of the form address|MTU|speed|name.
a = struct('ip',{},'mtu',{},'gbps',{},'name',{});
for line = regexp(char(text), '[^\r\n]+', 'match')
    p = strsplit(line{1}, '|');
    if numel(p) < 4 || isempty(regexp(p{1}, '^\d+\.\d+\.\d+\.\d+$', 'once')), continue; end
    s = regexp(p{3}, '([\d.,]+)\s*([GM])bps', 'tokens', 'once'); gbps = NaN;
    if ~isempty(s), gbps = str2double(strrep(s{1}, ',', '.')); if s{2} == 'M', gbps = gbps/1000; end, end
    a(end+1) = struct('ip',p{1}, 'mtu',str2double(p{2}), 'gbps',gbps, 'name',strtrim(p{4})); %#ok<AGROW>
end
end
