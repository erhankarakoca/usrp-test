function names = testNames(is2955)
%TESTNAMES The columns of the results, in the order in which they are shown.
names = {'Connection','Receive','Transmit','Signal strength','Direction finding','Bandwidth'};
if nargin > 0 && ~is2955, names(5) = []; end         % a B210 does no direction finding
end
