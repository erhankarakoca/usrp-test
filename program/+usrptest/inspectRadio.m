function r = inspectRadio(log, can, windows, found)
%INSPECTRADIO What a connected radio is, and whether it can be tested.
is2955 = startsWith(found.Platform, 'X3'); isB2 = startsWith(found.Platform, 'B2'); text = ''; answer = '';
if is2955 && can.release2955
    text = usrptest.readRadio(log, found.IPAddress); answer = text;
elseif isB2
    try [text, bad] = probesdru(found.SerialNum); catch, text = ''; bad = 1; end
    if bad && strcmp(found.Status, 'Success')           % the quick search does not say why a radio cannot be opened
        try [~, d] = evalc('findsdru(found.SerialNum, StatusOnly=false)'); found.Status = char(d(1).Status); catch, end
    end
    log.keep(['probesdru ' found.SerialNum], text); answer = char(text); if bad, text = ''; end
end
r = usrptest.describeRadio(found, text);
r.shown = r.serial; if isempty(r.serial), r.shown = 'not readable'; end      % for people
r.serial = found.Key;                                                        % for the program
r.where = r.address; if r.usb > 0, r.where = sprintf('USB %d', r.usb); elseif isempty(r.where), r.where = 'USB'; end
if isB2, r.rxChannels = min(r.rxChannels, can.channelsB210); r.txChannels = min(r.txChannels, can.channelsB210); end
r.usable = false; r.connected = true; r.bestRate = NaN; r.bandwidth = 0; r.verdict = '';
r.gbps = usrptest.linkSpeed(windows.adapters, r.address);
if isB2, opens = can.B210; addOn = can.forB210; else, opens = can.X310; addOn = can.for2955; end
state = lower(r.status); if contains(answer, 'compatibility number'), state = 'not compatible'; end
value = [r.model ' on ' r.where]; if ~isempty(r.fpga), value = sprintf('%s, FPGA image %s', value, r.fpga); end
if is2955 && ~can.release2955
    log.add(r.serial, 'Connection', 0, 'SKIP', value, usrptest.keepClosed(r, can.release));
elseif ~strcmp(r.platform,'B210') && ~r.isTwinRX
    log.add(r.serial, 'Connection', 0, 'SKIP', value, 'This test covers the USRP B210 and the USRP-2955 only.');
elseif ~opens
    log.add(r.serial, 'Connection', 0, 'FAIL', value, usrptest.addOnAdvice(can.installed, addOn));
elseif contains(state,'busy') || contains(answer,'claimed')
    log.add(r.serial, 'Connection', 0, 'FAIL', value, 'It is in use by another program or MATLAB window, or by an earlier test that is still running in the background. Close it, or wait a minute, and run the test again.');
elseif is2955 && ~isempty(usrptest.keepClosed(r, can.release))
    log.add(r.serial, 'Connection', 0, 'FAIL', value, usrptest.keepClosed(r, can.release));
elseif is2955 && r.cards < 2
    log.add(r.serial, 'Connection', 0, 'FAIL', value, sprintf('Only %d of 2 receiver cards was found, so the radio was not opened. Switch it off and on, wait 1 minute and start the test again.', r.cards));
elseif contains(state,'success')
    r.usable = true; log.testing = union(log.testing, {r.serial});
    log.add(r.serial, 'Connection', 0, 'PASS', value);
    if strcmp(r.platform,'B210') && r.rxChannels < 2, log.add(r.serial, 'Connection', 0, 'INFO', 'only side A (channel 1) is tested', 'channelsB210 is 1 in usrp_test_settings.m, so side B stays untested.'); end
elseif contains(state,'compatible')
    log.add(r.serial, 'Connection', 0, 'FAIL', value, usrptest.b210FirmwareAdvice);
else
    log.add(r.serial, 'Connection', 0, 'FAIL', value, sprintf('It was found but does not answer (%s). Unplug it and plug it in again.', r.status));
end
end
