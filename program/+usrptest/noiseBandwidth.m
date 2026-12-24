function [width, share] = noiseBandwidth(x, fs)
%NOISEBANDWIDTH How much of the sampled band a receiver really passes.
%   Without a test signal the receiver's own noise shows it: where a filter
%   cuts something off, the noise is missing too. Counts the part of the band
%   that is less than 6 dB below the level of the good part.
[P, freq] = usrptest.medianSpectrum(x(:) - mean(x), fs, 1024);
P = movmedian(P, 17);                           % single signals do not count
s = sort(P); good = s(ceil(0.8*end));
share = mean(P >= good/4);
width = share*numel(P)*(freq(2) - freq(1));
end
