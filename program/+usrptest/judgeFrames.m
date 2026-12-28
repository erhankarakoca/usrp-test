function [status, value] = judgeFrames(bad, count, seconds, nominal)
%JUDGEFRAMES Did a stream of frames arrive without losing data?
%   bad frames are those the driver calls incomplete. A stream that takes much
%   longer than its samples last has lost data too, even if the driver does not
%   say so. seconds is NaN for simulated radios, which do not run in real time.
value = sprintf('4 inputs at 1 MS/s, %d of %d frames complete', count - bad, count); status = 'PASS';
if bad >= 0.05*count, status = 'FAIL'; end
if seconds > 1.5*nominal
    status = 'FAIL'; value = sprintf('%s, but they took %.1f s instead of %.1f s', value, seconds, nominal);
end
end
