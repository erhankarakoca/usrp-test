classdef SDRuReceiver < matlab.System
%SDRURECEIVER Virtual stand-in with the property names and limits documented for R2026a.
    properties (Nontunable)
        Platform = 'N200/N210/USRP2'
        IPAddress = '192.168.10.2'
        SerialNum = ''
        IsTwinRXDaughterboard (1,1) logical = false
        EnableTwinRXPhaseSynchronization (1,1) logical = false
        ChannelMapping = 1
        ReceiveAntennaPort = 'RX2'
        MasterClockRate = []
        DecimationFactor = 512
        TransportDataType = 'int16'
        OutputDataType = 'Same as transport data type'
        SamplesPerFrame = 362
        EnableBurstMode (1,1) logical = false
        NumFramesInBurst = 1
    end
    properties
        CenterFrequency = 2.45e9
        Gain = 8
    end
    properties (Access = private)
        Radio, Calls = 0, Time = 0, Air, Done = 0, Since = []
    end

    methods
        function obj = SDRuReceiver(varargin), setProperties(obj, nargin, varargin{:}); end
        function set.Platform(obj, p)
            obj.Platform = virtualRules.platform(p); b = VirtualBench.current;
            b.Prepared2955 = b.Prepared2955 + strcmp(obj.Platform, 'X310');
        end
    end

    methods (Access = protected)
        function validatePropertiesImpl(obj)
            virtualRules.common(obj, obj.DecimationFactor);
            n = numel(obj.ChannelMapping); c = obj.ChannelMapping;
            if strcmp(obj.Platform,'B210')
                assert(isequal(c,1) || isequal(c,2) || isequal(c,[1 2]), 'ChannelMapping of a B210 must be 1, 2 or [1 2].');
                assert(isscalar(obj.CenterFrequency) && obj.CenterFrequency >= 70e6 && obj.CenterFrequency <= 6e9, 'CenterFrequency of a B210 must be one value from 70 MHz to 6 GHz.');
                top = 76;
            else
                assert(obj.IsTwinRXDaughterboard, 'This virtual X310 has TwinRX cards: set IsTwinRXDaughterboard to true.');
                assert(obj.MasterClockRate == 200e6, 'TwinRX needs a MasterClockRate of 200e6.');
                assert(strcmp(obj.ReceiveAntennaPort,'RX2'), 'ReceiveAntennaPort is not valid for TwinRX.');
                assert(isempty(obj.SerialNum), 'SerialNum is not used for an X310; address it by IPAddress.');
                if obj.EnableTwinRXPhaseSynchronization
                    assert(isequal(c, 1:n) && n <= 4, 'With phase synchronization ChannelMapping must be 1, [1 2], [1 2 3] or [1 2 3 4].');
                    assert(isscalar(unique(obj.CenterFrequency)), 'With phase synchronization all channels share one CenterFrequency.');
                else
                    assert(n >= 2 && n <= 4 && numel(unique(c)) == n && all(ismember(c,1:4)), 'Without phase synchronization ChannelMapping needs 2 to 4 different channels.');
                    assert(any(numel(obj.CenterFrequency) == [1 n]), 'CenterFrequency needs one value, or one per channel.');
                end
                assert(all(obj.CenterFrequency >= 10e6 & obj.CenterFrequency <= 6e9), 'CenterFrequency of TwinRX is 10 MHz to 6 GHz.');
                top = 93;
            end
            perSample = 1; if strcmp(obj.Platform,'X310'), perSample = obj.DecimationFactor; end
            assert(~obj.EnableBurstMode || perSample*obj.NumFramesInBurst*obj.SamplesPerFrame <= 256e6, 'A burst is limited to 256 million samples at the master clock rate.');
            assert(any(numel(obj.Gain) == [1 n]) && all(obj.Gain >= 0 & obj.Gain <= top), 'Gain must be 0 to %d dB.', top);
            assert(obj.SamplesPerFrame >= 1 && obj.SamplesPerFrame == round(obj.SamplesPerFrame), 'SamplesPerFrame must be a positive integer.');
        end
        function processTunedPropertiesImpl(obj), validatePropertiesImpl(obj); end
        function setupImpl(obj)
            b = VirtualBench.current;
            [address, serial] = virtualRules.address(obj);
            obj.Radio = b.connect('receive', obj.Platform, address, serial, obj.MasterClockRate, numel(obj.ChannelMapping));
            obj.Calls = 0; obj.Time = 0; obj.Done = 0;
            obj.Air = b.snapshot(obj.MasterClockRate/obj.DecimationFactor);
        end
        function [y, len, overrun, time] = stepImpl(obj)
            b = VirtualBench.current; r = b.Radios(obj.Radio);
            N = obj.SamplesPerFrame; ch = obj.ChannelMapping; n = numel(ch);
            fs = obj.MasterClockRate/obj.DecimationFactor;
            overrun = uint32(0); time = obj.Time; y = zeros(N, n, 'single'); len = N; mayUse(b, obj.Radio);
            if b.NonBlocking                                                            % comes back at once, with or without data
                if isempty(obj.Since), obj.Since = tic; end
                if toc(obj.Since) < N/fs, len = 0; y = obj.convert(y); return; end
                obj.Since = [];
            end
            obj.Calls = obj.Calls + 1;
            if obj.Calls == 1 || r.Silent, len = 0; y = obj.convert(y); return; end      % no valid data yet
            if r.CrashOnAir && ~isempty(b.OnAir)
                error('VirtualBench:crash', 'RfnocError: OpTimeout: Control operations timed out waiting for ACK');
            end
            passHiccup(b, obj.Radio, obj.Calls); lateCommand(b, obj.Radio);
            if obj.EnableBurstMode && r.NoBursts, error('VirtualBench:late', 'ErrLateCommand - A stream command was issued in the past'); end
            if fs > r.FailsAbove, error('VirtualBench:fast', 'RfnocError: OpTimeout: Control operations timed out waiting for ACK'); end
            tooFast = fs*n > r.LinkRate; air = obj.Air;
            if obj.EnableBurstMode
                if mod(obj.Calls - 2, obj.NumFramesInBurst) == 0
                    air = b.snapshot(fs); obj.Done = 0;             % a new burst starts now
                    want = N*obj.NumFramesInBurst;
                    if (tooFast && want > 2e5) || (fs > 4e6 && losesBurst(b, obj.Radio))
                        error('VirtualBench:burst', ['Could not execute UHD driver command in ''receiveData_c'': libmwusrp_uhd_capi:receiveData:ErrWrongRecvSize\n' ...
                            'Did not receive expected number of samples in a burst reception. This is likely due to overflow within the burst.\nExpected: %d\nFound : %d'], want, round(want*r.LinkRate/(fs*n)/4));
                    end
                end
                obj.Air = air;
            else
                overrun = uint32(tooFast); obj.Air = b.snapshot(fs); obj.Done = 0;   % a steady stream is one frame late
                if r.NoBursts, pause(N/fs); end                 % in real time
            end
            fc = obj.CenterFrequency.*ones(1,n); g = obj.Gain.*ones(1,n);
            for k = 1:n, y(:,k) = b.receive(obj.Radio, ch(k), fc(k), g(k), fs, N, obj.Time, air, obj.Done); end
            obj.Time = obj.Time + N/fs; obj.Done = obj.Done + N;
            y = obj.convert(y);
        end
        function releaseImpl(obj)
            if ~isempty(obj.Radio), disconnect(VirtualBench.current, obj.Radio, 'receive'); obj.Radio = []; end
        end
        function n = getNumInputsImpl(~), n = 0; end
        function n = getNumOutputsImpl(~), n = 4; end
    end

    methods (Access = private)
        function y = convert(obj, y)
            switch obj.OutputDataType
                case 'double', y = complex(double(y));
                case 'single', y = complex(single(y));
                otherwise,     y = complex(int16(real(y)*2^15), int16(imag(y)*2^15));
            end
        end
    end
end
