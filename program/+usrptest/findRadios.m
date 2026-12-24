function findRadios(log, can, settings)
%FINDRADIOS Put every connected USRP with its serial number and condition into log.radios.
try
    found = usrptest.search(log); list = usrptest.uniqueRadios(found);
    % The driver stops searching as soon as the first freshly plugged B210
    % answers, so look again until no further radio turns up.
    for again = 1:4
        pause(settings.searchAgain);
        found = [found(:); reshape(usrptest.search(log), [], 1)]; more = usrptest.uniqueRadios(found);
        if numel(more) == numel(list), break; end
        list = more;
    end
    lines = arrayfun(@(q) sprintf('%s | %s | %s | %s', q.Platform, q.IPAddress, q.SerialNum, q.Status), found, 'UniformOutput', false);
    log.keep('findsdru', strjoin(lines(:).', newline));
catch e
    log.keep('findsdru', e);
    log.add('', 'Connection', 0, 'FAIL', 'The search for radios failed', ...
        ['If a VPN is on, switch it off and try again. MATLAB said: ' usrptest.oneLine(e.message)]);
    return
end
windows = usrptest.windowsFacts();
for k = 1:numel(list)
    r = usrptest.inspectRadio(log, can, windows, list(k));
    if isempty(log.radios), log.radios = r; else, log.radios(end+1) = r; end
    log.changed();
end
is2955 = arrayfun(@(r) startsWith(r.platform,'X3'), log.radios); isB210 = arrayfun(@(r) startsWith(r.platform,'B2'), log.radios);
if isempty(log.radios)
    log.add('', 'Not connected', 0, 'FAIL', 'No USRP was found', ...
        'Check power, USB and network cables. Unplug a B210 and plug it in again. The test starts by itself when a radio answers.');
end
onUsb = usrptest.usrpsOnUsb(windows.usb); byUsb = nnz(isB210);
if can.B210 && byUsb > 0 && onUsb > byUsb
    log.add('', 'Not connected', 0, 'FAIL', sprintf('Windows sees %d USRPs on USB, MATLAB found %d', onUsb, byUsb), 'Unplug the missing one and plug it into another USB 3 port.');
end
if can.B210 && ~any(isB210) && ~isequal(settings.expectedB210, 0)
    log.add('', 'Not connected', 0, 'INFO', 'No B210 was found', usrptest.missingB210Advice(windows.usb));
end
if can.X310 && ~any(is2955) && ~isequal(settings.expected2955, 0)
    log.add('', 'Not connected', 0, 'INFO', 'No USRP-2955 was found', usrptest.missing2955Advice(windows.adapters));
end
end
