function t = imageAdvice(platform, probeText, release, other)
%IMAGEADVICE What to do when the firmware of a radio does not fit this MATLAB.
%   A 2955 keeps its FPGA image when it is switched off. One that works with
%   one MATLAB release must never get another image because of this test, so
%   the advice is to change the release, not the radio.
%   other is a second MATLAB release on this computer, '' if there is none.
if startsWith(platform, 'B2')                   % gets its firmware from the computer every time
    t = ['Its firmware does not fit this MATLAB. Unplug it and plug it in again. If that does not help, open the Add-Ons panel ' ...
        'in MATLAB and click the setup button of the B210 add-on.'];
    return
end
has = ''; needs = '';
v = regexp(char(probeText), 'compatibility number\s*([\d.]+), but got\s*([\d.]+)', 'tokens', 'once');
if ~isempty(v), has = [' (version ' v{2} ')']; needs = [', which needs version ' v{1}]; end
t = ['The FPGA image on this radio' has ' does not fit MATLAB ' release needs '. This test changes nothing on a radio. ' ...
    'Do not load another image. Use the MATLAB release that the radio already works with.' usrptest.otherRelease(other)];
if isempty(other), t = [t ' If it never worked with MATLAB, see README.txt.']; end
end
