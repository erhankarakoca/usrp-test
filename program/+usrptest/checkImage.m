function changed = checkImage(log, r, settings)
%CHECKIMAGE Does this 2955 still carry the FPGA image it had before the test?
%   This test loads no image. But MathWorks documents that its receiver object
%   does, when a radio carries the image of another Wireless Testbench
%   application. That must not go unnoticed.
changed = false;
if isempty(r.fpga), return; end
for attempt = 1:2
    try [text, bad] = probesdru(r.address); catch e, text = getReport(e); bad = 1; end
    if ~bad, break; end
    pause(settings.searchAgain);                % MATLAB may need a moment to let go of the radio
end
now = usrptest.describeRadio(struct('Platform',r.platform,'IPAddress',r.address,'SerialNum',r.serial,'Status',''), text);
if bad || isempty(now.fpga)
    log.keep([r.serial ': reading the image version again'], text);
    log.add(r.serial, 'Connection', 0, 'INFO', ['its FPGA image was ' r.fpga ' before the test and could not be read again afterwards']); return
end
if strcmp(now.fpga, r.fpga) && strcmp(now.build, r.build)
    log.add(r.serial, 'Connection', 0, 'PASS', ['FPGA image ' r.fpga ' is unchanged after the test']);
else
    changed = true;
    log.add(r.serial, 'Connection', 0, 'WARN', sprintf('its FPGA image was %s (%s) and is now %s (%s)', r.fpga, r.build, now.fpga, now.build), ...
        ['MATLAB ' log.computer.MATLAB ' loaded its own image when it opened the radio. This test did not ask for that. ' ...
        'Do not connect another 2955 to this MATLAB release until you know that this one still works everywhere you need it.']);
end
end
