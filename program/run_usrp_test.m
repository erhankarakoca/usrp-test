function r = run_usrp_test(mode, options)
%RUN_USRP_TEST Test every USRP that is connected to this computer.
%   run_usrp_test            tests the real radios
%   run_usrp_test("virtual") runs the same test on simulated radios
%   After a test it waits for further radios and tests them too, so that
%   several 2955s with the same address can be connected one after another.
%   r.overall is 'PASS', 'FAIL' or 'INCOMPLETE' (r.exitCode 0, 1 or 2);
%   r.report is the report file.
arguments
    mode (1,1) string {mustBeMember(mode,["real","virtual"])} = "real"
    options.Scenario (1,1) string = "typical"       % which virtual bench, see VirtualBench.m
    options.Folder (1,1) string = ""                % where to put the reports
    options.Show = true                             % open the live window; "prepare" only writes its files
    options.Settings = []
    options.Live = []                               % replaces the live window (used by the tests)
end
program = fileparts(mfilename('fullpath')); root = fileparts(program);
before = path; restore = onCleanup(@() path(before));
addpath(root, program);
virtualFolder = fullfile(program, 'virtual_radios');
settings = options.Settings; if isempty(settings), settings = usrp_test_settings; end
settings.settle = 0.3;                              % seconds a transmitter needs after a change
settings.searchAgain = 5;                           % seconds until freshly plugged radios are ready
settings.lookEvery = 3;                             % seconds between two looks for a new radio
settings.patience = 5;                              % seconds without any data before a radio counts as silent
settings.rest = 2;                                  % seconds before a 2955 is asked again after a failed connection
if ~isfield(settings, 'setupTime')                  % seconds a B210 is left alone while its transmitter is set up
    settings.setupTime = 10*(mode == "real" && isMATLABReleaseOlderThan('R2026b'));         % R2026a does that in the background
end
if mode == "real", settings.release = ['R' version('-release')]; elseif ~isfield(settings, 'release'), settings.release = 'R2026a'; end
others = usrptest.otherMatlabs(mode);               % MATLAB programs that run already
if ~isfield(settings, 'makeWay'), settings.makeWay = @() ~isempty(setdiff(usrptest.otherMatlabs(mode), others)); end
if mode == "virtual"
    addpath(virtualFolder);
    VirtualBench.current(VirtualBench(char(options.Scenario)));
    settings.startWait = min(settings.startWait, 1.2); settings.settle = 0.05; settings.searchAgain = 0.05;
    settings.lookEvery = 0.05; settings.waitForNext = min(settings.waitForNext, 0.1); settings.patience = 1; settings.rest = 0.05;
elseif contains([pathsep path pathsep], [pathsep virtualFolder pathsep])
    rmpath(virtualFolder);                          % simulated radios must never stand in for real ones
end
rehash path

folder = options.Folder; if folder == "", folder = fullfile(root, 'results'); end
folder = usrptest.resultsFolder(folder);
[~, ~] = mkdir(fullfile(folder, 'live'));
settings.isCurrent = usrptest.runMark(fullfile(folder, 'live'));    % false as soon as a newer test starts
log = usrptest.Results(mode); log.live = options.Live;
if isfield(settings, 'address2955'), log.address2955 = char(settings.address2955); end
fprintf('\nUSRP TEST   %s\n', char(log.started, 'yyyy-MM-dd HH:mm'));
if mode == "virtual"
    fprintf('*** VIRTUAL RADIOS: everything below is simulated. It says nothing about real hardware. ***\n');
end
if isempty(log.live) && ~isequal(options.Show, false)
    try
        log.live = usrptest.LiveView(folder); log.changed();
        if isequal(options.Show, true), log.live.open(); end
    catch e
        log.live = []; log.keep('live window', e);
        fprintf('The live window is not available; the results appear here.\n');
    end
end

clock = tic; can = struct('any',false); danger = false; madeWay = false;
try
    log.heading('Computer', 0);
    can = usrptest.checkComputer(log, settings);
    if can.any
        log.state('search', 'Looking for radios', 'This can take a minute. Every port needs an antenna, and an RF switch has to be set to the antennas.');
        log.heading('Looking for radios (this can take a minute)', 1);
        usrptest.findRadios(log, can, settings);
        danger = testRound(log, settings, true(1, numel(log.radios)));
    end
catch e
    danger = stoppedEarly(log, e);
end
waiting = can.any && ~danger && isempty(log.halt) && settings.waitForNext > 0;
file = finishRound(log, settings, folder, clock, ~waiting);
if isequal(options.Show, true) && isempty(log.live) && ~isempty(file)      % no live window: show the report instead
    try usrptest.LiveView.openFile(file); catch, end
end

while waiting && ~allExpectedDone(log, settings)
    if isempty(log.radios)
        log.state('wait', 'No radio found yet', 'The test starts by itself as soon as a radio answers. What to check is below.');
    else
        next = 'Plug in another B210, or move the network cable to the next USRP-2955. If a 2955 does not appear within 1 minute, restart the network card (README.txt).'; if ~can.release2955, next = 'Plug in another B210.'; end
        log.state('wait', 'Ready for the next radio', [next ' Its test starts by itself. Close the black window when you are done, and before another program uses the radios.']);
    end
    fprintf('\n%s\n  %s\n', log.headline, log.detail);
    [fresh, here, madeWay] = usrptest.waitForRadio(log, settings);
    if ~settings.isCurrent(), log.live = []; break; end     % the window belongs to the newer test now
    if isempty(fresh), break; end
    try
        log.state('search', 'A radio was connected', '');
        log.heading('A radio was connected', 1);
        danger = testRound(log, settings, usrptest.takeIn(log, can, fresh, here, settings));
    catch e
        danger = stoppedEarly(log, e);
    end
    file = finishRound(log, settings, folder, clock, false);
    if danger || ~isempty(log.halt), break; end
end
if waiting, file = finishRound(log, settings, folder, clock, true, true); end
if danger                                           % the window already says what is urgent
elseif ~isempty(log.halt)
    log.state('stopped', 'Do not connect another 2955', log.halt);
else
    [~, head] = log.summary(); bye = 'You can close both windows. The report stays in the "results" folder.';
    if madeWay, bye = 'Another program is about to use the radios, so this test has ended. To test more radios, close that program and start this test again.'; fprintf('\n%s\n', bye); end
    log.state('done', ['Finished. ' head], bye);
end
r = struct('overall',log.overall, 'exitCode',find(strcmp(log.overall, {'PASS','FAIL','INCOMPLETE'})) - 1, ...
    'entries',log.entries, 'radios',log.radios, 'report',file, 'results',log);
end

function danger = testRound(log, settings, focus)
% test the radios in focus; the other connected ones help by sending or listening
danger = false; if isempty(log.radios), return; end
usable = [log.radios.usable] & [log.radios.connected]; focus = focus & usable;
if ~any(focus), return; end
log.testing = {log.radios(focus).serial};
for k = find(usable & strncmp({log.radios.platform}, 'X3', 2))      % right before MATLAB opens it
    q = log.radios(k); log.say([log.label(k) ' is read once more']); why = usrptest.samePlace(log, q, settings.release);
    if isempty(why), continue; end
    usable(k) = false; if ~focus(k), continue; end
    log.add(q.serial, 'Connection', 0, 'FAIL', why, 'It was not opened. Connect only one 2955 at a time and leave the cable where it is until the test is over. Then test again.');
end
focus = focus & usable; log.testing = {log.radios(focus).serial}; if ~any(focus), return; end
names = arrayfun(@(k) log.label(k), find(focus), 'UniformOutput', false);
log.state('test', ['Testing ' strjoin(names, ' and ')], '');
radios = log.radios; for k = find(~usable), radios(k).usable = false; end
bench = usrptest.Bench(log, radios, settings, focus);
try
    after = bench.run(); log.radios(focus) = after(focus);
catch e
    danger = stoppedEarly(log, e);                  % the checks below are needed all the more
end
for k = find(focus)                                 % is it still the same radio that answers at this address?
    q = log.radios(k); if isempty(q.address), continue; end
    now = usrptest.search(log, q.address); other = char(now(1).SerialNum);
    if ~isempty(other) && ~strcmp(other, q.serial)
        log.add(q.serial, 'Connection', 0, 'FAIL', sprintf('another radio (%s) answers at the same address', other), ...
            'These results may be mixed up. Connect only one 2955 at a time, then test again.');
    else
        halt = usrptest.checkImage(log, q, settings); if ~isempty(halt), log.halt = halt; end
    end
end
log.testing = {};
end

function danger = stoppedEarly(log, e)
danger = strcmp(e.identifier, 'usrptest:stuck');    % a transmitter that does not stop
log.testing = {}; log.keep('the test stopped early', e);
log.add('', 'Test program', 0, 'FAIL', 'The test stopped early', usrptest.oneLine(e.message));
if danger, log.state('stopped', 'Unplug the radio now', usrptest.oneLine(e.message)); end
end

function file = finishRound(log, settings, folder, clock, final, ~)
% verdicts, the number of radios, and the report with everything so far
countRadios(log, settings, final);
for k = 1:numel(log.radios), log.radios(k).verdict = log.verdict(log.radios(k).serial); end
log.seconds = toc(clock); file = ''; log.forgetTest('Report file');
if nargin < 6
    n = log.count('WARN'); warned = ''; if n > 0, warned = sprintf(' with %d warning%s', n, repmat('s', 1, n > 1)); end
    fprintf('\nRESULT: %s%s   (%d checks passed, %d failed, %d not tested)\n', log.overall, warned, ...
        log.count('PASS'), log.count('FAIL'), log.count('SKIP'));
end
try
    files = usrptest.writeReport(log, folder);
    file = files.html; [~, name, ext] = fileparts(file); log.report = [name ext];
    if nargin < 6, fprintf('Report:  %s\n', file); end
catch e
    fprintf('The report could not be written: %s\n', usrptest.oneLine(e.message));
    log.add('', 'Report file', 0, 'INFO', 'The report could not be saved', usrptest.oneLine(e.message));
end
log.changed();
end

function countRadios(log, settings, final)
% compare with the numbers in usrp_test_settings.m, if any are given
log.forgetTest('Number of radios');
for t = {{'B210', settings.expectedB210, 'B2'}, {'USRP-2955', settings.expected2955, 'X3'}}
    [name, want, start] = t{1}{:}; got = countOf(log, start);
    if isempty(want) || got == want, continue; end
    if got < want && ~final
        log.add('', 'Number of radios', 0, 'SKIP', sprintf('%d of %d %s tested so far', got, want, name), 'Connect the next one. Its test starts by itself.');
    else
        log.add('', 'Number of radios', 0, 'FAIL', sprintf('%d x %s expected, %d found', want, name, got), ...
            'Check the cables of the missing radio, or correct the number in usrp_test_settings.m.');
    end
end
end

function n = countOf(log, start)
n = 0; if ~isempty(log.radios), n = nnz(startsWith({log.radios.platform}, start)); end
end

function yes = allExpectedDone(log, settings)
% with numbers given, the test ends as soon as they are reached
want = {settings.expectedB210, settings.expected2955}; got = {countOf(log,'B2'), countOf(log,'X3')};
given = ~cellfun(@isempty, want);
yes = any(given) && all(cellfun(@(w,g) g >= w, want(given), got(given)));
end
