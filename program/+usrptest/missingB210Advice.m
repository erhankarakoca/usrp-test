function t = missingB210Advice(usb)
%MISSINGB210ADVICE What to check when a connected B210 is not found.
if contains(usb, 'VID_', 'IgnoreCase', true)
    t = 'Windows sees a USRP on USB but MATLAB does not. Install the USB driver: open the Add-Ons panel in MATLAB and click the setup button of the B210 add-on.';
else
    t = 'That is fine if none is connected. Otherwise unplug it and plug it into another USB 3 port, straight on the computer. Its light must be on.';
end
end
