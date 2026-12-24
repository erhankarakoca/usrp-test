function [w, f] = makeComb(fs, bandwidth, amplitude)
%MAKECOMB 32 equal tones spread evenly over a bandwidth, repeatable end to end.
%   The tones sit a quarter step off centre. That keeps them clear of the
%   transmitter's own carrier leak at 0 Hz, and it keeps a receiver's mirror
%   image of one half of the band from landing on the tones of the other half.
n = round(0.01*fs);
step = bandwidth/32;
k = (-16:15).';
f = round((k + 0.25)*step*n/fs)*fs/n;
phase = pi*(k + 16).^2/32;                      % spreads the peaks out in time
t = (0:n-1).'/fs;
w = zeros(n,1);
for i = 1:32
    w = w + exp(1i*(2*pi*f(i)*t + phase(i)));
end
w = amplitude*w/max(abs(w));
end
