function t = adapterAdvice(adapters, address, release)
%ADAPTERADVICE Is the packet size of the adapter to this radio as MathWorks advises?
%   1 Gigabit: MTU 1498 for R2026a, whose driver adds two bytes, and 1500 for
%   R2026b, where 1498 is fine as well. 10 Gigabit: 9000. '' means fine or unknown.
%   Source: "Configure Network Settings on Windows Host", R2026a and R2026b.
t = ''; usual = 1500; if strcmp(release, 'R2026a'), usual = 1498; end
net = @(ip) regexprep(ip, '\.\d+$', '');
i = find(strcmp(cellfun(net, {adapters.ip}, 'UniformOutput', false), net(address)), 1);
if isempty(i) || isnan(adapters(i).gbps) || isnan(adapters(i).mtu), return; end
a = adapters(i);
if a.gbps >= 10 && a.mtu < 8000, want = 9000; elseif a.gbps < 10 && a.mtu > usual, want = usual; else, return; end
t = sprintf(['The adapter "%s" has an MTU of %d; MathWorks advises %d. If data gets lost, run this in a command prompt opened as administrator: ' ...
    'netsh interface ipv4 set subinterface "%s" mtu=%d store=persistent'], a.name, a.mtu, want, a.name, want);
end
