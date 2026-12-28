function yes = answersPing(address)
%ANSWERSPING Does something answer at this address? TTL is the same in every language.
[~, t] = system(['ping -n 1 -w 1000 ' address]); yes = contains(t, 'TTL=');
end
