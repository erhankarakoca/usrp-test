function check_settings
%CHECK_SETTINGS Does the real driver accept every combination of settings that the test uses?
%   No radio is connected here, so every attempt has to end with "no such radio".
%   Wrong settings are tried as well: they show whether the driver would tell.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(root, fullfile(root,'program')); bad = 0;
fprintf('\nR%s, driver %s\n', version('-release'), getSDRuDriverVersion);
s = usrp_test_settings; s.settle = 0.3; s.startWait = 3;
b210 = struct('platform','B210','address','','serial','30AB1C2','isTwinRX',false);
r2955 = struct('platform','X310','address','192.168.10.77','serial','','isTwinRX',true);
burst = @(rate) struct('Samples',max(131072, 2^nextpow2(rate*0.005)), 'Frames',max(ceil(0.1*rate/max(131072, 2^nextpow2(rate*0.005))), 2));
tone = usrptest.makeTone(1e6, 100e3, 0.5);

fprintf('\n################ wrong on purpose\n');
wrong('B210 with two channels at 40 MHz', 'Platform','B210','SerialNum',b210.serial,'ChannelMapping',[1 2],'MasterClockRate',40e6,'DecimationFactor',4);
wrong('B210 with a divider of 130.5',     'Platform','B210','SerialNum',b210.serial,'MasterClockRate',20e6,'DecimationFactor',130.5);
wrong('B210 at 70 MHz',                   'Platform','B210','SerialNum',b210.serial,'MasterClockRate',70e6,'DecimationFactor',4);
wrong('B210 with three channels',         'Platform','B210','SerialNum',b210.serial,'ChannelMapping',[1 2 3],'MasterClockRate',20e6,'DecimationFactor',4);
wrong('B210 with three gains',            'Platform','B210','SerialNum',b210.serial,'ChannelMapping',[1 2],'Gain',[1 2 3],'MasterClockRate',20e6,'DecimationFactor',4);
if strcmp(version('-release'), '2026a')
    twin = {'Platform','X310','IPAddress',r2955.address,'IsTwinRXDaughterboard',true};
    wrong('2955, one input without phase synchronization', twin{:}, 'EnableTwinRXPhaseSynchronization',false,'ChannelMapping',1,'DecimationFactor',200);
    wrong('2955 at 184.32 MHz',                            twin{:}, 'ChannelMapping',1:4,'MasterClockRate',184.32e6,'DecimationFactor',200);
    wrong('2955 with a divider of 130.5',                  twin{:}, 'ChannelMapping',1:4,'MasterClockRate',200e6,'DecimationFactor',130.5);
    wrong('2955 with five inputs',                         twin{:}, 'ChannelMapping',1:5,'MasterClockRate',200e6,'DecimationFactor',200);
end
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

fprintf('\n################ sending in the background\n'); background();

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
        [clock, divider] = usrptest.b210Clock(rate); data = zeros(numel(waveform), numel(channels)); data(:,1) = waveform;
        t = comm.SDRuTransmitter('Platform','B210','SerialNum',b210.serial,'ChannelMapping',channels,'CenterFrequency',2.45e9,'Gain',zeros(1,numel(channels)), ...
            'MasterClockRate',clock,'InterpolationFactor',divider); t.Gain = [35 0*channels(2:end)];
        try step(t, complex(data)); judge(name, 'it says that it transmits without a radio'); catch e, judge(name, e.message); end
        try release(t); catch, end
    end
    function wrong(name, varargin)
        try
            d = comm.SDRuReceiver(varargin{:}); tidy = onCleanup(@() release(d)); step(d); said = 'no complaint at all';
        catch e, said = e.message; end
        said = strtrim(regexprep(said, '\s+', ' ')); fprintf('      %s: %s\n', name, said(1:min(end,330)));
    end
    function background
        % what a transmission in the background does when there is no radio
        t = usrptest.Transmitter(b210, 1e6, 2.45e9, 1:2, s); clock = tic; dev = comm.SDRuTransmitter('Platform','B210','SerialNum',b210.serial,'MasterClockRate',20e6,'InterpolationFactor',20);
        try, said = evalc('transmitRepeat(dev, complex(tone))'); catch e, said = ['ERROR ' e.message]; end
        fprintf('      after %.1f s transmitRepeat says: %s\n', toc(clock), strtrim(regexprep(said, '\s+', ' ')));
        for k = 1:9
            try, on = isTransmitting(dev); catch e, on = ['ERROR ' e.message]; end
            fprintf('      after %.1f s isTransmitting says %s\n', toc(clock), string(on)); pause(3);
        end
        try, said = evalc('stopTransmission(dev)'); catch e, said = ['ERROR ' e.message]; end
        fprintf('      after %.1f s stopTransmission says: %s\n', toc(clock), strtrim(regexprep(said, '\s+', ' ')));
        try, said = evalc('release(dev)'); catch e, said = ['ERROR ' e.message]; end
        fprintf('      after %.1f s release says: %s\n', toc(clock), strtrim(regexprep(said, '\s+', ' ')));
        try, t.start(1, tone, 35, true, 12); said = 'no error'; catch e, said = e.message; end
        fprintf('      after %.1f s our own transmitter says: %s\n', toc(clock), strtrim(regexprep(said, '\s+', ' '))); t.close();
    end
    function judge(name, said)
        % the message has to be about the missing radio and about nothing else
        said = strtrim(regexprep(said, '\s+', ' ')); fprintf('      %s: %s\n', name, said(1:min(end,330)));
        w = lastwarn; if ~isempty(w), fprintf('      warning: %s\n', regexprep(w, '\s+', ' ')); end
        check(name, ~isempty(regexpi(said, 'not respond|unable to find|no device|could not create|not found|KeyError', 'once')));
    end
    function check(what, ok), if ok, fprintf('ok    %s\n', what); else, bad = bad + 1; fprintf('FAIL  %s\n', what); end, end
end
