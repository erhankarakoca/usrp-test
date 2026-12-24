function n = usrpsOnUsb(text)
%USRPSONUSB How many B2xx radios Windows sees on USB (Ettus and NI versions).
%   Numbers from the UHD source, b200_iface.hpp. Parts of one device (MI_xx)
%   are not counted again.
n = 0;
for line = regexp(char(text), '[^\r\n]+', 'match')
    n = n + (~isempty(regexpi(line{1}, 'VID_2500&PID_002[0-2]|VID_3923&PID_781[34]', 'once')) && ~contains(line{1}, '&MI_', 'IgnoreCase', true));
end
end
