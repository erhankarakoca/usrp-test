function check_facts
%CHECK_FACTS What the tool learns from a Windows with Turkish settings.
addpath(getenv('USRP_PROGRAM')); fprintf('numbers in this Windows: %s, language %s\n', evalc('!powershell -NoProfile -Command "(1.5).ToString()"'), get(0,'Language'));
f = usrptest.windowsFacts(); disp(struct2table(f.adapters, 'AsArray', true));
assert(~isempty(f.adapters), 'No network adapter was read.');
assert(~any(isnan([f.adapters.mtu])) && ~any(isnan([f.adapters.gbps])), 'A number was not read.');
want = getenv('USRP_CABLE'); names = {f.adapters.name};
for n = [names {want}], fprintf('%-30s %s\n', n{1}, mat2str(double(n{1}))); end
assert(any(strcmp(names, want)), 'The Turkish adapter name was not read correctly.');
end
