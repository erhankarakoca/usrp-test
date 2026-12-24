function check_driver(versionFile, standinLog)
%CHECK_DRIVER The tool with the real USRP driver of this release and a stand-in for a 2955.
%   The stand-in (standin2955.py) answers at 192.168.10.2 with the image version
%   that is written into versionFile, and notes every attempt to load an image.
%   It has no radio part, so the tests themselves cannot start.
%   39.2 is the image that comes with R2026a, 39.3 the one of R2026b.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(root, fullfile(root,'program'));
fprintf('\nR%s, driver %s\n', version('-release'), getSDRuDriverVersion); bad = 0;
s = usrp_test_settings; s.waitForNext = 0;
x = struct('platform','X310','serial','31ABC55','address','192.168.10.2','isTwinRX',true);
for v = {'39.2','39.3','38.0','39.2 busy'}
    fid = fopen(versionFile, 'w'); fprintf(fid, '%s', v{1}); fclose(fid); pause(3);
    fits = startsWith(v{1}, '39'); busy = endsWith(v{1}, 'busy'); fprintf('\n################ a 2955 with image %s\n', v{1});
    if ~busy
        text = probesdru(x.address); pause(3);
        check('the driver accepts it and starts the clock of the radio', 'the driver refuses it', contains(text, 'Radio 1x clock') == fits, fits);
        check('the driver has no complaint about the version', 'the driver names both versions', contains(text, 'compatibility number') ~= fits, fits);
    end
    r = run_usrp_test("real", Show=false, Settings=s, Folder=fullfile(tempdir,'real')); pause(3);
    text = strjoin([{r.entries.value} {r.entries.note}]);
    if busy
        check('the tool says that something answers there', '', contains(text, 'Something answers at 192.168.10.2') && contains(text, 'other MATLAB windows'), true);
        continue
    end
    check('the tool shows the serial number of the 2955', '', numel(r.radios) == 1 && strcmp(r.radios(1).shown, '31ABC55') && startsWith(r.radios(1).model, 'USRP-2955'), true);
    check('the tool does not call it a wrong image', 'the tool explains it and sends nobody to load an image right away', ...
        contains(text, 'does not fit') ~= fits && (fits || contains(text, '38.0') && contains(text, 'README.txt')), fits);
    for channels = {1, 1:4}                         % the receiver object of MathWorks, which can load images
        try capture(usrptest.Receiver(x, 1e6, channels{1}, 2.45e9)); catch e, fprintf('      receiving with %d inputs: %s\n', numel(channels{1}), usrptest.oneLine(e.message)); end
        pause(3);
    end
end
seen = fileread(standinLog);
check('nobody ever tried to load an image', '', ~contains(seen, 'LOAD AN IMAGE') && contains(seen, 'image version asked, answered 39.2') && contains(seen, 'answered 38.0'), true);
if bad > 0, error('%d checks failed.', bad); end

    function check(good, other, ok, first)
        if ~first, good = other; end
        if ok, fprintf('ok    %s\n', good); else, bad = bad + 1; fprintf('FAIL  %s\n', good); end
    end
end
