function m = measureTone(x, fs, f, maxOffset)
%MEASURETONE Strength of a tone expected near f, in dB relative to full scale.
%   level       tone power (dBFS)          noise       noise power in the band (dBFS)
%   snr         level minus noise (dB)     offset      measured minus expected (Hz)
%   prominence  how far the tone stands above the noise at its own frequency (dB)
[P, freq, floorPerBin] = usrptest.medianSpectrum(x, fs, 2048);
P = max(P, realmin);
look = find(abs(freq - f) <= maxOffset);
[top, i] = max(P(look));
i = look(i);

near = max(i-4,1):min(i+4,numel(P));
tonePower = max(sum(P(near) - floorPerBin), realmin);
noisePower = floorPerBin/log(2)*numel(P);       % median of noise is ln(2) of its mean

p = log(P([max(i-1,1) i min(i+1,end)]));        % refine between bins
bend = p(1) - 2*p(2) + p(3);
if bend < 0, shift = 0.5*(p(1) - p(3))/bend; else, shift = 0; end

m.level = 10*log10(tonePower);
m.noise = 10*log10(max(noisePower, realmin));
m.snr = m.level - m.noise;
m.offset = freq(i) + shift*(freq(2) - freq(1)) - f;
m.prominence = 10*log10(top/max(floorPerBin, realmin));
end
