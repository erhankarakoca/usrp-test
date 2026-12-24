function radios = findsdru(which, options)
%FINDSDRU Virtual stand-in: lists the radios on the simulated bench.
arguments
    which = ''
    options.StatusOnly (1,1) logical = true
end
fprintf('Checking radio connections...\n');
b = VirtualBench.current;
if isempty(char(which)), r = search(b); else, r = b.Radios(b.lookUp(which, which)); end
if isempty(r)
    if isempty(char(which)), s = 'No devices found'; else, s = 'Not responding'; end
    radios = struct('Platform','','IPAddress','','SerialNum','','Status',s);
    return
end
status = {r.Status};
if options.StatusOnly, status(strcmp(status,'Not compatible')) = {'Success'}; end   % the quick search does not check firmware
serial = {r.Serial}; serial(strcmp({r.Status},'Not compatible')) = {''};          % the driver cannot read it then (UHD source, x300_eth_mgr.cpp)
radios = struct('Platform',{r.Platform},'IPAddress',{r.Address},'SerialNum',serial,'Status',status);
end
