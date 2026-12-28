function s = usrp_test_settings
%USRP_TEST_SETTINGS Settings for the USRP test.
%   The defaults suit radios standing within a few metres of each other.
%   Change a value, save the file, run the test again.

% How many radios do you want to test in one run? [] accepts whatever is found.
% With a number here the test ends as soon as all are done, and it fails if one
% is missing. 2955s are tested one after another, so count all of them.
s.expectedB210 = [];
s.expected2955 = [];

% The address of the 2955. All of them may have the same one, because only one is
% connected at a time.
s.address2955 = "192.168.10.2";

% Channels of a B210 to test. 2 needs an antenna on all four ports of every B210.
% 1 tests only side A (TX/RX and RX2 of RF A), if side B has no antennas.
s.channelsB210 = 2;

% Minutes to wait for the next radio after a test. 0 ends right away.
s.waitForNext = 15;

% Radio frequency in Hz. "auto" picks the quietest spot between 2.403 and 2.481 GHz.
s.toneFrequency = "auto";
s.wideFrequency = 2.442e9;       % centre of the bandwidth test, up to 40 MHz wide

% Highest transmit gain in dB. At 55 a B210 sends at most about -21 dBm, which is
% below the -15 dBm that its receive inputs survive, even over a cable. Raise it
% only for antennas that stand far apart, and never with a cable between radios.
s.maxTransmitGain = 55;

% Every B210 must run at least this fast without losing samples (samples per second).
% A 2955 has to manage the 4 x 1 MS/s of direction finding; more is only measured.
s.minimumRate = 10e6;

% Seconds to wait for a transmitter to come on air the first time.
s.startWait = 20;
end
