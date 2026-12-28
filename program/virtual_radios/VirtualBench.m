classdef VirtualBench < handle
%VIRTUALBENCH A simulated lab bench: radios, antennas, a room and some Wi-Fi.
%   Used only by the virtual test. Nothing here touches real hardware.
%   VirtualBench(name) builds a bench; see the scenario list in the constructor.

    properties (SetAccess = private)
        Scenario
        Radios
        CanOpen = {'B200','B210','X300','X310'}   % platforms the "installed" add-ons support
        Wifi = struct('centre',2.437e9,'dBm',-68,'duty',0.15)
        % public transmitters: centre, width and total power at a good antenna
        Public = struct('centre',{92e6 97.2e6 103.4e6 806e6 947.5e6 1842.5e6 2140e6 2655e6}, ...
            'width',{.15e6 .15e6 .15e6 10e6 10e6 20e6 10e6 20e6}, 'dBm',{-66 -61 -70 -58 -53 -48 -55 -60})
        AirSpread = 0, AirSeed = 0  % uneven public signals: plus or minus this many dB per input and station
        Plan = {}                   % what the person at the bench does next, one step per idle search
        OnAir = struct('radio',{},'channel',{},'carrier',{},'gain',{},'f',{},'a',{},'since',{},'delay',{})
        HighestGain = 0             % the strongest settings anybody transmitted with
        HighestAmplitude = 0
        StuckOn = false             % transmitters ignore every request to stop
        StuckWide = false           % ... only while they send a wide signal
        LazyGain = false            % a new transmit gain only counts after release
        StartDelay = 0.15           % seconds until a new transmission is really on air
        StopDelay = 0               % seconds until it is really gone
        StatusIsEarly = false       % isTransmitting says yes before anything is on air
        SetupClash = false          % nobody may use the receiver of a radio while its transmitter is being set up
        NonBlocking = false         % the receiver says "no data yet" at once instead of waiting for it
        ReleaseBreaksRx = false     % releasing the transmitter upsets the receiver of the same radio
        OpenedWrongImage = false    % a 2955 was opened although its image does not belong to this MATLAB
        Opened2955 = 0              % how often MATLAB opened a 2955
        Probed = 0                  % how often the image of a 2955 was read
        SwapAtProbe = Inf           % after this many readings another radio takes over the address
    end
    properties
        Prepared2955 = 0            % how often MATLAB was asked for a receiver object for a 2955
        AskedInDetail = false       % MATLAB's search looked into a 2955
    end
    properties (Access = private)
        Open = struct('radio',{},'role',{},'clock',{},'channels',{})
        Rng
        Pool                        % ready-made noise; a random piece of it is much faster than new noise
        Filtered = struct('key',{},'noise',{})
        Fading = struct('entry',{},'gone',{})
        Used = false, Idle = 0, Turns = 0, Impostor = []
    end

    methods (Static)
        function b = current(new)
            persistent bench
            if nargin > 0, bench = new; end
            if isempty(bench), bench = VirtualBench('healthy'); end
            b = bench;
        end
    end

    methods
        function b = VirtualBench(name)
            b.Scenario = name; b.Rng = RandStream('twister','Seed',7);      % every bench starts with the same noise
            r = [ radio('B210','','SIM30AD2D5',[0 0],1.2), radio('B210','','SIM30AD2F1',[1.2 0],-0.9), ...
                  radio('X310','192.168.10.2','SIM31AB0C7',[0.6 1.0],0.02), radio('X310','192.168.40.2','SIM31AB0D2',[1.8 0.9],-0.03) ];
            if any(strcmp(name, {'healthy','crash_when_fast'})), r(4).LinkRate = 200e6; end   % a 10 Gigabit link
            switch name
                case 'healthy'
                case 'no_radios',     r = r([]);
                case 'only_b210',     r = r(1:2);
                case 'one_b210',      r = r(1);
                case 'only_2955',     r = r(3);
                case 'only_2955_basement', r = r(3); b.Public = b.Public([]);
                case 'only_2955_no_antenna', r = r(3); r.NoAntenna = 2;
                case 'only_2955_dead_input', r = r(3); r.RxDead = 3;
                case 'only_2955_half_band', r = r(3); r.HalfBand = true;
                case 'only_2955_stuck_gain', r = r(3); r.GainStuck = true;
                case 'one_b210_basement', r = r(1); b.Public = b.Public([]);
                case 'typical'                                 % one B210 and one 2955; then the cable moves to the next 2955
                    r = r([1 3 4]); r(3).Address = r(2).Address; r(3).Plugged = false;
                    b.Plan = {@() b.plug(2,false), @() b.plug(3,true)};
                case 'cable_goes_back'                         % ... and back to the first one
                    r = r([1 3 4]); r(3).Address = r(2).Address; r(3).Plugged = false;
                    b.Plan = {@() b.plug(2,false), @() b.plug(3,true), @() b.plug(3,false), @() b.plug(2,true)};
                case 'repaired'                                % comes back with the missing antenna in place
                    r = r([1 3]); r(2).NoAntenna = 2;
                    b.Plan = {@() b.plug(2,false), @() 0, @() 0, @() b.repair(2)};
                case 'old_firmware_waiting'                    % nobody touches anything: no reason to test again
                    r = r([1 3]); r(2).Status = 'Not compatible';
                case 'firmware_fixed'                          % somebody loads the right image and restarts the radio
                    r = r([1 3]); r(2).Status = 'Not compatible';
                    b.Plan = {@() b.plug(2,false), @() 0, @() b.renew(2)};
                case 'start_fails_silently', r = r([1 3]); r(1).SilentStarts = 1;          % R2026a sends in the background and does not say that it failed
                case 'never_starts',  r = r([1 3]); r(1).SilentStarts = Inf;
                case 'dies_while_sending_wide', r = r([1 3]); r(1).SilentWide = 1;
                case 'must_send_first', r = r([1 3]); r(1).MustSendFirst = true;           % no transmission starts while its own receiver is open
                case 'must_send_first_alone', r = r(1); r.MustSendFirst = true;
                case 'probe_fails_once', r = r([1 3]); r(2).ProbeFailsAt = [1 3];          % reading the radio is sometimes not answered
                case 'cable_pulled',  r = r([1 3]); r(2).PulledAt = 30;                    % somebody moves the cable in the middle of the test
                case 'restless_people', r = r([1 3]); r(2).SoftGain = 0.7;                 % the level changes while the gain is stepped
                case 'b210_addon_only', r = r(1:2); b.CanOpen = {'B200','B210'};
                case 'no_bursts',     r = r([1 3]); r(2).NoBursts = true;                    % this 2955 only delivers a continuous stream
                case 'side_a_only',   r = r([1 3]); r(1).NoAntenna = 2;                    % side B of the B210 has no antennas
                case 'lent_out'                                % another program takes the B210, which has a loose antenna, and gives it back
                    r = r([1 3]); r(1).NoAntenna = 2; b.Plan = {@() b.lend(1,true), @() 0, @() 0, @() 0, @() b.lend(1,false)};
                case 'lost_reply'                              % one search misses a radio that is still there
                    r = r([1 3]); r(2).NoAntenna = 2; b.Plan = {@() b.hide(2)};
                case {'weak_air_1','weak_air_2','weak_air_3'}  % public signals just above the noise, uneven between inputs
                    r = r(3); b.weaken(str2double(name(end)));
                case 'weak_air_typical'
                    r = r([1 3]); b.weaken(4);
                case 'started_too_early'                       % nothing is connected yet
                    r = r(1); r.Plugged = false; b.Used = true;
                    b.Plan = {@() 0, @() 0, @() 0, @() b.plug(1,true)};
                case 'b210_joins_later'
                    r = r([1 3]); r(1).Plugged = false; b.Public = b.Public([]);
                    b.Plan = {@() b.plug(1,true)};
                case 'two_at_one_address'                      % both answer to 192.168.10.2, in turn
                    r = r([1 3 4]); r(3).Address = r(2).Address; b.Impostor = 3;
                case 'old_firmware',  r(3).Status = 'Not compatible';
                case 'busy',          r(2).Status = 'Busy';
                case 'missing_addon', b.CanOpen = {'B200','B210'};
                case 'usb2',          r(2).Usb = 2; r(2).LinkRate = 8e6;
                case 'dead_tx',       r(1).TxDead = 2;
                case 'dead_rx',       r(3).RxDead = 3;
                case 'no_antenna',    r(3).NoAntenna = 2;
                case 'silent',        r(2).Silent = true;
                case 'stuck_gain',    r(2).GainStuck = true;
                case 'half_band',     r(4).HalfBand = true;
                case 'clock_off',     r(2).Ppm = 35;
                case 'crash_on_air',  r(3).CrashOnAir = true;
                case 'tx_crash',      r(1).TxCrashAt = 3;            % fails in the middle of a gain sweep
                case 'no_antenna_and_dead_sender', r(3).NoAntenna = 2; r(1).TxDead = [1 2];
                case 'other_radio',   r = [r(1:3) radio('N200/N210/USRP2','192.168.10.9','SIM3140A01',[2 2],0)];
                case 'poor_antenna',  r(3).NoAntenna = 2; r(3).AntennaLoss = 25;
                case 'bare_2955',     r(3).NoAntenna = 1:4; r(3).AntennaLoss = 48;
                case 'weak_tx',       r(1).TxWeak = 2;               % its amplifier is dead, only a trace gets out
                case 'lost_burst',    r(4).LoseBurst = true;         % one burst is lost, the next ones are fine
                case 'slow_usb',      r(2).Hidden = 1;               % shows up only in the second search
                case 'stuck_on',      b.StuckOn = true;
                case 'wide_sender_fails', r(1).TxFailsAbove = 4e6;
                case 'cut_tx',        r = r([1 3]); r(1).TxCut = [1 2];   % only leaks across its own board
                case 'hiccup',        r(3).HiccupAt = 30;            % one driver error, fine after reconnecting
                case 'release_breaks_rx', b.ReleaseBreaksRx = true;
                case 'slow_start',    b.StartDelay = 0.7; b.StatusIsEarly = true;
                case 'slow_setup',    r = r(1); b.StartDelay = 0.7; b.StatusIsEarly = true; b.SetupClash = true;   % R2026a sets up in the background
                case 'start_fails_once', r(1).TxHiccup = true;       % fine after reconnecting
                case 'stuck_later',   r = r(1); b.StuckWide = true;
                case 'one_b210_weak_tx', r = r(1); r.TxWeak = 2;     % the amplifier of its second channel is dead
                case 'clock_2955',    r = r([1 3]); r(2).Ppm = 35;
                case 'clock_2955_two_b210', r = r(1:3); r(3).Ppm = 35;
                case 'clock_two_b210', r = r(1:2); r(2).Ppm = 35;
                case 'clock_second_2955'                       % like typical, but the clock of the second 2955 is off
                    r = r([1 3 4]); r(3).Address = r(2).Address; r(3).Plugged = false; r(3).Ppm = 35;
                    b.Plan = {@() b.plug(2,false), @() b.plug(3,true)};
                case 'check_repaired'                          % one loose antenna: works, but weak; comes back in order
                    r = r([1 3]); r(2).NoAntenna = 2; r(2).AntennaLoss = 25;
                    b.Plan = {@() b.plug(2,false), @() 0, @() 0, @() b.repair(2)};
                case 'bare_repaired'                           % all its antennas were forgotten, which also makes the B210 look weak
                    r = r([1 3]); r(2).NoAntenna = 1:4; r(2).AntennaLoss = 48;
                    b.Plan = {@() b.plug(2,false), @() 0, @() 0, @() b.repair(2)};
                case 'quick_swap_back'                         % the first 2955 fails, the second is tested, then the cable goes straight back
                    r = r([1 3 4]); r(3).Address = r(2).Address; r(3).Plugged = false; r(2).NoAntenna = 2;
                    b.Plan = {@() b.plug(2,false), @() b.plug(3,true), @() b.swap(3,2)};
                case 'not_waiting',   r = r([1 3]); b.NonBlocking = true;
                case 'two_b210_one_2955', r = r(1:3);
                case 'image_39_3',    r = r([1 3]); r(2).Image = '39.3'; r(2).Build = 'ccf87eb';   % the image of UHD 4.9
                case 'image_custom',  r = r([1 3]); r(2).Build = 'fffffff-dirty';                  % somebody's own image
                case 'image_unreadable', r = r([1 3]); r(2).Image = 'lost';
                case 'slow_to_connect', r = r([1 3]); r(2).ConnectFails = 3;    % does not answer at once while it is being set up
                case 'late_command',  r = r([1 3]); r(2).LateCommands = 2;
                case 'slow_network',  r = r([1 3]); r(2).LinkRate = 8e6;        % enough for direction finding, not for more
                case 'very_slow_network', r = r([1 3]); r(2).LinkRate = 2e6;    % not even enough for direction finding
                case 'one_card',      r = r([1 3]); r(2).Cards = 1;             % one of its two receiver cards is missing
                case 'slow_connect_not_waiting', r = r([1 3]); r(2).ConnectTime = 1.5; b.NonBlocking = true;
                case 'cannot_connect', r = r([1 3]); r(2).ConnectFails = Inf; r(2).ConnectError = 'Could not create a UHD driver using IP addr ''192.168.10.2''.';
                case 'swapped_after_reading'                   % another 2955 with another image takes the cable between reading and testing
                    r = r([1 3 4]); r(3).Address = r(2).Address; r(3).Image = '39.3'; r(3).Build = 'ccf87eb'; b.Impostor = 3; b.SwapAtProbe = 1;
                case 'swapped_while_testing'                   % ... or in the middle of the test
                    r = r([1 3 4]); r(3).Address = r(2).Address; r(3).Image = '39.3'; r(3).Build = 'ccf87eb'; b.Impostor = 3;
                case 'b210_joins_2955'
                    r = r([1 3]); r(1).Plugged = false; b.Plan = {@() b.plug(1,true)};
                case 'phase_drifts',  r = r([1 3]); r(2).PhaseDrift = 3;        % two of its inputs no longer share one clock
                case 'image_lost',    r = r([1 3]); r(2).NewImage = 'lost';   % loading another image was interrupted
                case 'new_image_and_stuck', r = r([1 3]); r(2).NewImage = '39.3'; b.StuckOn = true;
                case 'new_image',     r = r([1 3]); r(2).NewImage = '39.3';   % MATLAB puts another image on the 2955 when it is first used
                case 'used_elsewhere', r = r([1 3]); r(2).Elsewhere = true;   % another program holds the 2955: the search leaves it out
                case 'slow_stop',     b.StopDelay = 0.6;
                case 'crash_when_fast', r(4).FailsAbove = 30e6;
                case 'lazy_gain',     b.LazyGain = true;
                case 'passer_by',     r(3).FadeOnceAt = 44; r(2).FadeOnceAt = 37;   % one step of a gain sweep
                case 'very_close',    for k = 1:4, r(k).Place = r(k).Place/40; end
                case 'busy_wifi',     b.Wifi = wifi(-48, 0.3);
                case 'dead_tx_busy_wifi', b.Wifi = wifi(-48, 0.3); r(1).TxDead = [1 2];
                otherwise, error('VirtualBench:scenario', 'Unknown scenario "%s".', name);
            end
            b.Radios = r;
            b.Pool = complex(randn(b.Rng,2^20,1,'single'), randn(b.Rng,2^20,1,'single'))/sqrt(2);
        end

        % ---- connections ----
        function countProbe(b), b.Probed = b.Probed + 1; end
        function plug(b, k, in), b.Radios(k).Plugged = in; end
        function renew(b, k), b.Radios(k).Status = 'Success'; b.Radios(k).Plugged = true; b.Radios(k).Fresh = true; end
        function hide(b, k), b.Radios(k).Hidden = 1; end
        function lend(b, k, away), b.Radios(k).Elsewhere = away; end
        function weaken(b, seed), for i = 1:numel(b.Public), b.Public(i).dBm = b.Public(i).dBm - 27; end, b.AirSpread = 8; b.AirSeed = seed; end
        function repair(b, k), b.Radios(k).NoAntenna = []; b.Radios(k).Plugged = true; end
        function swap(b, out, in), b.plug(out, false); b.repair(in); end

        function r = search(b)
            % the radios that answer this time; while nobody uses a radio that
            % was tested before, the person at the bench does the next step
            if b.Used && isempty(b.Open) && ~isempty(b.Plan)
                b.Idle = b.Idle + 1;
                if b.Idle > 1, step = b.Plan{1}; b.Plan(1) = []; step(); b.Used = ~isempty(b.Plan) && ~any([b.Radios([b.Radios.Plugged]).Fresh]); end
            end
            here = [b.Radios.Hidden] == 0 & [b.Radios.Plugged] & ~[b.Radios.Elsewhere]; here(b.Impostor) = false;
            r = b.Radios(here);
            for k = 1:numel(b.Radios), b.Radios(k).Hidden = max(b.Radios(k).Hidden - 1, 0); end
        end
        function k = lookUp(b, address, serial)
            in = [b.Radios.Plugged];
            k = find(in & ((strcmp({b.Radios.Serial}, char(serial)) & ~isempty(char(serial))) | ...
                     (strcmp({b.Radios.Address}, char(address)) & ~isempty(char(address)))));
            if any(k == b.Impostor) && (b.Turns > 1 || b.Probed >= b.SwapAtProbe), k = b.Impostor; end      % the other radio at this address takes over
            if ~isempty(k), k = k(1); end
        end

        function k = connect(b, role, platform, address, serial, clock, channels)
            k = b.lookUp(address, serial);
            if isempty(k) || ~strcmp(b.Radios(k).Platform, platform)
                error('VirtualBench:notFound', 'Could not execute UHD driver command: no %s responds at "%s%s".', platform, address, serial);
            end
            r = b.Radios(k);
            if ~strcmp(r.Status, 'Success')
                error('VirtualBench:status', 'The radio is not available. Status: %s.', r.Status);
            end
            mine = b.Open([b.Open.radio] == k);
            if any(strcmp({mine.role}, role))
                error('VirtualBench:busy', 'The radio is busy: another System object already uses its %s side.', role);
            end
            if ~isempty(mine) && any([mine.clock] ~= clock)
                error('VirtualBench:clock', 'Transmit and receive on one radio must use the same master clock rate.');
            end
            if strcmp(platform,'B210') && max([channels mine.channels]) == 2 && clock > 30.72e6
                error('VirtualBench:clock', 'With two channels a B210 master clock is limited to 30.72 MHz.');
            end
            if strcmp(platform,'B210') && channels + sum([mine.channels]) == 3
                error('VirtualBench:channels', 'b200: 2 RX 1 TX and 1 RX 2 TX configurations not possible');   % as in the UHD source
            end
            if strcmp(platform,'X310')
                b.OpenedWrongImage = b.OpenedWrongImage || ~strcmp(r.Image,'39.2') || ~strcmp(r.Build,'6a990d9');
                b.Opened2955 = b.Opened2955 + 1;
            end
            if r.ConnectFails > 0
                b.Radios(k).ConnectFails = r.ConnectFails - 1;
                error('VirtualBench:setup', '%s', r.ConnectError);
            end
            pause(r.ConnectTime);
            if strcmp(role,'receive'), b.mayUse(k); end
            if ~isempty(b.Radios(k).NewImage), b.Radios(k).Image = b.Radios(k).NewImage; b.Radios(k).Build = 'ccf87eb'; b.Radios(k).Silent = strcmp(b.Radios(k).Image,'lost'); end
            if strcmp(role,'receive'), b.Radios(k).Upset = false; b.Turns = b.Turns + strcmp(platform,'X310'); end
            b.Used = true; b.Idle = 0; b.Radios(k).Fresh = false;
            b.Open(end+1) = struct('radio',k,'role',role,'clock',clock,'channels',channels);
        end

        function mayUse(b, k)
            if b.SetupClash && any(arrayfun(@(e) e.radio == k && toc(e.since) < e.delay, b.OnAir))
                error('VirtualBench:clash', 'Could not execute UHD driver command: the radio is being set up by another object.');
            end
        end

        function disconnect(b, k, role)
            if b.ReleaseBreaksRx && strcmp(role,'transmit') && any([b.Open.radio] == k & strcmp({b.Open.role},'receive')), b.Radios(k).Upset = true; end
            b.Open([b.Open.radio] == k & strcmp({b.Open.role}, role)) = [];
        end

        function passHiccup(b, k, calls)
            % a one-time driver error, or a cable that is pulled for good
            if calls >= b.Radios(k).PulledAt
                b.Radios(k).PulledAt = NaN; b.plug(k, false); b.Used = false;
                error('VirtualBench:gone', 'Could not execute UHD driver command: no response from the radio.');
            end
            if calls >= b.Radios(k).HiccupAt || b.Radios(k).Upset
                b.Radios(k).HiccupAt = NaN;
                error('VirtualBench:hiccup', 'Could not execute UHD driver command: timeout while waiting for data.');
            end
        end

        function lateCommand(b, k)
            if b.Radios(k).LateCommands > 0
                b.Radios(k).LateCommands = b.Radios(k).LateCommands - 1;
                error('VirtualBench:late', 'ErrLateCommand - A stream command was issued in the past');
            end
        end

        function yes = losesBurst(b, k), yes = b.Radios(k).LoseBurst; b.Radios(k).LoseBurst = false; end

        function yes = startsSilently(b, k, rate)
            % the driver says that it transmits, but nothing goes on air
            name = 'SilentStarts'; if rate > 2e6 && b.Radios(k).SilentWide > 0, name = 'SilentWide'; end
            yes = b.Radios(k).(name) > 0; b.Radios(k).(name) = max(b.Radios(k).(name) - 1, 0);
            yes = yes || b.Radios(k).MustSendFirst && any([b.Open.radio] == k & strcmp({b.Open.role}, 'receive'));
        end

        function countStart(b, k, rate)
            if b.Radios(k).TxHiccup, b.Radios(k).TxHiccup = false; error('VirtualBench:txHiccup', 'Could not execute UHD driver command in ''sendData_c'': timeout.'); end
            if rate > b.Radios(k).TxFailsAbove, error('VirtualBench:txFast', 'Could not execute UHD driver command in ''sendData_c'': timeout.'); end
            b.Radios(k).TxCrashAt = b.Radios(k).TxCrashAt - 1;
            if b.Radios(k).TxCrashAt <= 0, error('VirtualBench:txCrash', 'Could not execute UHD driver command in ''sendData_c'': no response from the radio.'); end
        end

        % ---- transmitting ----
        function startTransmission(b, k, carrier, gain, data, fs)
            n = size(data,1);
            left = arrayfun(@(e) b.StopDelay - toc(e.gone), b.Fading(arrayfun(@(e) e.entry.radio == k, b.Fading)));
            wait = b.StartDelay + max([left(:); 0]);        % the old signal ends before the new one starts
            for c = 1:size(data,2)
                if ~any(data(:,c)), continue; end
                a = fft(double(data(:,c)))/n;               % a repeated waveform is a set of steady lines
                keep = find(abs(a) > max(abs(a))*10^(-90/20));
                f = (keep - 1)*fs/n; f(f >= fs/2) = f(f >= fs/2) - fs;
                b.OnAir(end+1) = struct('radio',k,'channel',c,'carrier',carrier,'gain',gain(min(c,end)),'f',f,'a',a(keep),'since',tic,'delay',wait);
                b.HighestGain = max(b.HighestGain, gain(min(c,end)));
                b.HighestAmplitude = max([b.HighestAmplitude; abs(data(:,c))]);
            end
        end
        function stopTransmission(b, k)
            here = b.OnAir([b.OnAir.radio] == k);
            if b.StuckOn || b.StuckWide && any(arrayfun(@(e) max(e.f) - min(e.f) > 2e6, here)), return; end
            for i = find([b.OnAir.radio] == k), b.Fading = [b.Fading struct('entry',b.OnAir(i),'gone',tic)]; end
            b.OnAir([b.OnAir.radio] == k) = [];
        end

        % ---- receiving ----
        function air = snapshot(b, fs)
            % what is on air as a burst starts; a transmitter that was only just
            % switched on comes up some samples into the burst
            air = b.OnAir; from = arrayfun(@(e) round(max(e.delay - toc(e.since), 0)*fs), air);
            for i = 1:numel(air), air(i).since = from(i); end
            b.Fading(arrayfun(@(e) toc(e.gone) >= b.StopDelay, b.Fading)) = [];
            for e = b.Fading, old = e.entry; old.since = 0; air(end+1) = old; end %#ok<AGROW>
        end

        function x = receive(b, k, channel, carrier, gain, fs, N, t0, air, done)
            r = b.Radios(k);
            if strcmp(r.Platform,'B210'), toFull = 20; noiseFigure = 8; else, toFull = 35; noiseFigure = 5; end
            if r.GainStuck, gain = 40; end
            if r.SoftGain ~= 1, gain = 60 + (gain - 60)*r.SoftGain; end
            passing = ~isempty(air) && gain == r.FadeOnceAt;
            g = gain - toFull + pathOffset(r.Platform, carrier);   % dBm at the input to dB of full scale
            dead = any(r.RxDead == channel);
            noise = 10^((-152 + 10*log10(fs))/10);          % converter noise, always there
            warm = 10^((-174 + noiseFigure + 10*log10(fs) + g)/10);          % noise of the receiver itself
            if ~dead && ~r.HalfBand, noise = noise + warm; end
            x = single(sqrt(noise))*piece(b.Rng, b.Pool, N);
            if ~dead && r.HalfBand, x = x + single(sqrt(warm))*piece(b.Rng, b.inBand(fs, 0, fs/2), N); end
            if ~dead
                for e = air
                    s = b.Radios(e.radio);
                    first = max(e.since - done, 0);     % samples before it comes up
                    if any(s.TxDead == e.channel) || first >= N, continue; end
                    f = (e.carrier + e.f)*(1 + s.Ppm*1e-6) - carrier*(1 + r.Ppm*1e-6);
                    h = b.path(e.radio, e.channel, k, channel, e.carrier + e.f);
                    if r.HalfBand, h(f < 0) = h(f < 0)*1e-4; end
                    a = e.a.*h*10^((15 - (89.75 - e.gain) + g)/20);   % full scale at top gain is +15 dBm
                    y = steadyLines(f(abs(f) < fs/2), a(abs(f) < fs/2), fs, N, t0); y(1:first) = 0;
                    x = x + y;
                end
                if r.PhaseDrift && channel >= 3, x = x.*single(exp(2i*pi*r.PhaseDrift*(t0 + (0:N-1).'/fs))); end
                if passing, x = x*10^(-12/20); if channel == max(1, 2 + 2*strcmp(r.Platform,'X310')), b.Radios(k).FadeOnceAt = NaN; end, end
                x = x + (b.wifiBursts(carrier, fs, N) + b.publicSignals(k, channel, carrier, fs, N))*10^(g/20);
                x = x + 0.01*conj(x) + 0.002;               % mirror image and DC offset
            end
            x = complex(max(min(real(x),1-2^-15),-1), max(min(imag(x),1-2^-15),-1));
            x = round(x*2^15)/2^15;
        end
    end

    methods (Access = private)
        function h = path(b, from, fromCh, to, toCh, f)
            s = RandStream('twister','Seed', from*1000 + fromCh*100 + to*10 + toCh);
            R = b.Radios;
            if from == to, loss = 24; else, loss = max(36.2 + 20*log10(norm(R(from).Place - R(to).Place)), 2); end
            loss = loss + 4*rand(s) - 2;
            if any(R(from).TxCut == fromCh), if from == to, loss = 65; else, loss = 170; end, end
            if any(R(from).TxWeak == fromCh), loss = loss + 45; end
            if any(R(from).NoAntenna == fromCh), loss = loss + R(from).AntennaLoss; end
            if any(R(to).NoAntenna == toCh), loss = loss + R(to).AntennaLoss; end
            delay = [15 40 75]*1e-9.*(0.7 + 0.6*rand(s,1,3)); turn = 2*pi*rand(s,1,3);
            h = 10^(-loss/20)*(1 + exp(1i*(turn - 2*pi*f.*delay))*[0.35; 0.25; 0.15]);
        end

        function w = publicSignals(b, k, channel, carrier, fs, N)
            % radio and mobile network stations, as steady noise that fills their channel
            w = zeros(N,1,'single'); r = b.Radios(k);
            s = RandStream('twister','Seed', 5000 + 10*k + channel); loss = 4*rand(s);
            if any(r.NoAntenna == channel), loss = loss + r.AntennaLoss; end
            for p = b.Public
                uneven = b.AirSpread*(2*rand(RandStream('twister','Seed', round(p.centre/1e5) + 1e5*channel + 1e6*k + 1e7*b.AirSeed)) - 1);
                lo = max(p.centre - p.width/2 - carrier, -fs/2); hi = min(p.centre + p.width/2 - carrier, fs/2);
                if hi <= lo, continue; end
                w = w + piece(b.Rng, b.inBand(fs, lo, hi), N)*sqrt(10^((p.dBm + uneven - loss - 10*log10(p.width/fs))/10));
            end
        end

        function n = inBand(b, fs, lo, hi)
            % noise that fills only part of the received band (kept for the next frame)
            if hi - lo >= fs, n = b.Pool; return; end
            key = [fs lo hi]; i = find(arrayfun(@(q) isequal(q.key,key), b.Filtered), 1);
            if isempty(i)
                M = numel(b.Pool); f = (0:M-1).'*fs/M; f(f >= fs/2) = f(f >= fs/2) - fs;
                b.Filtered(end+1) = struct('key',key,'noise',ifft(fft(b.Pool).*(f >= lo & f <= hi)));
                if numel(b.Filtered) > 12, b.Filtered(1) = []; end
                i = numel(b.Filtered);
            end
            n = b.Filtered(i).noise;
        end

        function w = wifiBursts(b, carrier, fs, N)
            w = zeros(N,1,'single');
            for net = b.Wifi
                lo = max(net.centre - 10e6 - carrier, -fs/2); hi = min(net.centre + 10e6 - carrier, fs/2);
                if hi <= lo, continue; end
                n = piece(b.Rng, b.inBand(fs, lo, hi), N)*sqrt(10^((net.dBm - 10*log10(20e6/fs))/10));
                len = max(round(1e-3*fs), 1);               % packets of about a millisecond
                on = repelem(rand(b.Rng, ceil(N/len), 1) < net.duty, len);
                w = w + n.*on(1:N);
            end
        end
    end
end

function d = pathOffset(platform, f)
% a real receiver switches filters and amplifiers between frequency ranges, so
% the same gain setting gives different levels (ranges from the UHD manual)
if strcmp(platform,'B210'), edges = [2.2e9 4e9]; d = [8 0 -5]; else, edges = [500e6 800e6 1.2e9 1.8e9 3e9]; d = [19 -4 7 12 0 -6]; end
d = d(1 + nnz(f >= edges));
end

function n = piece(rng, pool, N)
% N samples of the pool from a random place, with a random turn
at = randi(rng, numel(pool));
if at + N - 1 <= numel(pool), n = pool(at:at+N-1); else, n = pool(mod(at-1 + (0:N-1).', numel(pool)) + 1); end
n = n*single(exp(2i*pi*rand(rng)));
end

function x = steadyLines(f, a, fs, N, t0)
% sum of a(k)*exp(2i*pi*f(k)*t), done in blocks because that is much faster
M = 1024; blocks = ceil(N/M);
x = exp(2i*pi*(0:M-1).'*(f(:).'/fs))*(a(:).*exp(2i*pi*f(:)*(t0 + (0:blocks-1)*M/fs)));
x = x(1:N).';
end

function r = radio(platform, address, serial, place, ppm)
r = struct('Platform',platform,'Address',address,'Serial',serial,'Status','Success','Place',place,'Ppm',ppm, ...
    'Usb',3,'LinkRate',61.44e6,'RxDead',[],'TxDead',[],'NoAntenna',[],'Silent',false,'GainStuck',false,'HalfBand',false,'CrashOnAir',false,'FadeOnceAt',NaN,'TxCrashAt',NaN,'TxCut',[],'HiccupAt',NaN,'FailsAbove',Inf, ...
    'AntennaLoss',38,'TxWeak',[],'LoseBurst',false,'Hidden',0,'TxFailsAbove',Inf,'Upset',false,'Plugged',true,'Fresh',true,'Elsewhere',false,'TxHiccup',false,'Image','39.2','Build','6a990d9','NewImage','','ConnectFails',0,'ConnectError','RfnocError: Timed out getting recv buff for management transaction','ConnectTime',0,'LateCommands',0,'PhaseDrift',0,'Cards',2,'NoBursts',false,'SilentStarts',0,'SilentWide',0,'MustSendFirst',false,'ProbeFailsAt',[],'PulledAt',NaN,'SoftGain',1);
if strcmp(platform,'X310'), r.TxDead = [1 2]; r.Usb = 0; r.LinkRate = 25e6; end   % 1 Gigabit link
end

function w = wifi(dBm, duty)
w = struct('centre',{2.412e9 2.437e9 2.462e9},'dBm',dBm,'duty',duty);
end
