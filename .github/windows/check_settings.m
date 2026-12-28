function check_settings
%CHECK_SETTINGS Does the real driver accept every combination of settings that the test uses?
%   No radio is connected here, so every attempt has to end with "no such radio". The
%   driver looks at the settings first: one that it refuses gives another message.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(root, fullfile(root,'program')); bad = 0;
fprintf('\nR%s, driver %s\n', version('-release'), getSDRuDriverVersion);
s = usrp_test_settings; s.settle = 0.3; s.startWait = 3;
b210 = struct('platform','B210','address','','serial','30AB1C2','isTwinRX',false);
r2955 = struct('platform','X310','address','192.168.10.77','serial','','isTwinRX',true);
burst = @(rate) struct('Samples',max(131072, 2^nextpow2(rate*0.005)), 'Frames',max(ceil(0.1*rate/max(131072, 2^nextpow2(rate*0.005))), 2));
tone = usrptest.makeTone(1e6, 100e3, 0.5);

fprintf('\n################ receiving with a B210\n');
receive('tone tests, two channels',      b210, 1e6, 1:2, {});
receive('continuous, two channels',      b210, 1e6, 1:2, {'Samples',50000,'Steady',true});
receive('5 MS/s, two channels',          b210, 5e6, 1:2, {burst(5e6)});
for rate = [10 20 40]*1e6, receive(sprintf('%g MS/s, one channel', rate/1e6), b210, rate, 1, {burst(rate)}); end
if strcmp(version('-release'), '2026a')                 % the only release that may open a 2955
    fprintf('\n################ receiving with a 2955\n');
    receive('tone tests, four inputs',   r2955, 1e6, 1:4, {});
    receive('direction finding',         r2955, 1e6, 1:4, {'Samples',4000,'Steady',true});
    receive('5 MS/s, four inputs',       r2955, 5e6, 1:4, {burst(5e6)});
    for rate = [10 25 50 100]*1e6, receive(sprintf('%g MS/s, one input', rate/1e6), r2955, rate, 1, {burst(rate)}); end
end
fprintf('\n################ sending with a B210\n');
send('tone', 1e6, 1:2, tone);
for rate = [5 10 20 25 40 50]*1e6
    w = usrptest.makeComb(rate, 0.8*rate, 0.5); send(sprintf('%g MS/s, one channel', rate/1e6), rate, 1, w);
end
w = usrptest.makeComb(5e6, 4e6, 0.5); send('5 MS/s, two channels', 5e6, 1:2, w);

fprintf('\n################ other MATLAB programs\n');
before = usrptest.otherMatlabs('real'); fprintf('running now: %s, this one is %d\n', mat2str(before), feature('getpid'));
folder = tempname; mkdir(folder); copyfile(fullfile(getenv('SystemRoot'),'System32','PING.EXE'), fullfile(folder,'MATLAB.exe'));
system(sprintf('powershell -NoProfile -Command "Start-Process -WindowStyle Hidden ''%s'' ''-n 25 127.0.0.1''"', fullfile(folder,'MATLAB.exe'))); pause(3);
clock = tic; more = setdiff(usrptest.otherMatlabs('real'), before); fprintf('looking took %.1f s\n', toc(clock)); check('a MATLAB program that was opened later is noticed', isscalar(more));
if bad > 0, error('%d checks failed.', bad); end

    function receive(name, radio, rate, channels, options)
        lastwarn('');
        try
            r = usrptest.Receiver(radio, rate, channels, 2.45e9, options{:}); r.rest = 0.1; tidy = onCleanup(@() r.close());
            r.setGain(30); r.tune(2.44e9); r.next(); judge(name, 'it delivered samples without a radio');
        catch e, judge(name, e.message); end
    end
    function send(name, rate, channels, waveform)
        lastwarn('');
        try
            t = usrptest.Transmitter(b210, rate, 2.45e9, channels, s); tidy = onCleanup(@() t.close());
            t.start(1, waveform, 35, true, 0); judge(name, 'it says that it transmits without a radio');
        catch e, judge(name, e.message); end
    end
    function judge(name, said)
        % the message has to be about the missing radio and about nothing else
        said = strtrim(regexprep(said, '\s+', ' ')); fprintf('      %s: %s\n', name, said(1:min(end,330)));
        w = lastwarn; if ~isempty(w), fprintf('      warning: %s\n', regexprep(w, '\s+', ' ')); end
        check(name, ~isempty(regexpi(said, 'not respond|no device|could not create|not found|did not start|KeyError', 'once')));
    end
    function check(what, ok), if ok, fprintf('ok    %s\n', what); else, bad = bad + 1; fprintf('FAIL  %s\n', what); end, end
end
