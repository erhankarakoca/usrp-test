classdef SDRuTransmitter < matlab.System
%SDRUTRANSMITTER Virtual stand-in with the property names and limits documented for R2026a.
    properties (Nontunable)
        Platform = 'N200/N210/USRP2'
        IPAddress = '192.168.10.2'
        SerialNum = ''
        ChannelMapping = 1
        MasterClockRate = []
        InterpolationFactor = 512
        TransportDataType = 'int16'
    end
    properties
        CenterFrequency = 2.45e9
        Gain = 8
    end
    properties (Access = private)
        Radio, Running = false, Size, Since, GainInUse, Dead = false
    end

    methods
        function obj = SDRuTransmitter(varargin), setProperties(obj, nargin, varargin{:}); end
        function set.Platform(obj, p), obj.Platform = virtualRules.platform(p); end

        function transmitRepeat(obj, data)
            assert(isfloat(data) && size(data,2) == numel(obj.ChannelMapping), 'The waveform needs one column per channel.');
            assert(max(abs([real(data(:)); imag(data(:))])) <= 1, 'The waveform exceeds [-1, 1] and would wrap around.');
            if ~isLocked(obj), obj.Size = size(data); setup(obj, data); obj.GainInUse = obj.Gain; end
            assert(isequal(size(data), obj.Size), 'Release the transmitter before changing the waveform size.');
            validatePropertiesImpl(obj);
            b = VirtualBench.current; if obj.Running, stopTransmission(b, obj.Radio); end
            countStart(b, obj.Radio, obj.MasterClockRate/obj.InterpolationFactor);
            if ~b.LazyGain, obj.GainInUse = obj.Gain; end
            obj.Dead = startsSilently(b, obj.Radio, obj.MasterClockRate/obj.InterpolationFactor);
            if ~obj.Dead, startTransmission(b, obj.Radio, obj.CenterFrequency, obj.GainInUse, data, obj.MasterClockRate/obj.InterpolationFactor); end
            obj.Running = true; obj.Since = tic;
        end
        function yes = isTransmitting(obj)
            yes = obj.Running && (VirtualBench.current.StatusIsEarly || toc(obj.Since) > VirtualBench.current.StartDelay);
            if obj.Dead, t = toc(obj.Since); yes = t > 0.05 && t < 0.2; end      % as the driver of R2026a does without a radio: yes for a moment, then no
        end
        function stopTransmission(obj)
            if ~isempty(obj.Radio), stopTransmission(VirtualBench.current, obj.Radio); end
            obj.Running = false;
        end
    end

    methods (Access = protected)
        function validatePropertiesImpl(obj)
            virtualRules.common(obj, obj.InterpolationFactor);
            assert(strcmp(obj.Platform,'B210'), 'This radio has no transmitter.');
            c = obj.ChannelMapping;
            assert(isequal(c,1) || isequal(c,2) || isequal(c,[1 2]), 'ChannelMapping of a B210 must be 1, 2 or [1 2].');
            assert(isscalar(obj.CenterFrequency) && obj.CenterFrequency >= 70e6 && obj.CenterFrequency <= 6e9, 'CenterFrequency of a B210 must be one value from 70 MHz to 6 GHz.');
            assert(any(numel(obj.Gain) == [1 numel(c)]) && all(obj.Gain >= 0 & obj.Gain <= 90), 'Gain must be 0 to 90 dB.');
        end
        function setupImpl(obj, ~)
            [address, serial] = virtualRules.address(obj);
            obj.Radio = connect(VirtualBench.current, 'transmit', obj.Platform, address, serial, obj.MasterClockRate, numel(obj.ChannelMapping));
        end
        function underrun = stepImpl(obj, ~)
            underrun = uint32(0);
            if obj.Dead, error('VirtualBench:usb', 'Could not execute UHD driver command in ''sendData_c'': the USB transfer failed.'); end
        end
        function releaseImpl(obj)
            if ~isempty(obj.Radio)
                b = VirtualBench.current; stopTransmission(b, obj.Radio); disconnect(b, obj.Radio, 'transmit'); obj.Radio = [];
            end
            obj.Running = false;
        end
    end
end
