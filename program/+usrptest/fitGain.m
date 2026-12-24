function g = fitGain(gain, level)
%FITGAIN Does the measured level follow the gain setting, dB for dB?
%   slope  1 means 10 dB more gain gives 10 dB more signal
%   worst  largest distance of any point from that ideal line (dB)
gain = gain(:); level = level(:);
p = polyfit(gain - mean(gain), level, 1);
g.slope = p(1);
d = level - gain;
g.worst = max(abs(d - median(d)));
end
