function adviseMissing(log, can, windows, settings)
%ADVISEMISSING Say which kinds of radio are not connected, and what to check.
%   Called after every search, so that the window and the report show how it is now.
log.forgetTest('Not connected'); platforms = {''};
if ~isempty(log.radios), platforms = {log.radios.platform}; end
has2955 = any(startsWith(platforms,'X3')); b210s = nnz(startsWith(platforms,'B2'));
if isempty(log.radios)
    log.add('', 'Not connected', 0, 'FAIL', 'No USRP was found', ...
        ['Check power, USB and network cables. Unplug a B210 and plug it in again. Close other programs that use a radio. ' ...
        'The test starts by itself when a radio answers.']);
end
onUsb = usrptest.usrpsOnUsb(windows.usb);
if can.B210 && b210s > 0 && onUsb > b210s
    log.add('', 'Not connected', 0, 'FAIL', sprintf('Windows sees %d USRPs on USB, MATLAB found %d', onUsb, b210s), ...
        'Unplug the missing one and plug it into another USB 3 port. If another program is using it, close that program first.');
end
if can.B210 && b210s == 0 && ~isequal(settings.expectedB210, 0)
    log.add('', 'Not connected', 0, 'INFO', 'No B210 was found', usrptest.missingB210Advice(windows.usb));
end
if has2955 || isequal(settings.expected2955, 0), return; end
if ~can.release2955
    if windows.answers2955, log.add('', 'Not connected', 0, 'SKIP', 'Something answers at 192.168.10.2, maybe a USRP-2955', ['Test a 2955 with MATLAB R2026a.' usrptest.otherRelease]); end
    return
end
if ~can.X310, return; end
if windows.answers2955                              % maybe a 2955 that could not be tested, so this is no clean pass
    log.add('', 'Not connected', 0, 'SKIP', 'Something answers at 192.168.10.2, but MATLAB finds no USRP-2955 there', ...
        ['Another program may be using the radio: close other MATLAB windows, GNU Radio and LabVIEW, or switch the radio off and on. ' ...
        'Also allow MATLAB in the Windows firewall. If it is no radio, set expected2955 to 0 in usrp_test_settings.m.']);
else
    log.add('', 'Not connected', 0, 'INFO', 'No USRP-2955 was found', usrptest.missing2955Advice(windows.adapters));
end
end
