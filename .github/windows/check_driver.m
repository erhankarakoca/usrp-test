function check_driver(versionFile, standinLog)
%CHECK_DRIVER The tool with the real USRP driver and a stand-in for a 2955.
%   The stand-in (standin2955.py) answers at 192.168.10.2 with the image version
%   that is written into versionFile, and notes every attempt to load an image.
%   39.2 is the image of R2026a, 39.3 the one of R2026b.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); addpath(root, fullfile(root,'program'));
fprintf('R%s, driver %s\n', version('-release'), getSDRuDriverVersion);
x = struct('platform','X310','serial','31ABC55','address','192.168.10.2','isTwinRX',true);
for v = {'39.2','39.3','38.0'}
    fid = fopen(versionFile, 'w'); fprintf(fid, '%s', v{1}); fclose(fid);
    fprintf('\n################ a 2955 with image %s\n', v{1});
    show(standinLog, 'findsdru, one address', @() disp(findsdru('192.168.10.2')));
    show(standinLog, 'probesdru', @() probe());
    show(standinLog, 'findsdru, in detail', @() disp(findsdru('192.168.10.2', StatusOnly=false)));
    show(standinLog, 'receiving with one input', @() profiled(@() capture(usrptest.Receiver(x, 5e6, 1, 2.45e9))));
    show(standinLog, 'receiving with four inputs', @() capture(usrptest.Receiver(x, 1e6, 1:4, 2.45e9)));
end
fprintf('\n################ what the add-on says about loading images\n');
d = dir(fullfile(matlabshared.supportpkg.getSupportPackageRoot, 'resources', '**', 'en', '*.xml'));
for f = d.'
    t = splitlines(string(fileread(fullfile(f.folder, f.name)))); t = strip(t(contains(t, ["efault FPGA","efault image","efault bitstream","ustom FPGA","ustom image","on-default"])));
    if ~isempty(t), fprintf('%s\n', f.name); fprintf('    %s\n', extractBefore(t + blanks(400), 400)); end
end
end
function profiled(f)
% the names of the functions that take part, also of those without readable code
profile('on'); try f(); e = []; catch e, end
p = profile('info'); profile('off'); n = {p.FunctionTable.FunctionName};
n = n(~cellfun(@isempty, regexpi(n, 'fpga|image|bitstream|rfnoc|block|load|driver|sdru|uhd', 'once')));
fprintf('    functions: %s\n', strjoin(unique(n), ', ')); if ~isempty(e), rethrow(e); end
end
function probe(), [t, bad] = probesdru('192.168.10.2'); fprintf('bad = %g\n%s\n', bad, t); end
function show(standinLog, what, f)
pause(3);                                       % until the stand-in is free again
before = numel(fileread(standinLog)); fprintf('\n======== %s\n', what); t = tic;
try f(); catch e, fprintf('ERROR %s\n%s\n', e.identifier, regexprep(e.message, '(?m)^', '    | ')); end
seen = fileread(standinLog); fprintf('    (%.0f s)  the stand-in noted:\n%s', toc(t), regexprep(seen(before+1:end), '(?m)^(?=.)', '      > '));
end
