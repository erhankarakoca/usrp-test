function why = samePlace(log, r, release)
%SAMEPLACE Is it still the same 2955, with the same image, that answers at this address?
%   All 2955s share one address, so the cable may have moved since the radio
%   was read. why is '' if the radio may be opened.
now = usrptest.describeRadio(struct('Platform',r.platform,'IPAddress',r.address,'SerialNum','','Status',''), usrptest.readRadio(log, r.address));
if ~isempty(now.ownSerial) && ~strcmp(now.ownSerial, r.serial)
    why = sprintf('another radio (%s) answers at the same address', now.ownSerial);
elseif ~isempty(usrptest.keepClosed(now, release)), why = 'its FPGA image could not be confirmed before the test';
else, why = '';
end
end
