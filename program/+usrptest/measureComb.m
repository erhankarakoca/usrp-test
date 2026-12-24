function m = measureComb(x, fs, f, maxOffset)
%MEASURECOMB How much of a transmitted set of tones arrived.
%   fraction    share of the tones that were heard
%   bandwidth   distance between the lowest and highest tone heard (Hz)
%   offset      frequency difference between the two radios (Hz)
%   level       power of each tone (dBFS), heard marks the ones above the noise
%   spread      strongest minus weakest heard tone (dB), room echoes included
%   strength    how far the heard tones stand above the noise (dB); below 20 the
%               signal is too weak to say anything about the bandwidth
x = x(:) - mean(x);                             % the receiver's own offset is not a test tone
[P, freq, floorPerBin] = usrptest.medianSpectrum(x, fs, 2^round(log2(fs/2.5e3)));
P = max(P, realmin); floorPerBin = max(floorPerBin, realmin);
df = freq(2) - freq(1); nb = numel(P);
centre = round((f(:) - freq(1))/df) + 1;
at = @(i) P(min(max(i,1),nb));

% one shared offset for all tones: try each, keep the one that lines up best
tries = -ceil(maxOffset/df):ceil(maxOffset/df);
score = zeros(size(tries));
for t = 1:numel(tries)
    score(t) = sum(min(10*log10(at(centre + tries(t))/floorPerBin), 30));
end
[~, best] = max(score);
centre = centre + tries(best);

halfStep = max(floor(min(diff(sort(f(:))))/df/2), 8);
K = numel(f); level = -inf(K,1); prom = -inf(K,1); pos = nan(K,1);
for k = 1:K
    [top, j] = max(at(centre(k) + (-2:2))); c = centre(k) + j - 3;
    around = at(c + [-halfStep:-6, 6:halfStep]);
    localFloor = median(around);
    prom(k) = 10*log10(top/localFloor);
    near = at(c + (-4:4));
    level(k) = 10*log10(max(sum(near - localFloor), realmin));
    w = max(near - localFloor, 0);
    pos(k) = freq(min(max(c,1),nb)) + df*sum(w(:).*(-4:4).')/max(sum(w), realmin) - f(k);
end
m.heard = prom >= 10;
m.fraction = mean(m.heard);
m.level = level;
m.tones = f(:);
if any(m.heard)
    h = f(m.heard);
    m.bandwidth = max(h) - min(h);
    m.offset = median(pos(m.heard));
    m.spread = max(level(m.heard)) - min(level(m.heard));
    m.strength = median(prom(m.heard));
else
    m.bandwidth = 0; m.offset = NaN; m.spread = NaN; m.strength = 0;
end
end
