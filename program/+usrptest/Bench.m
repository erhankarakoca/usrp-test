classdef Bench < handle
%BENCH The radio tests: who hears whom, how strongly, and over what bandwidth.
%   A signal counts as received only if it is there while the transmitter is on
%   and gone when it is off. Other signals in the 2.4 GHz band cannot do that.
%   An error is always charged to the radio that caused it.
    properties (Constant)
        Rate = 1e6                  % sample rate of the tone tests
        ToneAt = 100e3              % tone position next to the centre frequency
        Search = 90e3               % how far a radio with a bad clock may be off (36 ppm)
        Weak = 20                   % dB behind comparable channels: look at it
        Broken = 35                 % dB behind comparable channels: antenna or signal path missing
        Faint = 15                  % dB above the noise at gain 55; radios on one bench reach far more
        Clear = 15                  % dB above the noise of the same band: a public signal
        Quiet = [2.25e9 1.54e9 3.3e9]   % hardly any transmitters here, for measuring noise
    end
    properties (SetAccess = private)
        log, radios, settings
        focus                       % the radios to judge; the others only help
        f0                          % frequency of the tone tests
        links = struct('tx',{},'txCh',{},'rx',{},'rxCh',{},'txGain',{},'rxGain',{},'level',{},'snr',{}, ...
            'prominence',{},'offset',{},'drop',{},'heard',{},'on',{},'off',{})
    end
    properties (Access = private)
        rx                          % one open Receiver per radio, or empty
        broken                      % radios that failed while receiving
        badSender                   % radios that failed while sending the wideband signal
        noBursts                    % 2955s that could only be read as a continuous stream
        sendsFirst                  % B210s that do not start to send while their own receiver is open
        noise                       % noise check per radio
        air                         % public signals heard by radios that no other radio sends to
        rxSteps, txSteps            % gain step results
        ppm                         % clock error per radio, relative to the others
        lazyGain = false            % this driver applies a new transmit gain only after a reconnect
        tone
    end

    methods
        function b = Bench(log, radios, settings, focus)
            b.log = log; b.radios = radios; b.settings = settings;
            if nargin < 4, focus = [radios.usable]; end
            b.focus = focus & [radios.usable];
            n = numel(radios);
            b.rx = cell(1,n); b.broken = false(1,n); b.badSender = false(1,n); b.noBursts = false(1,n); b.sendsFirst = false(1,n); b.noise = cell(1,n); b.air = cell(1,n);
            b.rxSteps = cell(1,n); b.txSteps = cell(n,2); b.ppm = zeros(1,n);
            b.tone = usrptest.makeTone(b.Rate, b.ToneAt, usrptest.Transmitter.Amplitude);
        end

        function radios = run(b)
            tidy = onCleanup(@() b.closeAll());
            b.log.heading('Receive: opening every radio and listening to the noise', 2);
            b.openReceivers();
            b.pickFrequency();
            b.checkNoise();
            b.log.heading('Transmit and signal strength: each B210 sends, every radio listens', 3);
            b.runTransmitters();
            b.listenToTheAir();
            b.solveClocks();
            b.judgeTransmit();
            b.judgeReceive();
            b.closeAll();
            b.log.heading('Continuous reception', 4);
            b.steadyStreams();
            b.directionFinding();
            b.log.heading('Bandwidth', 5);
            b.bandwidths();
            keep = b.links(b.focus([b.links.rx]) | b.focus([b.links.tx]));
            b.log.links = [b.log.links keep];
            radios = b.radios;
        end

        function closeAll(b)
            for k = 1:numel(b.rx), b.closeReceiver(k); end
        end
    end

    methods (Access = private)
        % ================= receiving =================
        function openReceivers(b)
            f = b.settings.toneFrequency; if ~isnumeric(f), f = 2.478e9; end
            for k = find([b.radios.usable])
                try
                    b.rx{k} = b.receiver(k, b.Rate, 1:b.radios(k).rxChannels, f);
                    b.rx{k}.capture();
                catch e
                    b.drop(k, e, 'No data received');
                end
            end
        end

        function closeReceiver(b, k)
            if isempty(b.rx{k}), return; end
            b.rx{k}.close(); b.noBursts(k) = b.noBursts(k) || b.rx{k}.noBursts;
            for e = b.rx{k}.errors, b.log.keep([b.radios(k).serial ': driver error while receiving'], e{1}); end
            b.rx{k} = [];
        end

        function drop(b, k, e, what)
            % this radio stops taking part as a receiver; the others go on
            b.closeReceiver(k);
            b.log.keep([b.radios(k).serial ': ' what], e);
            if ~b.broken(k), b.blame(k, 'Receive', what, e); end
            b.broken(k) = true;
        end

        function blame(b, k, test, what, e)
            status = 'FAIL'; if ~b.focus(k), status = 'INFO'; what = ['could not help: ' what]; end
            b.log.add(b.radios(k).serial, test, 0, status, what, usrptest.oneLine(e.message));
        end

        function list = open(b), list = find(~cellfun(@isempty, b.rx)); end

        function r = receiver(b, k, varargin)
            r = usrptest.Receiver(b.radios(k), varargin{:}); r.patience = b.settings.patience; r.rest = b.settings.rest;
            if ~isempty(b.radios(k).address), r.before = @() b.mustBeTheSame(b.radios(k)); end
        end

        function mustBeTheSame(b, radio)
            % All 2955s share one address. If the cable has moved, the image of the radio
            % that answers now was never read, so MATLAB must not open it.
            for attempt = 1:5
                now = usrptest.search(b.log, radio.address); serial = char(now(1).SerialNum);
                if strcmp(serial, radio.serial), return; end
                if ~isempty(serial), break; end
                pause(b.settings.rest);                             % it may need a moment after the last connection
            end
            if isempty(serial), error('usrptest:gone', 'The radio does not answer any more.'); end
            error('usrptest:otherRadio', 'Another radio (%s) answers at %s now. It was not opened.', serial, radio.address);
        end

        function s = aside(b, t, listeners)
            % R2026a sets a transmitter up in the background. MathWorks waits 10 s in its
            % own example before anybody uses the receiver of the same radio.
            s = b.settings.setupTime*any(listeners == t);
        end

        function x = hear(b, k, levelled)
            % fresh samples from one radio, or [] after taking a failing radio out of the test
            x = [];
            if isempty(b.rx{k}), return; end
            try
                if nargin > 2 && levelled, x = b.rx{k}.captureLevelled(); else, x = b.rx{k}.capture(); end
            catch e
                b.drop(k, e, 'Stopped delivering data');
            end
        end

        function pickFrequency(b)
            f = b.settings.toneFrequency;
            if ~isnumeric(f)
                f = 2.478e9; candidates = 2.403e9:5e6:2.481e9;
                for k = b.open()                                % the first radio that can do it
                    busy = nan(size(candidates));
                    for i = 1:numel(candidates)
                        b.rx{k}.tune(candidates(i));
                        x = b.hear(k); if isempty(x), break; end
                        p = sort(mean(abs(reshape(x(1:floor(end/1000)*1000, 1), 1000, [])).^2));   % power in each millisecond
                        busy(i) = p(ceil(0.9*end));
                    end
                    if ~any(isnan(busy)), [~, i] = min(busy); f = candidates(i); break; end
                end
                if ~isempty(b.open()), fprintf('  Quietest spot for the tone tests: %.0f MHz\n', f/1e6); end
            end
            b.f0 = f; b.log.frequency = unique([b.log.frequency(~isnan(b.log.frequency)) f]);
            for k = b.open(), b.rx{k}.tune(f); end
        end

        function checkNoise(b)
            % a working receive path gets noisier when its gain goes up
            for k = intersect(b.open(), find(b.focus))
                b.rx{k}.setGain(10);                      low = b.hear(k);  if isempty(low), continue; end
                b.rx{k}.setGain(b.rx{k}.highestGain - 8); high = b.hear(k); if isempty(high), continue; end
                b.rx{k}.resetGain();
                n = struct('alive',{},'rise',{});
                for c = 1:size(low,2)
                    q = usrptest.checkSamples(low(:,c)); l = usrptest.checkSamples(high(:,c));
                    n(c) = struct('alive', l.alive, 'rise', l.level - q.level);
                end
                b.noise{k} = n;
            end
        end

        % ================= transmitting =================
        function runTransmitters(b)
            if isempty(b.open()), return; end
            for t = find([b.radios.usable] & [b.radios.txChannels] > 0)
                tx = []; name = b.radios(t).serial; stuck = [];
                try
                    channels = 1:b.radios(t).txChannels;
                    tx = usrptest.Transmitter(b.radios(t), b.Rate, b.f0, channels, b.settings);
                    for c = channels
                        b.log.say(sprintf('%s sends on channel %d', b.log.label(t, b.radios), c));
                        b.oneChannel(tx, t, c);
                    end
                catch e
                    b.log.keep([name ': transmitting'], e);
                    if strcmp(e.identifier, 'usrptest:stuck'), stuck = e; else
                        b.blame(t, 'Transmit', 'Could not transmit', e); end
                end
                b.closeTransmitter(tx, t);
                if ~isempty(stuck), rethrow(stuck); end
            end
            unsure = isnan([b.links.drop]);                         % never checked with the transmitter off
            b.links(unsure & b.broken([b.links.rx])) = [];          % a listener that has failed says nothing about the sender
            for j = find(isnan([b.links.drop])), b.links(j).heard = false; end
        end

        function closeTransmitter(b, tx, t)
            if isempty(tx), return; end
            tx.close();
            for e = tx.errors, b.log.keep([b.radios(t).serial ': switching the transmitter off'], e{1}); end
        end

        function oneChannel(b, tx, t, c)
            % start weak and only get stronger for radios that hear nothing
            for k = b.open(), b.rx{k}.resetGain(); end
            waiting = b.open(); used = 0; top = b.settings.maxTransmitGain;
            for g = unique(max(top - [20 10 0], 0))
                b.silence(tx, t); b.sendTone(tx, t, c, g, true, b.open()); used = g;
                for k = waiting, b.listen(t, c, k, g); end
                deaf = arrayfun(@(k) ~any(b.of(t,c,k,'heard')), waiting);
                waiting = intersect(waiting(deaf), b.open());
                if isempty(waiting), break; end
            end
            others = any([b.radios.usable] & [b.radios.txChannels] > 0 & 1:numel(b.radios) ~= t);
            for k = b.open()                                        % receive gain steps, once per radio
                if b.focus(k) && isempty(b.rxSteps{k}) && any(b.of(t,c,k,'heard')) && (k ~= t || ~others), b.stepReceiver(k); end
            end
            if b.focus(t), b.stepTransmitter(tx, t, c, used); end
            tx.stop();
            b.listenAfterwards(t, c);
        end

        function sendTone(b, tx, t, c, gain, fresh, list)
            % Start the test tone and wait until somebody hears it. The example of MathWorks
            % starts the transmitter before the receiver of the same radio. If the other
            % order does not work, do it like that from now on.
            while true
                first = b.sendsFirst(t) && ~isempty(b.rx{t});
                try
                    if first, was = b.rx{t}.gain; b.closeReceiver(t); end
                    tx.start(c, b.tone, gain, fresh || first, max(b.aside(t, list), first*b.settings.setupTime));
                    if first, b.rx{t} = b.receiver(t, b.Rate, 1:b.radios(t).rxChannels, b.f0); b.rx{t}.setGain(was); end
                    b.waitOnAir(tx, list); return
                catch e
                    if first || ~strcmp(e.identifier, 'usrptest:notOnAir') || isempty(b.rx{t}), rethrow(e); end
                    b.log.keep([b.radios(t).serial ': sending while its own receiver is open'], e); b.sendsFirst(t) = true;
                end
            end
        end

        function silence(b, tx, t)
            % Stop, and wait until the tone is really gone. Otherwise the next
            % measurement could catch the tail of the previous setting.
            if ~tx.on, return; end
            tx.stop();
            L = b.links([b.links.tx] == t & [b.links.prominence] >= 20 & ismember([b.links.rx], b.open()));
            if isempty(L), return; end
            if any([L.rx] ~= t), L = L([L.rx] ~= t); end            % leaves the radio itself alone, if possible
            [~, i] = max([L.prominence]); clock = tic;              % the input that hears this radio best
            while toc(clock) <= b.settings.startWait
                x = b.hear(L(i).rx); if isempty(x), return; end
                if b.measure(x(:,L(i).rxCh)).prominence < 10, return; end
            end
        end

        function waitOnAir(b, tx, list)
            % Whoever hears it first proves that it is on air. A transmission that nobody
            % hears may have died, and then it gets one more chance.
            for again = [true false]
                if b.waitForTone(list, b.settings.startWait) || ~tx.revive(again), return; end
            end
        end

        function heard = waitForTone(b, list, limit)
            clock = tic; heard = false;
            while true
                for k = intersect(list, b.open())
                    x = b.hear(k);
                    for i = 1:size(x,2), heard = heard || b.measure(x(:,i)).prominence >= 10; end
                    if heard, return; end
                end
                if toc(clock) > limit || isempty(intersect(list, b.open())), return; end
            end
        end

        function m = measure(b, x), m = usrptest.measureTone(x, b.Rate, b.ToneAt, b.Search); end

        function listen(b, t, c, k, g)
            x = b.hear(k, true); if isempty(x), return; end
            b.links([b.links.tx] == t & [b.links.txCh] == c & [b.links.rx] == k) = [];
            for i = 1:size(x,2)
                m = b.measure(x(:,i));
                b.links(end+1) = struct('tx',t,'txCh',c,'rx',k,'rxCh',i,'txGain',g,'rxGain',b.rx{k}.gain(i), ...
                    'level',m.level,'snr',m.snr,'prominence',m.prominence,'offset',m.offset,'drop',NaN,'heard',m.prominence >= 10, ...
                    'on',usrptest.medianSpectrum(x(:,i), b.Rate, 2048),'off',[]);
            end
        end

        function listenAfterwards(b, t, c)
            % the transmitter is off now: a real signal must be gone
            for k = b.open()
                here = find([b.links.tx] == t & [b.links.txCh] == c & [b.links.rx] == k);
                if isempty(here), continue; end
                b.rx{k}.setGain([b.links(here).rxGain]);
                clock = tic; gone = false;
                while ~gone && toc(clock) <= b.settings.startWait
                    x = b.hear(k); if isempty(x), break; end
                    gone = true;
                    for j = here
                        b.links(j).drop = b.links(j).level - b.measure(x(:,b.links(j).rxCh)).level;
                        b.links(j).off = usrptest.medianSpectrum(x(:,b.links(j).rxCh), b.Rate, 2048);
                        gone = gone && (~b.links(j).heard || b.links(j).drop >= 10);
                    end
                end
                for j = here, b.links(j).heard = b.links(j).heard && b.links(j).drop >= 10; end
            end
            strong = b.links([b.links.tx] == t & [b.links.txCh] == c & [b.links.prominence] >= 25);
            if ~isempty(strong) && all([strong.drop] < 3)             % still there, just as strong, for everybody
                b.stillOnAir(t);
            end
        end

        function stepReceiver(b, k)
            % raise the receive gain in steps; the signal must rise equally
            r = b.rx{k};
            for attempt = 1:2                                       % a second try, in case somebody walked past
                if isempty(b.hear(k, true)), return; end
                base = r.gain; n = numel(base); gains = nan(5,n); level = nan(5,n);
                for i = 1:5
                    r.setGain(base + 8*(i - 4));
                    x = b.hear(k); if isempty(x), return; end
                    for c = 1:n
                        m = b.measure(x(:,c)); s = usrptest.checkSamples(x(:,c));
                        if m.prominence >= 13 && s.clipped == 0 && s.peak < 0.9, gains(i,c) = r.gain(c); level(i,c) = m.level; end
                    end
                end
                r.setGain(base);
                b.rxSteps{k} = struct('gain',gains,'level',level);
                if all(arrayfun(@(c) followsGain(gains(:,c), level(:,c)), 1:n)), break; end
            end
        end

        function stepTransmitter(b, tx, t, c, used)
            % raise the transmit gain in steps; the received signal must rise equally
            L = b.links([b.links.tx] == t & [b.links.txCh] == c & [b.links.heard]);
            if isempty(L), return; end
            if any([L.rx] ~= t), L = L([L.rx] ~= t); end
            [~, i] = max([L.snr]); L = L(i); k = L.rx;
            gains = used + [-18 -12 -6 0];
            gains = gains(gains >= 0 & L.prominence + gains - L.txGain >= 16);     % leave out steps that are too weak to hear
            if isempty(b.hear(k, true)), return; end                % sets the receive gain at the strongest step
            for attempt = 1:2
                fresh = attempt == 2 || b.lazyGain; level = nan(size(gains));
                for i = 1:numel(gains)
                    b.silence(tx, t);
                    try
                        b.sendTone(tx, t, c, gains(i), fresh, k);
                    catch e
                        if fresh, rethrow(e); end                   % a fault of the transmitter
                        b.log.keep([b.radios(t).serial ': changing the gain without reconnecting'], e);
                        break
                    end
                    x = b.hear(k); if isempty(x), return; end
                    m = b.measure(x(:,L.rxCh)); if m.prominence >= 13, level(i) = m.level; end
                end
                [ok, g] = followsGain(gains, level);
                if ok && ~isempty(g), b.lazyGain = fresh; break; end
            end
            b.txSteps{t,c} = struct('gain',gains,'level',level);
        end

        % ================= public signals =================
        function listenToTheAir(b)
            % For radios that no other radio sends to: do their antennas bring in
            % the public signals that are almost always there?
            [f, band, ~, guard] = usrptest.publicBands(); all = [f guard];
            for k = intersect(b.open(), find(b.focus))
                if any([b.links.rx] == k & [b.links.tx] ~= k & [b.links.heard]), continue; end
                b.log.say(sprintf('%s listens to public signals from the air', b.log.label(k, b.radios)));
                n = b.radios(k).rxChannels; P = nan(numel(all), n);
                for i = 1:numel(all)
                    b.rx{k}.resetGain(); b.rx{k}.tune(all(i));
                    x = b.hear(k, true); if isempty(x), break; end
                    for c = 1:n, P(i,c) = usrptest.checkSamples(x(:,c)).level - b.rx{k}.gain(c); end     % as it arrives at the input
                end
                if isempty(b.rx{k}), continue; end
                over = nan(numel(f), n);                            % above the quietest place in or next to the same band
                for q = 1:numel(guard), over(band == q,:) = P(band == q,:) - min(P([find(band == q) numel(f)+q],:), [], 1); end
                a = struct('f',f, 'over',over, 'heard',sum(over >= b.Clear) >= 2, 'level',P(1:numel(f),:), 'gain',[], 'steps',[]);
                [~, a.best] = max(median(over(:,a.heard | ~any(a.heard)), 2));      % strongest frequency
                b.rx{k}.resetGain(); b.rx{k}.tune(f(a.best));
                if any(a.heard), a = b.stepOnAir(a, k); end
                b.air{k} = a;
                if any(a.heard), b.log.keepAir(struct('radio',b.radios(k).serial, 'f',f, 'over',over)); end
                if ~isempty(b.rx{k}), b.rx{k}.resetGain(); b.rx{k}.tune(b.f0); end
            end
        end

        function a = stepOnAir(b, a, k)
            % gain steps on the strongest public signal
            if isempty(b.hear(k, true)), return; end
            base = b.rx{k}.gain; a.gain = nan(5,numel(base)); a.steps = a.gain;
            for i = 1:5
                b.rx{k}.setGain(base + 8*(i - 4));
                x = b.hear(k); if isempty(x), return; end
                for c = 1:numel(base)
                    s = usrptest.checkSamples(x(:,c));
                    if s.clipped == 0 && s.peak < 0.9, a.gain(i,c) = b.rx{k}.gain(c); a.steps(i,c) = s.level; end
                end
            end
        end

        % ================= verdicts =================
        function v = of(b, t, c, k, field)
            v = [b.links([b.links.tx] == t & [b.links.txCh] == c & [b.links.rx] == k).(field)];
        end

        function solveClocks(b)
            % offsets are differences between two radios; find each radio's own error
            L = b.links([b.links.heard] & [b.links.tx] ~= [b.links.rx]);
            if isempty(L), return; end
            A = zeros(numel(L), numel(b.radios));
            for i = 1:numel(L), A(i,L(i).tx) = 1; A(i,L(i).rx) = -1; end
            p = (pinv(A)*[L.offset].').'/b.f0*1e6;
            seen = any(A ~= 0, 1); p = p - median(p(seen)); p(~seen) = 0;
            b.ppm = p; off = abs(p); pair = nnz(seen) == 2;         % of two radios only the difference is known
            if pair, off(seen) = max(p(seen)) - min(p(seen)); end
            for k = find(seen & b.focus)
                test = 'Transmit'; if b.radios(k).txChannels == 0, test = 'Receive'; end
                if off(k) <= 10
                    b.log.add(b.radios(k).serial, test, 0, 'PASS', sprintf('frequency within %.1f ppm of the other radio%s', max(off(k), 0.1), repmat('s', 1, ~pair)));
                    continue
                end
                who = 'Its clock is off'; more = '';
                if pair
                    who = ['Its clock or the one of ' b.log.label(find(seen & (1:numel(p)) ~= k), b.radios) ' is off']; more = ' A third radio would show which one it is.';
                end
                b.log.add(b.radios(k).serial, test, 0, 'WARN', sprintf('frequency is %.0f ppm off', off(k)), ...
                    sprintf('%s, by about %.0f kHz at %.0f MHz. A healthy radio stays within a few ppm. Check for an external or GPS clock setting.%s', who, off(k)*b.f0/1e9, b.f0/1e6, more));
            end
        end

        function judgeTransmit(b)
            for t = find(b.focus)
                name = b.radios(t).serial;
                if b.radios(t).txChannels == 0, b.log.add(name, 'Transmit', 0, 'N/A', 'receive-only hardware'); continue; end
                alone = false;
                for c = 1:b.radios(t).txChannels
                    L = b.links([b.links.tx] == t & [b.links.txCh] == c);
                    if isempty(L)
                        if ~b.log.has(name, 'Transmit', 'FAIL'), b.log.add(name, 'Transmit', c, 'SKIP', 'not tested', 'No radio was able to listen.'); end
                        continue
                    end
                    H = L([L.heard]); far = H([H.rx] ~= t); listeners = unique([L([L.rx] ~= t).rx]);
                    port = sprintf('Check the antenna on the TX/RX port of channel %d (RF %s).', c, char('A'+c-1));
                    if ~isempty(far)
                        [~, i] = max([far.snr]);
                        value = sprintf('heard by %d of %d other radios, up to %s', numel(unique([far.rx])), numel(listeners), overNoise(far(i).snr));
                        b.judgeLevel(name, 'Transmit', c, value, b.behindTx(t, c, false), b.isFaint(far(i)), [port ' If it is fine, this transmitter is faulty.']);
                    elseif ~isempty(H) && isempty(listeners)
                        % leaking across the board is not the same for both channels, so a gap is a warning, not a verdict
                        behind = b.behindTx(t, c, true); if behind > b.Broken, behind = b.Broken; end
                        b.judgeLevel(name, 'Transmit', c, sprintf('heard by its own receiver, %s', overNoise(max([H.snr]))), behind, false, ...
                            [port ' If it is fine, this transmitter may be faulty. Test it with a second radio.']); alone = true;
                    elseif ~isempty(H)
                        b.log.add(name, 'Transmit', c, 'FAIL', 'only its own receiver hears it', port);
                    else
                        b.log.add(name, 'Transmit', c, 'FAIL', 'nobody hears it', [port ' If it is fine, this transmitter is not working.']);
                    end
                    s = b.txSteps{t,c};
                    if ~isempty(s), b.judgeSteps(name, 'Transmit', c, s.gain, s.level, 'transmit power'); end
                end
                if alone
                    b.log.add(name, 'Transmit', 0, 'INFO', 'the antennas are not proven', ['Only its own receiver could listen, and signals also leak across the board. ' ...
                        'Connect a second B210 or a 2955 to prove the transmit antennas.']);
                end
            end
        end

        function d = behindTx(b, t, c, own)
            % how much weaker this channel arrives than the best channel of the same radio, at the same inputs
            d = [];
            for l = b.links([b.links.tx] == t & [b.links.txCh] == c & ([b.links.rx] ~= t | own) & [b.links.heard])
                S = b.links([b.links.tx] == t & [b.links.rx] == l.rx & [b.links.rxCh] == l.rxCh & [b.links.heard]);
                d(end+1) = max(pathGain(S)) - pathGain(l); %#ok<AGROW>
            end
            d = median(d);
        end

        function d = behindRx(b, k, c, own)
            % how much weaker this input hears than the best input of the same radio, for the same senders
            L = b.links([b.links.rx] == k & ([b.links.tx] ~= k | own)); d = [];
            for s = unique([[L.tx].' [L.txCh].'], 'rows').'
                S = L([L.tx] == s(1) & [L.txCh] == s(2));
                if ~any([S.heard]), continue; end                   % a dead sender says nothing about the inputs
                d(end+1) = max(pathGain(S)) - pathGain(S([S.rxCh] == c)); %#ok<AGROW>
            end
            d = median(d);
        end

        function yes = isFaint(b, l), yes = l.tx ~= l.rx && l.snr + (55 - l.txGain) < b.Faint; end

        function judgeLevel(b, name, test, c, value, behind, faint, advice)
            if behind > b.Broken
                b.log.add(name, test, c, 'FAIL', value, sprintf('%.0f dB weaker than the other channels of this radio. %s', behind, advice));
            elseif behind > b.Weak
                b.log.add(name, test, c, 'WARN', value, sprintf('%.0f dB weaker than the other channels of this radio. %s', behind, advice));
            elseif faint
                b.log.add(name, test, c, 'WARN', value, 'Very weak for radios standing within a few metres. Check the antennas at both ends, or move the radios closer together.');
            else
                b.log.add(name, test, c, 'PASS', value);
            end
        end

        function judgeSteps(b, name, test, c, gain, level, what)
            [ok, g] = followsGain(gain, level);
            if isempty(g), b.log.add(name, test, c, 'INFO', [what ': gain steps not measured, too few usable levels']); return; end
            value = sprintf('%s follows its gain: 10 dB more gives %.1f dB', what, 10*g.slope);
            if ok, b.log.add(name, test, c, 'PASS', value);
            elseif abs(g.slope - 1) <= 0.5
                b.log.add(name, test, c, 'WARN', value, 'It should be close to 10 dB. People who move near the antennas can cause this. Test again while nobody moves.');
            else, b.log.add(name, test, c, 'FAIL', value, 'It should be close to 10 dB. The gain control of this channel is not working properly.');
            end
        end

        function judgeReceive(b)
            H = b.links([b.links.heard]);
            proven = unique([H([H.rx] ~= [H.tx]).tx]);              % senders that some other radio heard
            for k = find(b.focus & ~b.broken)
                name = b.radios(k).serial; tested = false; alone = false; faint = false;
                foreign = any(proven ~= k); a = b.air{k};
                for c = 1:b.radios(k).rxChannels
                    L = H([H.rx] == k & [H.rxCh] == c); n = b.noise{k}(c);
                    own = ~foreign && ~any([L.tx] ~= k);
                    if ~own, L = L([L.tx] ~= k); end
                    dead = '';
                    if ~n.alive, dead = 'It delivers no changing data. This channel looks dead.';
                    elseif n.rise < 6, dead = 'Even its noise does not rise with gain, so the receive path looks dead.'; end
                    if ~isempty(L)
                        [~, i] = max([L.snr]); best = L(i); tested = true;
                        who = b.radios(best.tx).serial; if own, who = 'its own transmitter'; alone = true; end
                        b.log.add(name, 'Receive', c, 'PASS', sprintf('hears %s, %s', who, overNoise(best.snr)));
                        b.judgeLevel(name, 'Signal strength', c, sprintf('%.0f dBFS at gain %.0f, %s', best.level, best.rxGain, overNoise(best.snr)), ...
                            b.behindRx(k, c, own), b.isFaint(best), 'Check the antenna and cable on this input.');
                        s = b.rxSteps{k};
                        if ~isempty(s), b.judgeSteps(name, 'Signal strength', c, s.gain(:,c), s.level(:,c), 'level'); end
                    elseif foreign
                        tested = true; if isempty(dead), dead = 'It hears noise but not the test signal. Check the antenna on this input.'; end
                        b.log.add(name, 'Receive', c, 'FAIL', 'does not hear the test signal', dead); continue
                    end
                    if foreign, continue; end
                    if ~isempty(a) && any(a.heard)
                        known = b.judgeAir(name, a, c, dead, isempty(L), n.rise); tested = tested || known; faint = faint || ~known;
                    elseif isempty(L) && isempty(dead)
                        b.log.add(name, 'Receive', c, 'PASS', sprintf('delivers data, its noise rises %.0f dB with gain', n.rise));
                    elseif isempty(L)
                        b.log.add(name, 'Receive', c, 'FAIL', 'no sign of a working receive path', dead);
                    end
                end
                antennas = ~isempty(a) && any(a.heard) && ~faint;   % every antenna was judged by public signals
                if ~tested
                    b.log.add(name, 'Signal strength', 0, 'SKIP', 'not tested', ['No signal reaches it, not even public radio or mobile networks. Either no antenna is connected or ' ...
                        'the room is shielded, such as a basement. Connect a B210 to test it with a real test signal.']);
                elseif faint && ~alone
                    b.log.add(name, 'Signal strength', 0, 'SKIP', 'not tested on every input', ['Public signals are too weak here to judge every antenna. ' ...
                        'Try a place near a window, or connect a B210 to test it with a real test signal.']);
                elseif alone && ~antennas
                    b.log.add(name, 'Receive', 0, 'INFO', 'the antennas are not proven', ['It could only listen to its own transmitter, and signals also leak across the board. ' ...
                        'Connect a second B210 to prove the receive antennas.']);
                end
            end
        end

        function known = judgeAir(b, name, a, c, dead, only, rise)
            % Compare each input with the others of the same radio, on public signals.
            % known is false when the signals are too weak to say anything.
            best = max(a.over, [], 2); [~, order] = sort(best, 'descend'); top = order(1:5); top = top(best(top) >= b.Weak);
            behind = 0; if numel(top) >= 2, behind = median(max(a.level(top,:), [], 2) - a.level(top,c)); end
            known = true; why = 'Check the antenna and cable on this input.';
            if ~a.heard(c) && (~isempty(dead) || behind >= b.Weak)
                if ~isempty(dead), why = dead; end
                b.log.add(name, 'Receive', c, 'FAIL', 'does not hear the public signals that its other inputs hear', why); return
            elseif ~a.heard(c)
                known = false;
                if only, b.log.add(name, 'Receive', c, 'PASS', sprintf('delivers data, its noise rises %.0f dB with gain', rise)); end
                return
            end
            b.log.add(name, 'Receive', c, 'PASS', sprintf('hears public signals from the air on %d of %d frequencies', nnz(a.over(:,c) >= b.Clear), numel(a.f)));
            [strongest, i] = max(a.over(:,c));
            b.judgeLevel(name, 'Signal strength', c, sprintf('strongest signal from the air at %.1f MHz, %.0f dB above the noise', a.f(i)/1e6, strongest), ...
                behind, false, 'Check the antenna and cable on this input.');
            [~, g] = followsGain(a.gain(:,c), a.steps(:,c));
            if isempty(g), return; end
            value = sprintf('level follows its gain: 10 dB more gives %.1f dB', 10*g.slope);
            if abs(g.slope - 1) <= 0.3, b.log.add(name, 'Signal strength', c, 'PASS', value);
            elseif g.slope < 0.3, b.log.add(name, 'Signal strength', c, 'FAIL', value, 'It should be close to 10 dB. The gain control of this channel is not working properly.');
            else, b.log.add(name, 'Signal strength', c, 'INFO', [value ' (public signals vary, so this is only a rough check)']);
            end
        end

        % ================= continuous reception =================
        function steadyStreams(b)
            for k = find(b.focus & ~b.broken & ~[b.radios.isTwinRX])      % a 2955 does this in the direction finding test
              name = b.radios(k).serial; n = b.radios(k).rxChannels;
              b.log.say(sprintf('%s receives without a break', b.log.label(k, b.radios)));
              for attempt = 1:2
                try
                    b.rx{k} = b.receiver(k, b.Rate, 1:n, b.f0, Samples=50000, Steady=true);
                    for i = 1:10, b.rx{k}.next(); end               % the first frames are allowed to stumble
                    bad = 0;
                    for i = 1:60, [~, lost] = b.rx{k}.next(); bad = bad + lost; end
                    if bad > 0 && attempt == 1, b.closeReceiver(k); continue; end      % a second chance for a busy computer
                    value = sprintf('%d x 1 MS/s for 3 s, %d of 60 blocks with lost samples', n, bad);
                    if bad == 0,     b.log.add(name, 'Receive', 0, 'PASS', value);
                    elseif bad <= 3, b.log.add(name, 'Receive', 0, 'WARN', value, 'The computer was briefly too busy. Close other programs and test again.');
                    else,            b.log.add(name, 'Receive', 0, 'FAIL', value, 'The connection cannot keep up. Check the cable and the USB 3 port.');
                    end
                    b.closeReceiver(k); break
                catch e
                    if attempt == 1, b.closeReceiver(k); b.log.keep([name ': continuous reception, first try'], e);
                    else, b.drop(k, e, 'Continuous reception failed'); end
                end
              end
            end
        end

        % ================= direction finding =================
        function directionFinding(b)
            % Set up like the direction finding example of MathWorks: four inputs at
            % 1 MS/s, frames of 4000 samples, gain 60. No data may get lost, and the phase
            % between the inputs, which gives the angle, has to hold still.
            for k = find(b.focus & ~b.broken & [b.radios.isTwinRX])
                name = b.radios(k).serial; test = 'Direction finding'; count = 500; size1 = 4000;
                b.log.say(sprintf('%s receives on all inputs as for direction finding', b.log.label(k, b.radios)));
                [t, c] = b.pickSender(k); tx = []; why = 'That needs the test signal of a B210. Connect one, and this radio is tested again.';
                x = complex(zeros(size1, 4, count, 'single'));      % before the stream starts, because it takes time
                if t > 0
                    L = b.links([b.links.heard] & [b.links.rx] == k & [b.links.tx] == t & [b.links.txCh] == c);
                    try
                        tx = usrptest.Transmitter(b.radios(t), b.Rate, b.f0, 1:b.radios(t).txChannels, b.settings);
                        tx.start(c, b.tone, max([L.txGain]), true, 0);
                    catch e, b.log.keep([b.radios(t).serial ': sending for the direction finding test'], e); b.closeTransmitter(tx, t); tx = [];
                        why = ['The B210 ' b.radios(t).serial ' could not send the test signal for it. Test again.'];
                    end
                end
                try
                    b.rx{k} = b.receiver(k, b.Rate, 1:4, b.f0, struct('Samples',size1, 'Steady',true));
                    if ~isempty(tx) && ~isempty(L), b.rx{k}.setGain(min(60, min([L.rxGain]))); end
                    for i = 1:6, b.rx{k}.next(); end                % the first frames are allowed to stumble
                    clock = tic; ready = isempty(tx);
                    while ~ready && toc(clock) <= b.settings.startWait
                        [~, clear] = usrptest.measurePhase(b.rx{k}.next()); ready = all(clear);
                    end
                    bad = 0; whole = false(1,count); clock = tic;
                    for i = 1:count
                        [y, lost] = b.rx{k}.next(); bad = bad + lost; x(:,:,i) = y; whole(i) = ~lost;
                    end
                    seconds = toc(clock); if strcmp(b.log.mode, 'virtual'), seconds = NaN; end
                    b.log.keep([name ': direction finding'], sprintf('%d frames in %.2f s, %d incomplete', count, seconds, bad));
                    [status, value] = usrptest.judgeFrames(bad, count, seconds, count*size1/b.Rate);
                    dead = find(~any(any(x, 1), 3));
                    if ~isempty(dead)
                        b.log.add(name, test, 0, 'FAIL', value, sprintf('Input %s delivers only zeros.', strjoin(compose('%d', dead), ' and ')));
                    elseif strcmp(status, 'FAIL')
                        b.log.add(name, test, 0, 'FAIL', value, ['The network connection loses data. ' b.linkHint(k)]);
                    else
                        b.log.add(name, test, 0, 'PASS', value);
                    end
                    if isempty(tx)
                        b.log.add(name, test, 0, 'INFO', 'the phase between the inputs was not checked', why);
                    elseif any(whole)
                        phase = nan(count, 4); clear = false(count, 4);
                        for i = find(whole), [phase(i,:), clear(i,:)] = usrptest.measurePhase(double(x(:,:,i))); end
                        [status, value, note] = usrptest.judgePhase(phase, clear, size1/b.Rate);
                        b.log.add(name, test, 0, status, value, note);
                    end
                    b.closeReceiver(k);
                catch e
                    b.closeReceiver(k); b.log.keep([name ': direction finding'], e); b.blame(k, test, 'Reception on all inputs failed', e);
                end
                b.closeTransmitter(tx, t);
            end
        end

        % ================= bandwidth =================
        function bandwidths(b)
            for k = find(b.focus & ~b.broken)
                name = b.radios(k).serial;
                if b.noBursts(k)
                    b.log.add(name, 'Bandwidth', 0, 'INFO', 'the bandwidth was not measured', 'MATLAB can read this radio only as a continuous stream, not in bursts. Direction finding works that way.'); continue
                end
                b.log.say(sprintf('%s tries higher and higher sample rates', b.log.label(k, b.radios)));
                is2955 = b.radios(k).isTwinRX; rates = [10 20 40]*1e6; if is2955, rates = [10 25 50 100]*1e6; end
                if is2955 && b.radios(k).gbps <= 1, rates = [10 25]*1e6; end      % more does not fit through the cable
                best = 0; width = ''; b.radios(k).bandwidth = 0;
                [ok, m, why] = b.tryRate(k, 5e6, 1:b.radios(k).rxChannels);
                if ok
                    for c = 1:numel(m), b.judgeBand(k, c, m(c), 5e6); end
                else
                    status = 'FAIL'; if is2955, status = 'INFO'; end      % direction finding only needs 1 MS/s, and that was tested
                    b.log.add(name, 'Bandwidth', 0, status, sprintf('loses samples with %d channels at 5 MS/s', b.radios(k).rxChannels), [b.linkHint(k) why]);
                    rates = [5e6 rates]; %#ok<AGROW>
                end
                for rate = rates
                    [ok, m, why] = b.tryRate(k, rate, 1);
                    if ~ok, break; end
                    best = rate;
                    if m(1).received, width = [', ' m(1).short]; b.radios(k).bandwidth = m(1).width;
                    elseif rate <= b.settings.minimumRate, b.judgeBand(k, 1, m(1), rate); end
                end
                b.radios(k).bestRate = best;
                value = sprintf('one channel up to %g MS/s without losing samples%s', best/1e6, width);
                if best >= b.settings.minimumRate, b.log.add(name, 'Bandwidth', 0, 'PASS', value);
                elseif is2955, b.log.add(name, 'Bandwidth', 0, 'INFO', value, ['This is enough for direction finding, but not for wide signals. ' b.linkHint(k) why]);
                else, b.log.add(name, 'Bandwidth', 0, 'FAIL', value, [b.linkHint(k) why]); end
            end
        end

        function judgeBand(b, k, c, m, rate)
            if b.log.has(b.radios(k).serial, 'Receive', 'FAIL', c), return; end      % already known not to receive
            name = b.radios(k).serial; at = sprintf(' at %g MS/s', rate/1e6);
            if m.received
                b.log.add(name, 'Bandwidth', c, 'PASS', [m.text at]);
            elseif m.weak                                           % too little signal to tell
                b.log.add(name, 'Bandwidth', c, 'WARN', ['signal too weak to measure the bandwidth' at], 'Check the antenna and cable on this input, or move the radios closer together.');
            else
                b.log.add(name, 'Bandwidth', c, 'FAIL', [m.text at], 'Part of the band is missing on this channel, or the computer could not send that fast.');
            end
        end

        function hint = linkHint(b, k)
            if ~b.radios(k).isTwinRX
                hint = 'Plug it straight into a USB 3 port of the computer (often blue), without a hub, and use a USB 3 cable.';
                if b.radios(k).usb == 2, hint = ['It is connected at USB 2 speed. ' hint]; end
            else
                hint = 'Connect the radio straight to a network port of the computer that is used for nothing else, close other programs, and leave the Windows settings of the network card as they are. If that does not help, try another network port or a Gigabit USB network adapter: some network drivers lose data.';
            end
        end

        function [t, c] = pickSender(b, k)
            % the radio itself if its transmitter works, otherwise the one it hears best;
            % never one that it did not hear in the tone test
            t = 0; c = 0;
            L = b.links([b.links.heard] & [b.links.rx] == k); L = L(~b.badSender([L.tx]));
            if any([L.tx] == k), L = L([L.tx] == k); end
            if isempty(L), return; end
            [~, i] = max([L.snr]); t = L(i).tx; c = L(i).txCh;
        end

        function [ok, m, why] = tryRate(b, k, rate, channels)
            % Bursts of a tenth of a second at this rate: complete, and carrying the whole test signal?
            % Three tries, because a busy computer loses a burst now and then.
            % A B210 must not be set up for sending and receiving at the same moment: the
            % receiver connects first, or in the second try the transmitter does.
            name = b.radios(k).serial; ok = false; m = []; why = ''; needed = rate <= b.settings.minimumRate; burst = burstOf(rate);
            for attempt = 1:3
                tx = []; tones = []; r = []; t = b.pickSender(k); lost = false;
                first = attempt == 2 || t == k && b.sendsFirst(k);          % the transmitter
                if t > 0 && first, [tx, tones, t] = b.startSender(k, rate, numel(channels), needed); end
                try
                    f = b.settings.wideFrequency; if t == 0, f = b.Quiet(1); end
                    r = b.receiver(k, rate, channels, f, burst);
                    if ~first
                        [~, lost] = readBurst(r, burst.Frames, 1);
                        if t > 0 && ~lost, [tx, tones, t] = b.startSender(k, rate, numel(channels), needed); end
                    end
                    if isempty(tones) && f ~= b.Quiet(1), r.tune(b.Quiet(1)); end
                    if ~lost
                        for again = [true false]                    % a transmission that has died gets one more chance
                            [ok, m, x, i] = b.receiveBand(r, rate, tones);
                            if ~ok || isempty(tones) || m(i).received || ~tx.revive(again), break; end
                        end
                        if ok && m(i).received, b.keepSpectrum(k, rate, x(:,i), m(i), r.frequency); end
                    end
                catch e                                             % an overflow inside a burst arrives as an error
                    ok = false; b.log.keep(sprintf('%s: receiving at %g MS/s', name, rate/1e6), e);
                    why = [' MATLAB said: ' usrptest.oneLine(e.message)];
                    if needed && strcmp(e.identifier, 'usrptest:notOnAir'), b.blameSender(t, rate, e); end
                end
                b.closeTransmitter(tx, t);
                if ok && ~isempty(tones) && m(i).received, b.mustBeSilent(r, rate, tones, t, i); end
                if ~isempty(r), r.close(); end
                if ok || ~needed && attempt == 2, return; end
            end
        end

        function [tx, tones, t] = startSender(b, k, rate, receiving, needed)
            % a B210 that cannot send is charged for it itself, and another one may take over
            tx = []; tones = []; [t, c] = b.pickSender(k);
            while t > 0
                try
                    [tx, tones] = b.sendWideband(k, t, c, rate, receiving); return
                catch e
                    b.log.keep(sprintf('%s: sending at %g MS/s', b.radios(t).serial, rate/1e6), e);
                    if ~needed, return; end                         % only the speed it must reach counts
                    b.blameSender(t, rate, e);
                    [t, c] = b.pickSender(k);
                end
            end
        end

        function blameSender(b, t, rate, e)
            b.badSender(t) = true;
            b.blame(t, 'Transmit', sprintf('could not send the wideband signal at %g MS/s', rate/1e6), e);
        end

        function mustBeSilent(b, r, rate, tones, t, input)
            % the sender was told to stop: its signal has to go away
            burst = burstOf(rate); clock = tic;
            try
                while toc(clock) <= b.settings.startWait
                    x = readBurst(r, burst.Frames, max(ceil(0.016*rate/burst.Samples), 1));
                    if ~combResult(x(round(0.002*rate)+1:end,input), rate, tones).received, return; end
                end
            catch e
                b.log.keep([r.radio.serial ': listening after the transmitter was switched off'], e); return
            end
            r.close(); b.stillOnAir(t);
        end

        function stillOnAir(b, t)
            error('usrptest:stuck', '%s keeps transmitting after it was told to stop. Unplug it, then run the test again.', b.radios(t).serial);
        end

        function [tx, tones] = sendWideband(b, k, t, c, rate, receiving)
            f = b.settings.wideFrequency; sendRate = min(rate, 50e6);
            channels = c;
            if t == k && receiving == 2, channels = [1 2]; end      % a B210 cannot run two receive and one transmit channel
            [w, tones] = usrptest.makeComb(sendRate, 0.8*sendRate, usrptest.Transmitter.Amplitude);
            tones = tones + (b.ppm(t) - b.ppm(k))*1e-6*f;           % known clock difference
            tx = usrptest.Transmitter(b.radios(t), sendRate, f, channels, b.settings);
            tx.start(c, w, b.settings.maxTransmitGain, false, b.aside(t, k));
        end

        function [ok, m, x, best] = receiveBand(b, r, rate, tones)
            % With a test signal: measure fresh bursts until the whole signal arrives on
            % every channel that can hear. A gap is reported only if that never happens:
            % right after a start or a change, a burst may hold half or old signals.
            % Without one, the receiver's own noise shows which band it passes.
            m = []; best = 1; clock = []; burst = burstOf(rate); byNoise = isempty(tones); spot = 1;
            hears = arrayfun(@(c) ~b.log.has(r.radio.serial, 'Receive', 'FAIL', c), r.channels);
            if byNoise, r.setGain(r.highestGain - 8); end
            while true
                [x, lost] = readBurst(r, burst.Frames, max(ceil(0.016*rate/burst.Samples), 1));
                if isempty(clock), clock = tic; end                 % setting up the radio takes seconds and does not count
                ok = ~lost;
                if lost, return; end
                over = arrayfun(@(i) usrptest.checkSamples(x(:,i)).clipped > 0, 1:numel(hears));
                if any(over & r.gain > 0), r.setGain(r.gain - 15*over); continue; end
                x = x(round(0.002*rate)+1:end,:); m = [];
                for i = 1:numel(hears)
                    if byNoise, one = noiseResult(x(:,i), rate); else, one = combResult(x(:,i), rate, tones); end
                    m = [m one]; %#ok<AGROW>
                end
                [~, best] = max([m.width]); good = all([m(hears).received]);
                if good || byNoise && spot == numel(b.Quiet) || ~byNoise && toc(clock) > b.settings.startWait, return; end
                if byNoise, spot = spot + 1; r.tune(b.Quiet(spot)); end     % maybe somebody transmits here: look elsewhere
            end
        end

        function keepSpectrum(b, k, rate, x, m, centre)
            [P, freq] = usrptest.medianSpectrum(x, rate, 2^round(log2(rate/2.5e3)));
            b.log.keepComb(struct('radio',b.radios(k).serial,'rate',rate,'freq',freq,'P',P,'centre',centre,'byNoise',m.byNoise));
        end
    end
end

function m = combResult(x, rate, tones)
q = usrptest.measureComb(x, rate, tones, 25e3);
m = struct('received',q.fraction >= 0.9, 'width',q.bandwidth, 'weak',q.strength < 20, 'byNoise',false, ...
    'short',sprintf('%.1f MHz wide signal received', q.bandwidth/1e6), 'text','');
if m.received, m.text = sprintf('%.1f MHz test signal received, level varies %.0f dB,', q.bandwidth/1e6, q.spread);
else, m.text = sprintf('only %.0f %% of the test signal arrives', 100*q.fraction); end
end

function m = noiseResult(x, rate)
[width, share] = usrptest.noiseBandwidth(x, rate);
m = struct('received',share >= 0.6, 'width',width, 'weak',false, 'byNoise',true, ...
    'short',sprintf('its own noise fills %.1f MHz', width/1e6), 'text','');
if m.received, m.text = sprintf('its own noise fills %.1f MHz', width/1e6);
else, m.text = sprintf('its own noise fills only %.1f MHz', width/1e6); end
end

function g = pathGain(L), g = [L.level] - [L.rxGain] - [L.txGain]; end

function s = burstOf(rate)
% a tenth of a second, in frames of a handy size
s.Samples = max(131072, 2^nextpow2(rate*0.005)); s.Frames = max(ceil(0.1*rate/s.Samples), 2);
end

function [ok, g] = followsGain(gain, level)
% does the level rise with the gain? g is empty when there are too few points to tell
keep = ~isnan(level); ok = true; g = [];
if nnz(keep) < 3, return; end
g = usrptest.fitGain(gain(keep), level(keep));
ok = abs(g.slope - 1) <= 0.2 && g.worst <= 4;
end

function t = overNoise(snr)
if snr >= 0, t = sprintf('%.0f dB above the noise', snr); else, t = sprintf('weak, %.0f dB below the noise', -snr); end
end

function [x, lost] = readBurst(r, frames, keep)
% read one whole burst, but keep only its first part
x = []; lost = false;
for i = 1:frames
    [y, bad] = r.next(); lost = lost || bad;
    if i <= keep, x = [x; y]; end %#ok<AGROW>
end
end
