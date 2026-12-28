function [status, value, note] = judgePhase(phase, clear, frameTime)
%JUDGEPHASE Does the phase between the inputs hold still? One row per frame.
%   Direction finding measures angles by this phase. People moving nearby shift
%   it a little; a steady turn means that the inputs do not share one clock.
good = all(clear, 2); t = (find(good) - 1)*frameTime;
if nnz(good) < 0.5*numel(good) || nnz(good) < 20
    status = 'INFO'; value = 'the phase between the inputs was not checked';
    note = 'Not every input hears the test signal clearly enough. Move the B210 closer or check the antennas, then test again.'; return
end
spread = 0; turning = [];
for c = 2:size(phase,2)
    u = unwrap(deg2rad(phase(good,c))); line = polyval(polyfit(t, u, 1), t); turn = abs(line(end) - line(1));
    if turn >= 2*pi && var(u - line) < 0.05*var(u), turning(end+1) = c; end %#ok<AGROW>
    away = angle(exp(1i*(u - angle(mean(exp(1i*u)))))); away = angle(exp(1i*(away - median(away))));
    spread = max(spread, rad2deg(1.4826*median(abs(away))));
end
note = '';
if ~isempty(turning)
    status = 'FAIL'; value = ['the phase between the inputs keeps turning, on input ' strjoin(compose('%d', turning), ' and ')];
    note = 'These inputs do not share one clock, so direction finding cannot work. Switch the radio off and on, wait 1 minute and test again.';
elseif spread > 30
    status = 'WARN'; value = sprintf('the phase between the inputs wanders by %.0f degrees', spread);
    note = 'People or things that move near the antennas can cause this. Test again while nothing moves, and check the antenna cables.';
else
    status = 'PASS'; value = sprintf('the phase between the inputs holds still (less than %.0f degrees of movement)', max(floor(spread) + 1, 2));
end
end
