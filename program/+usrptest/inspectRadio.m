function r = inspectRadio(log, can, windows, found)
%INSPECTRADIO What a connected radio is, and whether it can be tested.
key = found.IPAddress; if isempty(key), key = found.SerialNum; end
try [text, bad] = probesdru(key); catch, text = ''; bad = 1; end
if strcmp(found.Status, 'Success')              % the quick search does not check the firmware
    try d = findsdru(key, StatusOnly=false); found.Status = char(d(1).Status); catch, end
end
log.keep(['probesdru ' char(key)], text);
if bad, text = ''; end
r = usrptest.describeRadio(found, text);
r.shown = r.serial; if isempty(r.serial), r.shown = 'not readable'; end      % for people
r.serial = found.Key;                                                        % for the program
r.where = r.address; if r.usb > 0, r.where = sprintf('USB %d', r.usb); elseif isempty(r.where), r.where = 'USB'; end
r.usable = false; r.connected = true; r.bestRate = NaN; r.bandwidth = 0; r.verdict = '';
if startsWith(r.platform,'B2'), opens = can.B210; addOn = can.forB210; else, opens = can.X310; addOn = can.for2955; end
state = lower(r.status); value = [r.model ' on ' r.where];
if ~strcmp(r.platform,'B210') && ~r.isTwinRX
    log.add(r.serial, 'Connection', 0, 'SKIP', value, 'This test covers the USRP B210 and the USRP-2955 only.');
elseif ~opens
    log.add(r.serial, 'Connection', 0, 'FAIL', value, usrptest.addOnAdvice(can.installed, addOn));
elseif contains(state,'success')
    if ~isempty(r.fpga), value = sprintf('%s, FPGA image %s', value, r.fpga); end
    r.usable = true; log.testing = union(log.testing, {r.serial});
    log.add(r.serial, 'Connection', 0, 'PASS', value);
    t = ''; if ~isempty(r.address), t = usrptest.adapterAdvice(windows.adapters, r.address); end
    if ~isempty(t), log.add(r.serial, 'Connection', 0, 'INFO', 'network adapter setting', t); end
elseif contains(state,'compatible')
    fix = 'Open the Radio Setup wizard (type radioSetupWizard in MATLAB), load the image it offers, then switch the radio off and on.';
    if startsWith(r.platform,'B2'), fix = 'Unplug it and plug it in again. If that does not help, run the setup of the B210 add-on again (Add-Ons > Manage Add-Ons).'; end
    log.add(r.serial, 'Connection', 0, 'FAIL', value, ['Its firmware does not match this MATLAB. ' fix]);
elseif contains(state,'busy')
    log.add(r.serial, 'Connection', 0, 'FAIL', value, 'It is in use by another program or MATLAB window, or by an earlier test that is still running in the background. Close it, or wait a minute, and run the test again.');
else
    log.add(r.serial, 'Connection', 0, 'FAIL', value, sprintf(['It was found but does not answer (%s). Check its power and cable, ' ...
        'and that the network adapter is in the same 192.168.x range.'], r.status));
end
end
