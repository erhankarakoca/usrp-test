function [clock, divider] = b210Clock(rate)
%B210CLOCK Master clock and divider that give a B210 the wanted sample rate.
%   The clock must stay between 5 and 61.44 MHz. Even dividers are preferred,
%   because they use the radio's sharper filters.
if rate < 5e6
    divider = 20e6/rate;
else
    options = [4 2 1];
    options = options(rate*options <= 61.44e6);
    if isempty(options), divider = NaN; else, divider = options(1); end
end
if ~(divider >= 1 && divider == round(divider))
    error('usrptest:rate', 'A B210 cannot run at %.4g MS/s.', rate/1e6);
end
clock = rate*divider;
end
