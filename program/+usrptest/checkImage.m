function halt = checkImage(log, r, settings)
%CHECKIMAGE Does this 2955 still carry the FPGA image it had before the test?
%   This test loads no image and only opens radios whose image MATLAB accepts.
%   If the image changes all the same, that must not go unnoticed. halt says
%   why no further 2955 may be connected; it is empty when all is well.
halt = '';
if isempty(r.fpga), return; end
for attempt = 1:2
    text = usrptest.readRadio(log, r.address); now = usrptest.describeRadio(struct('Platform',r.platform,'IPAddress',r.address,'SerialNum',r.serial,'Status',''), text);
    if ~isempty(now.build), break; end
    pause(settings.searchAgain);                % MATLAB may need a moment to let go of the radio
end
if isempty(now.build) && ~usrptest.answersPing(r.address, log.mode)
    log.add(r.serial, 'Connection', 0, 'FAIL', 'it does not answer on the network any more', ...
        'Check its power and its network cable, and wait 1 minute. Its test starts again by itself when the radio answers. Leave the cable where it is while a test is running.');
elseif isempty(now.build)
    value = ['its FPGA image was ' r.fpga ' before the test and could not be read again afterwards'];
    if ~log.has(r.serial, 'Receive', 'FAIL'), log.add(r.serial, 'Connection', 0, 'INFO', value); return; end
    halt = 'The FPGA image of this 2955 cannot be read any more. Do not unplug it now. The card below says more.';
    log.add(r.serial, 'Connection', 0, 'FAIL', value, ['Maybe MATLAB is still loading an image onto the radio. Do not unplug the radio or ' ...
        'its cable for 10 minutes. Then start the test again with only this 2955.']);
elseif strcmp(now.fpga, r.fpga) && strcmp(now.build, r.build)
    log.add(r.serial, 'Connection', 0, 'PASS', ['FPGA image ' r.fpga ' is unchanged after the test']);
else
    halt = 'The FPGA image of this 2955 was changed while MATLAB used it. The card below says more.';
    log.add(r.serial, 'Connection', 0, 'WARN', sprintf('its FPGA image was %s (%s) and is now %s (%s)', r.fpga, r.build, now.fpga, now.build), ...
        ['MATLAB ' log.computer.MATLAB ' loaded its own image when it opened the radio. This test did not ask for that. ' ...
        'Do not connect another 2955 to this MATLAB release until you know that this one still works everywhere you need it.']);
end
end
