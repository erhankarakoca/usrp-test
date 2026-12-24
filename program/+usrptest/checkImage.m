function changed = checkImage(log, r)
%CHECKIMAGE Does this 2955 still carry the FPGA image it had before the test?
%   This test loads no image. But MathWorks documents that its receiver object
%   does, when a radio carries the image of another Wireless Testbench
%   application. That must not go unnoticed.
changed = false;
if isempty(r.fpga), return; end
try [text, bad] = probesdru(r.address); catch e, text = getReport(e); bad = 1; end
now = usrptest.describeRadio(struct('Platform',r.platform,'IPAddress',r.address,'SerialNum',r.serial,'Status',''), text);
if bad || isempty(now.fpga), log.keep([r.serial ': the image could not be read again after the test'], text); return; end
if strcmp(now.fpga, r.fpga) && strcmp(now.build, r.build)
    log.add(r.serial, 'Connection', 0, 'PASS', ['FPGA image ' r.fpga ' is unchanged after the test']);
else
    changed = true;
    log.add(r.serial, 'Connection', 0, 'WARN', sprintf('its FPGA image was %s (%s) and is now %s (%s)', r.fpga, r.build, now.fpga, now.build), ...
        ['MATLAB ' log.computer.MATLAB ' loaded its own image when it opened the radio. This test did not ask for that. ' ...
        'Do not connect another 2955 to this MATLAB release until you know that this one still works everywhere you need it.']);
end
end
