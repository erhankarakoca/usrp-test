classdef tVirtualRadios < matlab.unittest.TestCase
    % The virtual radios must refuse what the real ones refuse (R2026a
    % documentation), or a virtual run would prove nothing about the real one.

    properties (Constant)
        B210 = {'Platform','B210','SerialNum','SIM30AD2D5','MasterClockRate',20e6,'DecimationFactor',20,'OutputDataType','double','SamplesPerFrame',4096}
        TWIN = {'Platform','X310','IPAddress','192.168.10.2','IsTwinRXDaughterboard',true,'MasterClockRate',200e6,'DecimationFactor',200,'OutputDataType','double','SamplesPerFrame',4096}
    end

    methods (TestClassSetup)
        function onPath(tc)
            program = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(program,'virtual_radios')));
        end
    end
    methods (TestMethodSetup)
        function freshBench(~), VirtualBench.current(VirtualBench('healthy')); end
    end

    methods (Access = private)
        function refuses(tc, reason, fcn)
            said = '(accepted)';
            try, fcn(); catch e, said = e.message; end
            tc.verifySubstring(said, reason);
        end
        function x = read(~, rx)
            n = 0; while n == 0, [x, n] = rx(); end
        end
    end

    methods (Test)
        function onlyOurTwoObjectsAreReplaced(tc)
            % the rest of the comm.* toolbox must stay the genuine one
            tc.verifySubstring(which('comm.SDRuReceiver'), 'virtual_radios');
            tc.verifyFalse(contains(which('comm.PNSequence'), 'virtual_radios'));
        end

        % ---- limits from the documentation ----
        function b210ClockLimits(tc)
            r = tc.B210; r{6} = 62e6; tc.refuses('5 to 61.44 MHz', @() step(comm.SDRuReceiver(r{:})));
            r{6} = 4e6;               tc.refuses('5 to 61.44 MHz', @() step(comm.SDRuReceiver(r{:})));
            r{6} = 40e6;              tc.refuses('30.72 MHz', @() step(comm.SDRuReceiver(r{:},'ChannelMapping',[1 2])));   % 2 channels: 30.72 MHz max
        end
        function b210TunesBothChannelsTogether(tc)
            tc.refuses('must be one value', @() step(comm.SDRuReceiver(tc.B210{:},'ChannelMapping',[1 2],'CenterFrequency',[2.4e9 2.5e9])));
        end
        function twinRxNeedsA200MHzClock(tc)
            r = tc.TWIN; r{8} = 184.32e6; tc.refuses('200e6', @() step(comm.SDRuReceiver(r{:},'ChannelMapping',[1 2 3 4],'CenterFrequency',2.45e9*ones(1,4))));
        end
        function twinRxChannelRules(tc)
            tc.refuses('needs 2 to 4 different channels', @() step(comm.SDRuReceiver(tc.TWIN{:},'ChannelMapping',3,'CenterFrequency',2.45e9)));
            tc.refuses('must be 1, [1 2]', @() step(comm.SDRuReceiver(tc.TWIN{:},'ChannelMapping',[2 3],'EnableTwinRXPhaseSynchronization',true)));
            tc.refuses('needs 2 to 4 different channels', @() step(comm.SDRuReceiver(tc.TWIN{:},'ChannelMapping',[1 2 3 5],'CenterFrequency',2.45e9*ones(1,4))));
        end
        function twinRxAcceptsTheDocumentedSetups(tc)
            four = comm.SDRuReceiver(tc.TWIN{:},'ChannelMapping',[1 2 3 4],'CenterFrequency',2.45e9*ones(1,4),'Gain',45);
            tc.verifySize(tc.read(four), [4096 4]); release(four);
            one = comm.SDRuReceiver(tc.TWIN{:},'ChannelMapping',1,'EnableTwinRXPhaseSynchronization',true);
            tc.verifySize(tc.read(one), [4096 1]); release(one);
        end
        function radioWhoseAddOnIsMissingCannotBeOpened(tc)
            VirtualBench.current(VirtualBench('missing_addon'));
            tc.refuses('Platform must be one of', @() comm.SDRuReceiver('Platform','X310'));
            comm.SDRuReceiver('Platform','B210');
        end
        function bothSidesOfOneRadioShareAClock(tc)
            tx = comm.SDRuTransmitter('Platform','B210','SerialNum','SIM30AD2D5','MasterClockRate',40e6,'InterpolationFactor',4);
            transmitRepeat(tx, 0.5*exp(2i*pi*0.1*(0:999).'));
            tc.refuses('same master clock', @() step(comm.SDRuReceiver(tc.B210{:})));
        end
        function dividerRules(tc)
            r = tc.TWIN; r{10} = 129;   % odd dividers stop at 128
            tc.refuses('Divider 129', @() step(comm.SDRuReceiver(r{:},'ChannelMapping',[1 2 3 4],'CenterFrequency',2.45e9*ones(1,4))));
        end
        function b210RefusesThreeChannelsAtOnce(tc)
            % UHD source, b200_impl.cpp: 2 RX 1 TX and 1 RX 2 TX are not possible
            tx = comm.SDRuTransmitter('Platform','B210','SerialNum','SIM30AD2D5','MasterClockRate',20e6,'InterpolationFactor',20);
            transmitRepeat(tx, 0.5*exp(2i*pi*0.1*(0:999).'));
            tc.refuses('not possible', @() step(comm.SDRuReceiver(tc.B210{:},'ChannelMapping',[1 2])));
        end
        function burstLengthLimit(tc)
            % documented: divider x frames x samples stays below 256 million on an X310
            long = {'ChannelMapping',[1 2 3 4],'CenterFrequency',2.45e9*ones(1,4),'EnableBurstMode',true,'NumFramesInBurst',400};
            tc.refuses('256 million', @() step(comm.SDRuReceiver(tc.TWIN{:}, long{:})));
        end
        function gainLimits(tc)
            tc.refuses('0 to 76', @() step(comm.SDRuReceiver(tc.B210{:},'Gain',77)));
            tc.refuses('0 to 93', @() step(comm.SDRuReceiver(tc.TWIN{:},'ChannelMapping',[1 2 3 4],'CenterFrequency',2.45e9*ones(1,4),'Gain',94)));
        end
        function sampleRateIsLockedWhileRunning(tc)
            rx = comm.SDRuReceiver(tc.B210{:}); tc.read(rx);
            tc.refuses('non-tunable', @() tc.assign(rx,'DecimationFactor',4));
            rx.Gain = 30;                                  % gain may change while running
            tc.verifySize(tc.read(rx), [4096 1]);
        end
        function radioInUseCannotBeOpenedAgain(tc)
            a = comm.SDRuReceiver(tc.B210{:}); tc.read(a);
            b = comm.SDRuReceiver(tc.B210{:});
            tc.refuses('busy', @() step(b));
            release(a);
            tc.verifySize(tc.read(b), [4096 1]);
        end
        function twinRxRadioCannotTransmit(tc)
            tx = comm.SDRuTransmitter('Platform','X310','IPAddress','192.168.10.2','MasterClockRate',200e6,'InterpolationFactor',200);
            tc.refuses('no transmitter', @() transmitRepeat(tx, 0.5*exp(2i*pi*0.1*(0:999).')));
        end
        function overdrivenWaveformIsRefused(tc)
            tx = comm.SDRuTransmitter('Platform','B210','SerialNum','SIM30AD2D5','MasterClockRate',20e6,'InterpolationFactor',20);
            tc.refuses('wrap around', @() transmitRepeat(tx, 1.2*exp(2i*pi*0.1*(0:999).')));
        end

        % ---- behaviour the tool depends on ----
        function transmittedToneIsHeardByAnotherRadioAndStops(tc)
            tx = comm.SDRuTransmitter('Platform','B210','SerialNum','SIM30AD2D5','MasterClockRate',20e6,'InterpolationFactor',20,'CenterFrequency',2.48e9,'Gain',60);
            rx = comm.SDRuReceiver('Platform','B210','SerialNum','SIM30AD2F1','MasterClockRate',20e6,'DecimationFactor',20,'OutputDataType','double', ...
                'SamplesPerFrame',20000,'EnableBurstMode',true,'CenterFrequency',2.48e9,'Gain',40);
            transmitRepeat(tx, 0.5*exp(2i*pi*0.1*(0:999).'));
            tc.verifyFalse(isTransmitting(tx)); pause(0.25);      % it takes a moment, as on the real radio
            tc.verifyTrue(isTransmitting(tx));
            on = tc.powerNear(tc.read(rx), 0.1);
            stopTransmission(tx);
            tc.verifyFalse(isTransmitting(tx));
            off = tc.powerNear(tc.read(rx), 0.1);
            tc.verifyGreaterThan(on - off, 25);
        end
        function steadyStreamFirstDeliversOldSamples(tc)
            % real drivers hand over buffered samples first; code that forgets
            % this measures the moment before the transmitter was switched on
            tx = comm.SDRuTransmitter('Platform','B210','SerialNum','SIM30AD2D5','MasterClockRate',20e6,'InterpolationFactor',20,'CenterFrequency',2.48e9,'Gain',60);
            rx = comm.SDRuReceiver('Platform','B210','SerialNum','SIM30AD2F1','MasterClockRate',20e6,'DecimationFactor',20,'OutputDataType','double', ...
                'SamplesPerFrame',20000,'CenterFrequency',2.48e9,'Gain',40);
            tc.read(rx);
            transmitRepeat(tx, 0.5*exp(2i*pi*0.1*(0:999).')); pause(0.25);
            first = tc.powerNear(tc.read(rx), 0.1); second = tc.powerNear(tc.read(rx), 0.1);
            tc.verifyGreaterThan(second - first, 25);
        end
        function burstFasterThanTheCableRaisesTheDocumentedError(tc)
            rx = comm.SDRuReceiver('Platform','X310','IPAddress','192.168.10.2','IsTwinRXDaughterboard',true,'EnableTwinRXPhaseSynchronization',true, ...
                'ChannelMapping',1,'MasterClockRate',200e6,'DecimationFactor',4,'SamplesPerFrame',500000,'EnableBurstMode',true,'NumFramesInBurst',10);
            try, step(rx); step(rx); step(rx); msg = ''; catch e, msg = e.message; end
            tc.verifySubstring(msg, 'ErrWrongRecvSize');
        end
        function quickSearchHidesAFirmwareProblemAndDetailedSearchShowsIt(tc)
            VirtualBench.current(VirtualBench('old_firmware'));
            all = findsdru; x = all(strcmp({all.Platform},'X310'));
            tc.verifyEqual(x(1).Status, 'Success');
            tc.verifyEqual(findsdru(x(1).IPAddress, StatusOnly=false).Status, 'Not compatible');
            % the driver of both releases writes both parts of the version (UHD source, x300_impl.cpp)
            tc.verifySubstring(probesdru(x(1).IPAddress), 'Expected FPGA compatibility number 39.0, but got 36.0:');
        end
        function simulatedDriverIsTheOneOfThisRelease(tc)
            want = '4.9.0.0'; if isMATLABReleaseOlderThan('R2026b'), want = '4.6.0.0'; end
            tc.verifySubstring(getSDRuDriverVersion, want);
        end
        function silentAddressAnswersLikeTheRealFunction(tc)
            % as seen on Windows with the real add-ons of R2026a and R2026b
            VirtualBench.current(VirtualBench('no_radios'));
            [text, f] = evalc('findsdru(''192.168.10.2'', StatusOnly=false)');
            tc.verifyEqual(f, struct('Platform','','IPAddress','192.168.10.2','SerialNum','','Status','Not responding'));
            tc.verifySubstring(text, 'is not responding');
        end
        function emptyBenchAnswersLikeTheRealFunction(tc)
            VirtualBench.current(VirtualBench('no_radios'));
            f = findsdru;
            tc.verifyEqual(f, struct('Platform','','IPAddress','','SerialNum','','Status','No devices found'));
        end
    end

    methods (Static)
        function assign(obj, name, value), obj.(name) = value; end
        function p = powerNear(x, f)
            n = numel(x); w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/n); X = abs(fft(x.*w)/sum(w)).^2;
            p = 10*log10(sum(X(round((f + (-0.012:1/n:0.012))*n) + 1)));
        end
    end
end
