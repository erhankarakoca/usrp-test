classdef virtualRules
%VIRTUALRULES Limits both virtual objects share, from the R2026a documentation.
    methods (Static)
        function p = platform(p)
            p = char(p); ok = [VirtualBench.current.CanOpen {'N200/N210/USRP2'}];
            if ~any(strcmp(p, ok))
                error('VirtualBench:platform', 'Platform must be one of these: %s.', strjoin(ok, ', '));
            end
        end
        function [address, serial] = address(obj)
            address = ''; serial = '';
            if startsWith(obj.Platform,'B2'), serial = char(obj.SerialNum); else, address = char(obj.IPAddress); end
        end
        function common(obj, divider)
            m = obj.MasterClockRate; d = divider;
            assert(isscalar(m), 'Set MasterClockRate.');
            whole = d == round(d) && d >= 1;
            switch obj.Platform
                case 'B210'
                    assert(m >= 5e6 && m <= 61.44e6, 'MasterClockRate of a B210 is 5 to 61.44 MHz.');
                    assert(numel(obj.ChannelMapping) < 2 || m <= 30.72e6, 'With two channels a B210 master clock is limited to 30.72 MHz.');
                    assert(whole && (d <= 128 || (d <= 256 && mod(d,2) == 0) || (d <= 512 && mod(d,4) == 0)), 'Divider %g is not supported by a B210.', d);
                case 'X310'
                    assert(any(m == [184.32e6 200e6]), 'MasterClockRate of an X310 is 184.32 or 200 MHz.');
                    assert(whole && (d <= 128 || (d <= 256 && mod(d,2) == 0) || (d <= 512 && mod(d,4) == 0) || (d <= 1016 && mod(d,8) == 0)), 'Divider %g is not supported by an X310.', d);
                otherwise
                    error('VirtualBench:platform', 'Only B210 and X310 are simulated.');
            end
        end
    end
end
