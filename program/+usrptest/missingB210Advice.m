function t = missingB210Advice(usb)
%MISSINGB210ADVICE What to check when a connected B210 is not found.
%   The search leaves out a radio that another program is using.
if ~contains(usb, 'VID_', 'IgnoreCase', true)
    t = 'That is fine if none is connected. Otherwise unplug it and plug it into another USB 3 port, straight on the computer. Its light must be on.';
    return
end
driver = 'open the Add-Ons panel in MATLAB and click the setup button of the B210 add-on. It installs the USB driver.';
if contains(usb, '|OK|', 'IgnoreCase', true)
    t = ['Windows sees a USRP on USB but MATLAB does not. Probably another program is using it: close other MATLAB windows, GNU Radio and LabVIEW, ' ...
        'or unplug the radio and plug it in again. If that does not help, ' driver];
else
    t = ['Windows sees a USRP on USB but has no working driver for it. To repair that, ' driver];
end
end
