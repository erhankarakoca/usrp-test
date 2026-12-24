function s = checkSamples(x)
%CHECKSAMPLES Is a receiver delivering real, changing, unclipped data?
%   alive    I and Q both move over at least three values
%   level    signal plus noise power without the DC part (dBFS)
%   dc       DC offset (dBFS)      peak      largest I or Q value (1 = full scale)
%   clipped  share of samples stuck at full scale
x = double(x(:));
part = x(1:min(end,20000));
s.alive = numel(unique(real(part))) >= 3 && numel(unique(imag(part))) >= 3;
s.level = 10*log10(max(mean(abs(x - mean(x)).^2), realmin));
s.dc = 20*log10(max(abs(mean(x)), realmin));
s.peak = max([abs(real(x)); abs(imag(x)); 0]);
s.clipped = mean(abs(real(x)) >= 0.999 | abs(imag(x)) >= 0.999);
end
