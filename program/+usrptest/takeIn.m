function focus = takeIn(log, can, fresh, here, settings)
%TAKEIN Put newly connected radios into the list and choose which ones to test.
%   Besides the new ones these are connected radios with an open question that
%   the new company can answer, such as a B210 whose antennas nobody has heard yet.
windows = usrptest.windowsFacts(log.mode); log.forgetTest('Test program');
names = {here.Key}; before = numel(log.radios); focus = false(1, before);
for k = 1:before, log.radios(k).connected = ismember(log.radios(k).serial, names); end
for f = fresh(:).', at = place(f); focus(at) = true; end
new = log.radios(focus); listens = any([new.usable]); sends = any([new.usable] & [new.txChannels] > 0);
for k = find([log.radios.connected] & [log.radios.usable] & ~focus)
    s = log.radios(k).serial;
    open = listens && (log.unproven(s, 'Transmit') || log.has(s, 'Transmit', 'WARN')) || sends && (log.unproven(s, 'Receive') || strcmp(log.verdict(s), 'INCOMPLETE') || log.has(s, 'Direction finding', 'INFO'));
    if open, at = place(here(strcmp(names, s))); focus(at) = true; end
end
usrptest.adviseMissing(log, can, windows, settings);

    function at = place(f)
        at = [];
        if ~isempty(log.radios)
            at = find(strcmp({log.radios.serial}, f.Key), 1);
            % its serial number could not be read before: this is the same radio
            if isempty(at) && ~isempty(f.IPAddress), at = find(strcmp({log.radios.serial}, f.IPAddress), 1); end
        end
        if ~isempty(at), log.forget(log.radios(at).serial); end         % the new result replaces the old one
        r = usrptest.inspectRadio(log, can, windows, f);
        if isempty(at), at = numel(log.radios) + 1; end
        if isempty(log.radios), log.radios = r; else, log.radios(at) = r; end
        if numel(focus) < at, focus(at) = false; end
        log.changed();
    end
end
