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
        dev, data, aside = 0
    end
    methods
        function obj = Transmitter(radio, rate, frequency, channels, settings)
            obj.radio = radio; obj.channels = channels; obj.settings = settings;
            [clock, divider] = usrptest.b210Clock(rate);
            obj.dev = comm.SDRuTransmitter('Platform',radio.platform, 'SerialNum',radio.serial, ...
                'ChannelMapping',channels, 'CenterFrequency',frequency, 'Gain',zeros(1,numel(channels)), ...
                'MasterClockRate',clock, 'InterpolationFactor',divider);
        end

        function start(obj, channel, waveform, gain, fresh, aside)
            % fresh = true reconnects first, so that new settings count for certain.
            % aside: seconds to leave this radio alone while the driver sets it up
            if nargin < 5, fresh = false; end
            if nargin < 6, aside = 0; end
            peak = max(abs(waveform));
            if gain > obj.settings.maxTransmitGain || peak > obj.Amplitude + 1e-9
                error('usrptest:power', 'Refused to transmit above the power limit.');
            end
            obj.stop();
            if fresh, release(obj.dev); end
            here = obj.channels == channel;
            obj.data = complex(zeros(numel(waveform), numel(obj.channels)));
            obj.data(:,here) = waveform;        % the other channel stays silent
            obj.dev.Gain = gain*here; obj.aside = aside;
            obj.launch();
        end

        function yes = revive(obj, again)
            % Has the transmission died although it seemed to start? Then start it again,
            % or say why it cannot be done.
            yes = obj.on && ~isTransmitting(obj.dev); if ~yes, return; end
            if ~again, error('usrptest:notOnAir', 'The transmission stops by itself.%s', obj.reason()); end
            obj.errors{end+1} = MException('usrptest:notOnAir', 'The transmission had stopped by itself and was started again.');
            release(obj.dev); obj.launch();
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
    methods (Access = private)
        function launch(obj)
            % Send, and wait until the driver says that it transmits. R2026a does that in the
            % background and never says that it failed, so a second try asks for the reason.
            obj.on = true;                      % set first, so an error below still leads to a stop
            for attempt = 1:2
                try
                    [~] = evalc('transmitRepeat(obj.dev, obj.data)');       % it prints a line every time
                    pause(obj.aside); clock = tic; pause(obj.settings.settle);
                    while toc(clock) <= max(obj.settings.startWait - obj.aside, obj.settings.startWait/4)
                        if isTransmitting(obj.dev), return; end             % starting up can take seconds
                        pause(0.05);
                    end
                    if attempt == 1, error('usrptest:notOnAir', 'The transmitter did not start, so it was started again.'); end
                    error('usrptest:notOnAir', 'The transmitter did not start.%s', obj.reason());
                catch e                         % a single driver error is forgiven by reconnecting
                    if attempt == 2, rethrow(e); end
                    obj.errors{end+1} = e; release(obj.dev);
                end
            end
        end

        function t = reason(obj)
            % sending one piece in the foreground makes the driver say what is wrong
            t = ''; try release(obj.dev); step(obj.dev, obj.data); catch e, t = [' MATLAB said: ' e.message]; end
            try release(obj.dev); catch, end
        end
    end
end
