function t = missingB210Advice(usb)
%MISSINGB210ADVICE What to check when a connected B210 is not found.
if contains(usb, 'VID_', 'IgnoreCase', true)
    t = 'Windows sees a USRP on USB but MATLAB does not. Install the USB driver: in MATLAB open Add-Ons > Manage Add-Ons and run the setup of the USRP add-on again.';
else
    t = 'That is fine if none is connected. Otherwise unplug it and plug it into another USB 3 port, straight on the computer. Its light must be on.';
end
end
