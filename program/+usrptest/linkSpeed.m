function gbps = linkSpeed(adapters, address)
%LINKSPEED Speed of the network adapter that a radio is connected to; NaN if unknown.
net = @(ip) regexprep(ip, '\.\d+$', ''); gbps = NaN;
i = find(strcmp(cellfun(net, {adapters.ip}, 'UniformOutput', false), net(address)), 1);
if ~isempty(address) && ~isempty(i), gbps = adapters(i).gbps; end
end
