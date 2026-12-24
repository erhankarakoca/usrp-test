function u = uniqueRadios(found)
%UNIQUERADIOS One entry per radio, however often it was found.
%   Key identifies a radio: its serial number, or its address when the driver
%   cannot read the serial number, for example because the firmware is too old.
%   findsdru lists a radio once per Ethernet link, all with the same serial.
%   Two radios cannot share one address, so the newest answer counts.
u = struct('Platform',{},'IPAddress',{},'SerialNum',{},'Key',{},'Status',{},'OtherAddresses',{});
for k = 1:numel(found)
    f = found(k); address = char(f.IPAddress); serial = char(f.SerialNum);
    key = serial; if isempty(key), key = address; end
    if isempty(key) || startsWith(char(f.Platform), 'Octoclock'), continue; end
    one = struct('Platform',char(f.Platform), 'IPAddress',address, 'SerialNum',serial, 'Key',key, 'Status',char(f.Status), 'OtherAddresses',{{}});
    same = find(strcmp({u.Key}, key) & ~isempty(serial), 1);
    if ~isempty(same)
        if ~any(strcmp(address, [{u(same).IPAddress} u(same).OtherAddresses])), u(same).OtherAddresses{end+1} = address; end
        continue
    end
    at = []; if ~isempty(address), at = find(strcmp({u.IPAddress}, address), 1); end
    if isempty(at), u(end+1) = one; %#ok<AGROW>
    elseif ~isempty(serial), u(at) = one;               % known better now, or another radio took the address
    end
end
end
