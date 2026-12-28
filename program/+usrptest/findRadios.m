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
    log.keep('radios found', strjoin(lines(:).', newline));
catch e
    log.keep('searching', e);
    log.add('', 'Connection', 0, 'FAIL', 'The search for radios failed', ...
        ['If a VPN is on, switch it off and try again. MATLAB said: ' usrptest.oneLine(e.message)]);
    return
end
windows = usrptest.windowsFacts(log.mode);
for k = 1:numel(list)
    r = usrptest.inspectRadio(log, can, windows, list(k));
    if isempty(log.radios), log.radios = r; else, log.radios(end+1) = r; end
    log.changed();
end
usrptest.adviseMissing(log, can, windows, settings);
end
