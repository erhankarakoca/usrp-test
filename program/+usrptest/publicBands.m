function [f, band, names, guard] = publicBands()
%PUBLICBANDS Frequencies where strong public transmitters are almost always on.
%   FM radio and the mobile network downlinks used in Europe and Turkey.
%   f is in Hz; band says to which entry of names each frequency belongs.
%   guard is a nearby frequency for each band that is usually silent. Levels
%   are only comparable within a band: between bands a receiver switches
%   filters and amplifiers, and its own noise level jumps. The bands and
%   guards avoid the switching points of the TwinRX (UHD manual: 500, 800,
%   1200, 1800 and 3000 MHz) and of the B210 (2200 MHz).
names = {'FM radio','800 MHz','900 MHz','1800 MHz','2100 MHz','2600 MHz'};
steps = {88:108, 803.5:5:818.5, 927.5:5:957.5, 1807.5:5:1877.5, 2112.5:5:2167.5, 2622.5:5:2687.5};
guard = [109.5 826.5 917.5 2017.5 2017.5 2695]*1e6;
f = [steps{:}]*1e6;
band = repelem(1:numel(steps), cellfun(@numel, steps));
end
