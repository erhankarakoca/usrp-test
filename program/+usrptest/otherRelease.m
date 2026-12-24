function t = otherRelease(name)
%OTHERRELEASE How to run the test with the second MATLAB on this computer.
%   RUN_USRP_TEST.bat puts its name into the environment. '' if there is none.
if nargin < 1, name = getenv('USRP_OTHER_MATLAB'); end
t = ''; if ~isempty(name), t = [' This computer also has MATLAB ' name ': start the test again and press Y to use it.']; end
end
