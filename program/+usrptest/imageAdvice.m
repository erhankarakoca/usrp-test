function t = imageAdvice(platform, probeText)
%IMAGEADVICE What to do when the firmware of a radio does not fit this MATLAB.
%   A 2955 keeps its FPGA image when it is switched off. R2026a (UHD 4.6) and
%   R2026b (UHD 4.9) both need an image of version 39, so changing the release
%   does not help. The advice must never be to load an image right away: this
%   test may be running next to radios that work.
if startsWith(platform, 'B2')                   % gets its firmware from the computer every time
    t = ['Its firmware does not fit this MATLAB. Unplug it and plug it in again. If that does not help, open the Add-Ons panel ' ...
        'in MATLAB and click the setup button of the B210 add-on.'];
    return
end
has = ''; needs = '39';
v = regexp(char(probeText), 'compatibility number\s*([\d.]+), but got\s*([\d.]+)', 'tokens', 'once');
if ~isempty(v), has = [' (version ' v{2} ')']; needs = v{1}; end
t = ['The FPGA image on this radio' has ' does not fit. MATLAB R2026a and R2026b both need version ' needs ...
    ', so this 2955 was never prepared for them. README.txt explains how to do that. This test changed nothing on the radio.'];
end
