function t = otherRelease(name, key)
%OTHERRELEASE How to run the test with the second MATLAB on this computer.
%   RUN_USRP_TEST.bat puts its name and the key for it into the environment.
%   '' if there is no second one.
if nargin < 2, name = getenv('USRP_OTHER_MATLAB'); key = getenv('USRP_OTHER_KEY'); end
if isempty(name), t = ''; return; end
how = ['press ' key]; if key == 'N', how = 'press N, or just wait,'; end
only = ''; if ~strcmp(name, 'R2026a'), only = ' It tests B210s only.'; end
t = [' This computer also has MATLAB ' name ': start the test again and ' how ' to use it.' only];
end
