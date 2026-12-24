function t = adapterAdvice(adapters, address)
%ADAPTERADVICE Is the packet size of the adapter to this radio as MathWorks advises?
%   1 Gigabit: MTU 1498 (the driver adds two bytes). 10 Gigabit: 9000.
%   Source: "Configure Network Settings on Windows Host", R2026a. '' means fine or unknown.
t = '';
net = @(ip) regexprep(ip, '\.\d+$', '');
i = find(strcmp(cellfun(net, {adapters.ip}, 'UniformOutput', false), net(address)), 1);
if isempty(i) || isnan(adapters(i).gbps) || isnan(adapters(i).mtu), return; end
a = adapters(i);
if a.gbps >= 10 && a.mtu < 8000, want = 9000; elseif a.gbps < 10 && a.mtu > 1498, want = 1498; else, return; end
t = sprintf(['The adapter "%s" has an MTU of %d; MathWorks advises %d. If data gets lost, run this in a command prompt opened as administrator: ' ...
    'netsh interface ipv4 set subinterface "%s" mtu=%d store=persistent'], a.name, a.mtu, want, a.name, want);
end
