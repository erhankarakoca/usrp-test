function [w, f] = makeTone(fs, f, amplitude)
%MAKETONE A steady tone that can be repeated end to end without a phase jump.
%   The frequency is nudged (by at most 25 Hz) to fit a whole number of cycles.
n = round(0.02*fs);
f = round(f*n/fs)*fs/n;
w = amplitude*exp(2i*pi*f/fs*(0:n-1).');
end
