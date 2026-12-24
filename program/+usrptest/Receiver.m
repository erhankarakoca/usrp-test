classdef Receiver < handle
%RECEIVER One USRP set up for receiving on one or more channels.
%   capture() starts a new burst on every call. That matters: a continuous
%   stream first hands over old samples from the driver's buffer, taken
%   before the transmitter was switched on.
    properties (SetAccess = private)
        radio, rate, channels, gain, frequency
        errors = {}                             % driver errors, also the forgiven ones
    end
    properties
        patience = 5                            % seconds without any data before the radio counts as silent
    end
    properties (Access = private)
        dev, skip, steady, usualGain
    end
    methods
        function obj = Receiver(radio, rate, channels, frequency, varargin)
            % options: Samples per frame, Frames in one burst, Steady for a
            % continuous stream; as a struct or as name=value
            options = struct('Samples',131072, 'Frames',1, 'Steady',false);
            given = struct(varargin{:}); if numel(varargin) == 1, given = varargin{1}; end
            for f = fieldnames(given).', options.(f{1}) = given.(f{1}); end
            obj.radio = radio; obj.rate = rate; obj.channels = channels; obj.steady = options.Steady;
            obj.skip = 0; if options.Frames == 1 && ~options.Steady, obj.skip = round(0.02*rate); end   % tuning settles
            n = numel(channels);
            if radio.isTwinRX
                % One channel alone needs phase synchronization on; several
                % channels are tuned separately, which needs no cables
                % between the two receiver cards.
                alone = isequal(channels, 1);
                if ~alone, frequency = frequency*ones(1,n); end
                obj.gain = 60*ones(1,n);
                obj.dev = comm.SDRuReceiver('Platform',radio.platform, 'IPAddress',radio.address, ...
                    'OutputDataType','single', 'IsTwinRXDaughterboard',true, 'EnableTwinRXPhaseSynchronization',alone, ...
                    'ChannelMapping',channels, 'MasterClockRate',200e6, 'DecimationFactor',200e6/rate, ...
                    'Gain',obj.gain, 'CenterFrequency',frequency, 'SamplesPerFrame',options.Samples + obj.skip);
            else
                [clock, divider] = usrptest.b210Clock(rate);
                obj.gain = 45*ones(1,n);
                obj.dev = comm.SDRuReceiver('Platform',radio.platform, 'SerialNum',radio.serial, ...
                    'OutputDataType','single', 'ChannelMapping',channels, 'MasterClockRate',clock, 'DecimationFactor',divider, ...
                    'Gain',obj.gain, 'CenterFrequency',frequency, 'SamplesPerFrame',options.Samples + obj.skip);
            end
            obj.usualGain = obj.gain; obj.frequency = frequency(1);
            if ~obj.steady
                obj.dev.EnableBurstMode = true;
                obj.dev.NumFramesInBurst = options.Frames;
            end
        end

        function top = highestGain(obj), if obj.radio.isTwinRX, top = 93; else, top = 76; end, end

        function setGain(obj, gain)
            obj.gain = min(max(gain.*ones(1,numel(obj.channels)), 0), obj.highestGain);
            obj.dev.Gain = obj.gain;
        end

        function resetGain(obj), obj.setGain(obj.usualGain); end

        function tune(obj, frequency)
            if obj.radio.isTwinRX && numel(obj.channels) > 1, frequency = frequency*ones(1,numel(obj.channels)); end
            obj.dev.CenterFrequency = frequency; obj.frequency = frequency(1);
        end

        function [x, lost] = read(obj)
            % one frame as it comes, one column per channel; empty when the radio has no data yet
            [x, n, lost] = step(obj.dev);
            lost = lost > 0;
            if n < size(x,1), x = []; else, x = double(x(obj.skip+1:end,:)); end
        end

        function x = capture(obj)
            % one complete, gap-free frame; a single driver error is forgiven by reconnecting
            try
                x = obj.frame();
            catch e
                obj.errors{end+1} = e;
                release(obj.dev);
                x = obj.frame();
            end
        end

        function x = frame(obj)
            for attempt = 1:8
                [x, lost] = obj.next();
                if ~lost, return; end
            end
            error('usrptest:noSamples', 'The radio was opened but lost samples in every frame.');
        end

        function [x, lost] = next(obj)
            % The next frame with data. MathWorks documents that its receiver waits for
            % one, but "no data yet" may also come back at once: so tries and time count.
            clock = tic; tries = 0;
            while true
                [x, lost] = obj.read(); tries = tries + 1;
                if ~isempty(x), return; end
                if tries >= 8 && toc(clock) > obj.patience
                    error('usrptest:noSamples', 'The radio was opened but delivered no usable samples.');
                end
                pause(0.001);
            end
        end

        function x = captureLevelled(obj)
            % like capture, but turns the gain down until no channel overloads
            for attempt = 1:6
                x = obj.capture(); over = false(1,size(x,2));
                for c = 1:size(x,2)
                    s = usrptest.checkSamples(x(:,c)); over(c) = s.clipped > 0 || s.peak > 0.8;
                end
                if ~any(over) || all(obj.gain(over) == 0), return; end
                obj.setGain(obj.gain - 15*over);
            end
        end

        function close(obj)
            if ~isempty(obj.dev), try release(obj.dev); catch e, obj.errors{end+1} = e; end, obj.dev = []; end
        end
        function delete(obj), obj.close(); end
    end
end
