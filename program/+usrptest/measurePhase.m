function [phase, clear] = measurePhase(x)
%MEASUREPHASE Phase of the strongest tone on each input, in degrees against the first one.
%   x has one column per input. clear says on which inputs the tone stands well
%   above the noise; without that, its phase means nothing.
N = size(x,1); w = 0.5 - 0.5*cos(2*pi*(0:N-1).'/N);
P = abs(fft(x.*w)).^2; X = fft(x.*w); floorLevel = median(P, 1);
total = sum(P./max(floorLevel, realmin), 2); total([1:4 end-2:end]) = 0;       % the middle holds the receiver's own DC offset
[~, i] = max(total); near = mod(i-2:i, N) + 1;
phase = rad2deg(angle(sum(X(near,:).*conj(X(near,1)), 1)));
clear = max(P(near,:), [], 1) > 10^(16/10)*floorLevel;
end
