function check_driver(versionFile, standinLog)
%CHECK_DRIVER The tool with the real USRP driver and a stand-in for a 2955.
%   The stand-in (standin2955.py) answers at 192.168.10.2 with the image version
%   that is written into versionFile. See how the driver of this release judges it.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(root, fullfile(root,'program'));
fprintf('R%s, driver %s\n', version('-release'), getSDRuDriverVersion);
s = usrp_test_settings; s.waitForNext = 0;
for v = {'39.2','39.3','38.0','40.0'}
    fid = fopen(versionFile, 'w'); fprintf(fid, '%s', v{1}); fclose(fid);
    fprintf('\n################ a 2955 with image %s\n', v{1});
    show('findsdru',  @() disp(findsdru));
    show('findsdru, one address', @() disp(findsdru('192.168.10.2')));
    show('findsdru, in detail', @() disp(findsdru('192.168.10.2', StatusOnly=false)));
    show('probesdru', @() probe());
    show('the tool', @() tool(s));
end
x = struct('platform','X310','serial','31ABC55','address','192.168.10.2','isTwinRX',true);
fid = fopen(versionFile, 'w'); fprintf(fid, '39.2'); fclose(fid);
fprintf('\n################ opening it to receive\n');
show('one input', @() capture(usrptest.Receiver(x, 5e6, 1, 2.45e9)));
show('four inputs', @() capture(usrptest.Receiver(x, 1e6, 1:4, 2.45e9)));
fprintf('\n################ what the stand-in saw\n%s\n', fileread(standinLog));
end
function probe(), [t, bad] = probesdru('192.168.10.2'); fprintf('bad = %g\n%s\n', bad, t); end
function tool(s), r = run_usrp_test("real", Show=false, Settings=s, Folder=fullfile(tempdir,'real')); fprintf('--> %s, exit code %d\n', r.overall, r.exitCode); type(strrep(r.report,'.html','_log.txt')); end
function show(what, f)
fprintf('\n======== %s\n', what); t = tic;
try f(); catch e, fprintf('ERROR %s\n%s\n', e.identifier, regexprep(e.message, '(?m)^', '    | ')); end
fprintf('    (%.0f s)\n', toc(t));
end
