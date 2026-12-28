function found = parseFound(text)
%PARSEFOUND The radios in the output of uhd_find_devices.
found = struct('Platform',{},'IPAddress',{},'SerialNum',{},'Status',{});
parts = regexp(char(text), 'UHD Device \d+', 'split');
for p = parts(2:end)
    platform = value(p{1}, 'product'); type = value(p{1}, 'type');
    if isempty(platform), platform = upper(type); if strcmp(type, 'x300'), platform = 'X310'; end, end
    found(end+1) = struct('Platform',platform, 'IPAddress',value(p{1}, 'addr'), 'SerialNum',value(p{1}, 'serial'), 'Status','Success'); %#ok<AGROW>
end
end

function v = value(text, name)
v = regexp(text, ['^[ \t]*' name ':[ \t]*([^\s]*)'], 'tokens', 'once', 'lineanchors');
if isempty(v), v = ''; else, v = v{1}; end
end
