function check_driver(versionFile, standinLog)
%CHECK_DRIVER The tool with the real USRP driver of this release and a stand-in for a 2955.
%   The stand-in (standin2955.py) answers at 192.168.10.2 with the image version
%   that is written into versionFile, and notes who asks for what. It has no radio
%   part, so nothing can be received with it.
%   A 2955 may only be opened by R2026a and only if its image was read before and is
%   39.2. The stand-in never gets that far, so nobody may open it here at all.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(root, fullfile(root,'program'));
release = ['R' version('-release')]; opens = strcmp(release, 'R2026a'); address = '192.168.10.2'; bad = 0;
fprintf('\n%s, driver %s\n', release, getSDRuDriverVersion);
s = usrp_test_settings; s.waitForNext = 0;

image('39.2'); fprintf('\n################ what the programs of the driver say\n'); quiet = usrptest.Results('real');
clock = tic; found = usrptest.search(quiet); fprintf('searching for all radios took %.1f s\n', toc(clock)); disp(struct2table(found, 'AsArray', true));
check('the search finds the 2955 with its serial number', isscalar(found) && strcmp(found.SerialNum,'31ABC55') && strcmp(found.Platform,'X310') && strcmp(found.IPAddress,address));
clock = tic; one = usrptest.search(quiet, address); fprintf('searching at one address took %.1f s\n', toc(clock));
check('the search at its address finds it too', isscalar(one) && strcmp(one.SerialNum,'31ABC55'));
clock = tic; text = usrptest.readRadio(quiet, address); fprintf('reading took %.1f s:\n%s\n', toc(clock), text);
check('the program that reads a radio runs and reaches it', contains(text, '[X300]') || contains(text, 'X300'));
if opens
    before = contacts(); comm.SDRuReceiver('Platform','X310'); pause(2);
    check('preparing a receiver object sends nothing to the radio', contacts() == before);
end

for v = {'39.2','39.3','38.0','39.2 busy'}
    image(v{1}); from = asked();
    busy = endsWith(v{1}, 'busy'); fprintf('\n################ a 2955 with image %s\n', v{1}); clock = tic;
    r = run_usrp_test("real", Show=false, Settings=s, Folder=fullfile(tempdir,'real')); fprintf('took %.0f s\n', toc(clock)); pause(3);
    text = strjoin([{r.entries.value} {r.entries.note}]); details = strjoin(r.results.details);
    check('MATLAB did not try to open it', ~contains(details, {'createDriver','Could not create a UHD driver'}) && (isempty(r.radios) || ~any([r.radios.usable])));
    if ~opens, check('nobody even asked for its image', asked() == from); end
    if busy
        here = usrptest.search(quiet); q = struct('serial','31ABC55','address',address);
        check('a 2955 that another program uses still counts as connected', isempty(here) && usrptest.stillConnected(quiet, q, here));
        q.address = '192.168.10.77'; check('... but not if nothing answers at its address', ~usrptest.stillConnected(quiet, q, here));
        check('the tool says that something answers there', contains(text, 'Something answers at 192.168.10.2') && contains(text, {'other MATLAB windows','R2026a'}));
        continue
    end
    check('the tool shows the serial number of the 2955', isscalar(r.radios) && strcmp(r.radios.shown, '31ABC55') && startsWith(r.radios.model, 'USRP-2955'));
    check('the tool says that the radio was not opened', contains(text, 'was not opened'));
    if ~opens, check('the tool names the right release', contains(text, 'with MATLAB R2026a only') && contains(text, 'tests B210s only'));
    elseif strcmp(v{1}, '38.0'), check('the tool names both images', contains(text, '38.0') && contains(text, '39.2 (6a990d9)')); end
end
check('nobody tried to load an image', ~contains(fileread(standinLog), 'LOAD AN IMAGE'));
if bad > 0, error('%d checks failed.', bad); end

    function image(version), fid = fopen(versionFile, 'w'); fprintf(fid, '%s', version); fclose(fid); pause(3); end
    function n = asked(), n = count(string(fileread(standinLog)), 'image version asked'); end
    function n = contacts(), n = count(string(fileread(standinLog)), 'somebody new talks to the radio'); end
    function check(what, ok), if ok, fprintf('ok    %s\n', what); else, bad = bad + 1; fprintf('FAIL  %s\n', what); end, end
end
