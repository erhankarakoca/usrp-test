function text = uhdTool(name, device)
%UHDTOOL What one of the driver's own programs says about the radios.
%   Only the two that read are allowed here. MATLAB's own functions are not used
%   for a 2955 before its FPGA image is known, because MATLAB may replace it.
if ~any(strcmp(name, {'uhd_find_devices','uhd_usrp_probe'}))
    error('usrptest:tool', '%s is not one of the programs that only read.', name);
end
root = fullfile(matlabshared.supportpkg.getSupportPackageRoot, '3P.instrset');
home = fullfile(root, 'uhdbinary.instrset', 'win64'); program = fullfile(home, 'bin', [name '.exe']);
if ~isfile(program), error('usrptest:tool', 'The program %s is missing. Install the USRP add-on for this MATLAB release again.', program); end
change = {'PATH', strjoin({fullfile(home,'lib'), fullfile(home,'bin'), getenv('PATH')}, pathsep)};
images = dir(fullfile(root, 'uhdimage.instrset', 'uhd-images_*'));       % a B210 gets its firmware from there
if ~isempty(images), change(2,:) = {'UHD_IMAGES_DIR', fullfile(images(1).folder, images(1).name)}; end
for k = 1:size(change,1)
    back(k) = onCleanup(restore(change{k,1})); setenv(change{k,:}); %#ok<NASGU,AGROW>
end
[~, text] = system(sprintf('"%s" --args "%s" 2>&1', program, device));
end

function f = restore(name)
if isenv(name), old = getenv(name); f = @() setenv(name, old); else, f = @() unsetenv(name); end
end
