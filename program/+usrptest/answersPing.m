function yes = answersPing(address, mode)
%ANSWERSPING Does something answer at this address? TTL is the same in every language.
if nargin > 1 && strcmp(mode, 'virtual'), yes = ~isempty(VirtualBench.current.lookUp(address, '')); return; end
[~, t] = system(['ping -n 1 -w 1000 ' address]); yes = contains(t, 'TTL=');
end
