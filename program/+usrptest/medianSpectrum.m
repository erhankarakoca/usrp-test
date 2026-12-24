function [P, freq, floorPerBin] = medianSpectrum(x, fs, L)
%MEDIANSPECTRUM Power per frequency bin, ignoring short bursts of interference.
%   Uses the median over many short looks instead of the average, so Wi-Fi
%   bursts that are on for less than half the time barely change the result.
%   P is scaled so that a full-scale tone adds up to 1 (0 dBFS).
x = x(:);
L = min(L, 2^floor(log2(numel(x)/8)));
n = (0:L-1).';
win = 0.35875 - 0.48829*cos(2*pi*n/L) + 0.14128*cos(4*pi*n/L) - 0.01168*cos(6*pi*n/L);
starts = 0:L/2:numel(x)-L;
X = fft(x(n + 1 + starts).*win);
P = fftshift(median(abs(X).^2, 2))/(L*sum(win.^2));
freq = (-L/2:L/2-1).'*fs/L;
floorPerBin = median(P);
end
