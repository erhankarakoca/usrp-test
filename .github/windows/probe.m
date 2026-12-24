function probe(first)
%PROBE What the two real USRP add-ons do in one MATLAB session, without a radio.
%   first is the type of radio that is opened first, 'B210' or 'X310'.
fprintf('MATLAB %s, %s, %s\n', version, computer, matlabroot);
section('Which files win?');
for f = {'findsdru','probesdru','getSDRuDriverVersion','sdruload','radioSetupWizard','comm.SDRuReceiver','comm.SDRuTransmitter'}
    w = which(f{1}, '-all'); fprintf('%s\n', f{1}); fprintf('    %s\n', w{:});
end
section('Driver'); show(@() disp(getSDRuDriverVersion));
section('Opening both types of radio in one session');
order = {'B210','X310'}; if strcmp(first,'X310'), order = flip(order); end
for p = order
    for c = {'comm.SDRuReceiver','comm.SDRuTransmitter'}
        fprintf('%s for %s: ', c{1}, p{1}); show(@() opened(feval(c{1}, 'Platform', p{1})));
    end
end
if ~strcmp(first, 'B210'), return; end

section('Installed add-ons');
show(@() disp(matlab.addons.installedAddons));
show(@() disp(struct2table(matlabshared.supportpkg.getInstalled, 'AsArray', true)));
section('Images that belong to this release');
show(@images);
section('The settings this tool uses, on the real objects');
here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(here)); addpath(root, fullfile(root,'program'));
s = usrp_test_settings; s.settle = 0.3; s.searchAgain = 1; s.lookEvery = 1; s.startWait = 3; s.waitForNext = 0;
b = struct('platform','B210','serial','0000000','address','','isTwinRX',false);
x = struct('platform','X310','serial','0000000','address','192.168.10.2','isTwinRX',true);
for rate = [1e6 5e6 10e6 25e6 50e6 100e6]
    fprintf('2955 alone, %g MS/s: ', rate/1e6); show(@() opened(usrptest.Receiver(x, rate, 1, 2.45e9)));
    fprintf('2955 four inputs, %g MS/s: ', rate/1e6); show(@() opened(usrptest.Receiver(x, rate, 1:4, 2.45e9)));
end
for rate = [1e6 5e6 10e6 20e6 30.72e6 40e6 56e6 61.44e6]
    fprintf('B210 one input, %g MS/s: ', rate/1e6); show(@() opened(usrptest.Receiver(b, rate, 1, 2.45e9)));
    fprintf('B210 two inputs, %g MS/s: ', rate/1e6); show(@() opened(usrptest.Receiver(b, rate, [1 2], 2.45e9)));
    fprintf('B210 two outputs, %g MS/s: ', rate/1e6); show(@() opened(usrptest.Transmitter(b, rate, 2.45e9, [1 2], s)));
end
section('What the real functions say when no radio is there');
show(@() disp(findsdru)); show(@() disp(findsdru('192.168.10.2'))); show(@() disp(findsdru('192.168.10.2', StatusOnly=false)));
show(@() nothingThere()); show(@() capture(usrptest.Receiver(b, 5e6, 1, 2.45e9))); show(@() capture(usrptest.Receiver(x, 5e6, 1, 2.45e9)));
show(@() start(usrptest.Transmitter(b, 5e6, 2.45e9, [1 2], s), 1, 0.4*exp(2i*pi*(0:4999).'/50), 20));
section('What Windows says about itself');
show(@() disp(usrptest.windowsFacts())); w = usrptest.windowsFacts(); show(@() disp(struct2table(w.adapters, 'AsArray', true))); show(@() disp(w.usb));
section('The tool with real add-ons and no radio');
show(@() result(run_usrp_test("real", Show=false, Settings=s, Folder=fullfile(tempdir,'real'))));
section('The simulated test, although the real add-ons are installed');
show(@() result(run_usrp_test("virtual", Show=false, Folder=fullfile(tempdir,'virtual'))));
section('And the real mode again afterwards: are the real functions back?');
fprintf('    %s\n', which('findsdru'), which('comm.SDRuReceiver'));
end

function section(t), fprintf('\n======== %s\n', t); end
function opened(o), fprintf('ok (%s)\n', class(o)); end
function result(r), fprintf('--> %s, exit code %d, %s\n', r.overall, r.exitCode, r.report); end
function nothingThere(), [t, bad] = probesdru('192.168.10.2'); fprintf('bad = %g\n%s\n', bad, t); end
function show(f)
t = tic;
try f(); catch e, fprintf('ERROR %s\n%s\n', e.identifier, regexprep(e.message, '(?m)^', '    | ')); end
if toc(t) > 3, fprintf('    (took %.0f s)\n', toc(t)); end
end
function images()
root = matlabshared.supportpkg.getSupportPackageRoot; fprintf('support packages: %s\n', root);
for p = {'usrp_x310_fpga*','usrp_b210*','inventory.json','manifest.txt','uhd.dll','uhd_find_devices.exe','uhd_usrp_probe.exe','uhd_image_loader.exe','uhd_config_info.exe'}
    d = dir(fullfile(root, '**', p{1})); for q = d.', fprintf('    %10d  %s\n', q.bytes, fullfile(q.folder, q.name)); end
    if strcmp(p{1},'inventory.json') || strcmp(p{1},'manifest.txt'), for q = d.', t = splitlines(string(fileread(fullfile(q.folder,q.name)))); disp(t(contains(t, "x310") | contains(t,"b210"))); end, end
end
end
