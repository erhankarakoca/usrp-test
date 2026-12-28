function r = describeRadio(found, probeText)
%DESCRIBERADIO What a radio is and what it can do, from the search and the driver's probe.
%   A USRP-2955 answers as "X310". It is told apart by its TwinRX receiver
%   cards and by product number 30960 (UHD source: X310_2955R, 0x78F0).
t = char(probeText);
r.platform = char(found.Platform);
r.address = char(found.IPAddress);
r.serial = char(found.SerialNum);
r.status = char(found.Status);
r.product = str2double(firstMatch(t, 'product:\s*(\d+)'));
r.fpga = firstMatch(t, 'FPGA Version:\s*([\d.]+)');
if isempty(r.fpga), r.fpga = firstMatch(t, 'compatibility number[^\r\n]*\<got\s+(\d+\.\d+)'); end      % too old or too new for this driver
r.build = firstMatch(t, 'FPGA git hash:\s*(\S+)');
r.ownSerial = firstMatch(t, '[| ]serial:\s*(\S+)');
r.cards = numel(regexp(t, 'ID:\s*TwinRX'));
r.usb = str2double(firstMatch(t, 'Operating over USB\s*(\d)'));
if isnan(r.usb), r.usb = 0; end                 % 0 = not known
r.isTwinRX = false;
r.rxChannels = 2;
r.txChannels = 2;
switch r.platform
    case 'B210'
        r.model = 'USRP B210';
    case 'B200'
        r.model = 'USRP B200'; r.rxChannels = 1; r.txChannels = 1;
    case {'X310','X300'}
        % without a list of its cards, assume the 2955 this tool is meant for
        listed = contains(t, {'Dboard','TwinRX'}); r.isTwinRX = contains(t, 'TwinRX') || ~listed;
        if ~listed
            r.model = 'USRP-2955 (X310)'; r.rxChannels = 4; r.txChannels = 0;
        elseif ~r.isTwinRX
            r.model = ['USRP ' r.platform];
        else
            r.rxChannels = 4; r.txChannels = 0;
            if r.product == 30960
                r.model = 'USRP-2955';
            elseif r.product == 30959
                r.model = 'USRP-2945';
            else
                r.model = [r.platform ' with TwinRX'];
            end
        end
    otherwise
        r.model = ['USRP ' r.platform];
end
end

function s = firstMatch(t, pattern)
s = regexp(t, pattern, 'tokens', 'once');
if isempty(s), s = ''; else, s = s{1}; end
end
