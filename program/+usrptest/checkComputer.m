function can = checkComputer(log, settings)
%CHECKCOMPUTER MATLAB release, USRP add-ons and driver.
%   can.B210 and can.X310 say which radios this MATLAB is able to open, and
%   can.release2955 whether it is the release that a 2955 may be opened with.
forB210 = 'Communications Toolbox Support Package for USRP Radio';
for2955 = 'Wireless Testbench Support Package for NI USRP Radios';
can = struct('B210',false,'X310',false,'any',false,'release',settings.release,'release2955',strcmp(settings.release,'R2026a'),'forB210',forB210,'for2955',for2955,'installed',{{}},'channelsB210',2);
if isfield(settings, 'channelsB210'), can.channelsB210 = settings.channelsB210; end
log.computer.MATLAB = ['R' version('-release')];
log.computer.System = computer('arch');
if isMATLABReleaseOlderThan('R2026a')
    log.add('', 'Computer', 0, 'FAIL', ['MATLAB ' log.computer.MATLAB], 'This test needs MATLAB R2026a or R2026b.');
    return
end
log.add('', 'Computer', 0, 'PASS', ['MATLAB ' log.computer.MATLAB]);
if isempty(which('findsdru')) || isempty(which('comm.SDRuReceiver'))
    log.add('', 'Computer', 0, 'FAIL', 'MATLAB has no USRP add-on', ...
        [sprintf('In MATLAB open Home > Add-Ons and install "%s" for the B210 and "%s" for the 2955. Every MATLAB release needs its own.', ...
        forB210, for2955) usrptest.keepImage usrptest.otherRelease]);
    return
end
can.any = true;
for f = {'findsdru','comm.SDRuReceiver','comm.SDRuTransmitter'}
    w = which(f{1}, '-all'); log.keep(['which ' f{1}], strjoin(w, newline));
end
names = {};                                      % installed add-ons, to tell "missing" from "not usable"
try a = matlab.addons.installedAddons; names = strcat(cellstr(a.Name), {' '}, cellstr(a.Version)); catch, end
try                                              % hardware support packages have a list of their own
    p = matlabshared.supportpkg.getInstalled;
    for q = p(:).', v = struct2cell(q); names{end+1,1} = strjoin(v(cellfun(@ischar, v)), ' | '); end %#ok<AGROW>
catch
end
can.installed = names; log.keep('add-ons', strjoin(names, newline));
try log.computer.Driver = getSDRuDriverVersion; catch, log.computer.Driver = 'unknown'; end
can.B210 = canOpen('B210', log); can.X310 = can.release2955 && canOpen('X310', log);
if can.B210, log.add('', 'Computer', 0, 'PASS', 'Add-on for the B210 works');
elseif ~isequal(settings.expectedB210, 0)
    log.add('', 'Computer', 0, 'INFO', 'B210 radios cannot be tested', usrptest.addOnAdvice(names, forB210));
end
if ~can.release2955
    if ~isequal(settings.expected2955, 0), log.add('', 'Computer', 0, 'INFO', ['MATLAB ' settings.release ' tests B210s only'], ['A USRP-2955 is only tested with MATLAB R2026a, which its FPGA image belongs to.' usrptest.otherRelease]); end
elseif can.X310, log.add('', 'Computer', 0, 'PASS', 'Add-on for the USRP-2955 works');
elseif ~isequal(settings.expected2955, 0)
    log.add('', 'Computer', 0, 'INFO', 'USRP-2955 radios cannot be tested', usrptest.addOnAdvice(names, for2955));
end
log.add('', 'Computer', 0, 'INFO', ['USRP driver ' log.computer.Driver]);
end

function yes = canOpen(platform, log)
% Creating the object does not touch a radio; it fails when the add-on is missing.
try comm.SDRuReceiver('Platform', platform); yes = true; catch e, yes = false; log.keep(['opening ' platform], e); end
end
