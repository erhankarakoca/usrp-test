function t = keepClosed(r, release)
%KEEPCLOSED Why this 2955 must not be opened with this MATLAB; '' if it may be.
%   A 2955 keeps its FPGA image when it is switched off. If the image is not the
%   one that a MATLAB release expects, MATLAB replaces it as soon as it opens the
%   radio. If that is interrupted, the radio may not answer any more. So only the
%   image that comes with R2026a is opened, and only with R2026a.
image = '39.2'; build = '6a990d9'; t = '';
if ~strcmp(release, 'R2026a')
    t = ['The radio was not opened. Test a 2955 with MATLAB R2026a only: MATLAB ' release ' could put another FPGA image on it.' usrptest.otherRelease];
elseif isempty(r.fpga)
    t = ['Its FPGA image could not be read, so the radio was not opened. Close other programs that use it. If it was only just switched on, ' ...
        'wait 1 minute. Then start the test again.'];
elseif ~strcmp(r.fpga, image) || ~strcmp(r.build, build)
    has = r.fpga; if ~isempty(r.build), has = [has ' (' r.build ')']; end
    t = sprintf(['It has the FPGA image %s, and this test needs %s (%s), which comes with MATLAB R2026a. MATLAB would replace the image, so the radio ' ...
        'was not opened. Do not open it in MATLAB either. Check it with your lab''s own radio check before anybody writes an image; README.txt says how to go on.'], has, image, build);
end
end
