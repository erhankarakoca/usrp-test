function yes = stillConnected(log, r, here)
%STILLCONNECTED Is a radio that the search no longer finds connected all the same?
%   The search leaves out a radio that another program is using. here lists the
%   radios that answer: all 2955s share one address, so it may be another one now.
yes = false;
if strcmp(log.mode, 'virtual')
    q = VirtualBench.current.Radios; yes = any(strcmp({q.Serial}, r.serial) & [q.Plugged] & [q.Elsewhere]);
elseif isempty(r.address)
    yes = contains(usrptest.usbDevices, ['\' r.serial '|'], 'IgnoreCase', true);
elseif ~any(strcmp({here.IPAddress}, r.address))
    yes = usrptest.answersPing(r.address);
end
end
