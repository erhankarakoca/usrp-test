function [fresh, here, madeWay] = waitForRadio(log, settings)
%WAITFORRADIO Wait until somebody connects a radio that needs a test.
%   That is a radio that was not there before, or one that did not pass and was
%   unplugged in between. fresh is empty when the waiting time is over or a
%   newer test has started. madeWay: another MATLAB program was opened, or another
%   program is using one of the radios. The search would get in its way.
fresh = []; here = []; madeWay = false; clock = tic; told = tic;
known = {}; if ~isempty(log.radios), known = {log.radios.serial}; end
away = false(1, numel(known)); if ~isempty(known), away = ~[log.radios.connected]; end      % unplugged already
missed = 2*away; met = false(1, numel(known));         % searches in a row without an answer; found at least once
while toc(clock) < settings.waitForNext*60
    pause(settings.lookEvery);
    if isfield(settings,'isCurrent') && ~settings.isCurrent(), return; end
    if isfield(settings,'makeWay') && settings.makeWay(), madeWay = true; return; end
    if toc(told) > 10, log.changed(); told = tic; end   % tells the live window that the test is still running
    try found = usrptest.search(log); catch, continue; end
    here = usrptest.uniqueRadios(found); names = {here.Key};
    seen = ismember(known, names); met = met | seen;
    missed(seen) = 0; missed(~seen) = missed(~seen) + 1;
    for k = find(missed == 2 & ~away & met)             % a single lost reply means nothing, but where is it now?
        if usrptest.stillConnected(log, log.radios(k), here), madeWay = true; return; end
    end
    away = away | missed >= 2;
    there = missed < 2;                                 % let the live window say who is connected
    if ~isempty(known) && any([log.radios.connected] ~= there)
        for k = 1:numel(known), log.radios(k).connected = there(k); end
        log.changed();
    end
    again = known(away & cellfun(@(s) ~strcmp(log.verdict(s), 'PASS'), known));
    is = ~ismember(names, known) | ismember(names, again);
    if any(is), fresh = here(is); return; end
end
end
