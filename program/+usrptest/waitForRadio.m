function [fresh, here] = waitForRadio(log, settings)
%WAITFORRADIO Wait until somebody connects a radio that needs a test.
%   That is a radio that was not there before, or one that did not pass and was
%   unplugged in between. fresh is empty when the waiting time is over or a
%   newer test has started.
fresh = []; here = []; clock = tic; told = tic;
known = {}; if ~isempty(log.radios), known = {log.radios.serial}; end
missed = zeros(1, numel(known));                        % searches in a row without an answer
away = false(1, numel(known));
while toc(clock) < settings.waitForNext*60
    pause(settings.lookEvery);
    if isfield(settings,'isCurrent') && ~settings.isCurrent(), return; end
    if toc(told) > 10, log.changed(); told = tic; end   % tells the live window that the test is still running
    try [~, found] = evalc('findsdru'); catch, continue; end
    here = usrptest.uniqueRadios(found); names = {here.Key};
    seen = ismember(known, names);
    missed(seen) = 0; missed(~seen) = missed(~seen) + 1;
    away = away | missed >= 2;                          % a single lost reply is not an unplugged radio
    there = missed < 2;                                 % let the live window say who is connected
    if ~isempty(known) && any([log.radios.connected] ~= there)
        for k = 1:numel(known), log.radios(k).connected = there(k); end
        log.changed();
    end
    again = known(away & cellfun(@(s) ~any(strcmp(log.verdict(s), {'PASS','WARN'})), known));
    is = ~ismember(names, known) | ismember(names, again);
    if any(is), fresh = here(is); return; end
end
end
