classdef Transmitter < handle
%TRANSMITTER One B210 set up for transmitting, with a hard power limit.
%   It repeats a short waveform in the background until stop() or close().
%   It also switches off when an error ends the test or the object is deleted.
    properties (Constant)
        Amplitude = 0.5                         % of full scale
    end
    properties (SetAccess = private)
        radio, channels, settings
        errors = {}                             % what went wrong while switching off
    end
    properties (SetAccess = private)
        on = false                              % told to send and not yet told to stop
    end
    properties (Access = private)
        dev, connected = false
    end
    methods
        function obj = Transmitter(radio, rate, frequency, channels, settings)
            obj.radio = radio; obj.channels = channels; obj.settings = settings;
            [clock, divider] = usrptest.b210Clock(rate);
            obj.dev = comm.SDRuTransmitter('Platform',radio.platform, 'SerialNum',radio.serial, ...
                'ChannelMapping',channels, 'CenterFrequency',frequency, 'Gain',zeros(1,numel(channels)), ...
                'MasterClockRate',clock, 'InterpolationFactor',divider);
        end

        function start(obj, channel, waveform, gain, fresh)
            % fresh = true reconnects first, so that new settings count for certain
            peak = max(abs(waveform));
            if gain > obj.settings.maxTransmitGain || peak > obj.Amplitude + 1e-9
                error('usrptest:power', 'Refused to transmit above the power limit.');
            end
            obj.stop();
            if nargin > 4 && fresh, release(obj.dev); obj.connected = false; end
            here = obj.channels == channel;
            data = complex(zeros(numel(waveform), numel(obj.channels)));
            data(:,here) = waveform;            % the other channel stays silent
            obj.dev.Gain = gain*here;
            obj.on = true;                      % set first, so an error below still leads to a stop
            try
                obj.send(data);
            catch e                             % a single driver error is forgiven by reconnecting
                obj.errors{end+1} = e; release(obj.dev); obj.connected = false;
                obj.send(data);
            end
            % R2026a sets the radio up in the background. MathWorks waits 10 s in its
            % own example before anybody uses the receiver of the same radio.
            if ~obj.connected, pause(obj.settings.setupTime); obj.connected = true; end
            clock = tic; pause(obj.settings.settle);
            while ~isTransmitting(obj.dev)      % starting up can take seconds
                if toc(clock) > obj.settings.startWait, error('usrptest:notOnAir', 'The transmitter did not start.'); end
                pause(0.05);
            end
        end

        function send(obj, data)
            [~] = evalc('transmitRepeat(obj.dev, data)');       % it prints a line every time
        end

        function stop(obj)
            if obj.on && ~isempty(obj.dev), stopTransmission(obj.dev); obj.on = false; pause(obj.settings.settle/3); end
        end

        function close(obj)
            try obj.stop(); catch e, obj.errors{end+1} = e; end
            if ~isempty(obj.dev), try release(obj.dev); catch e, obj.errors{end+1} = e; end, obj.dev = []; end
        end
        function delete(obj), obj.close(); end
    end
end
