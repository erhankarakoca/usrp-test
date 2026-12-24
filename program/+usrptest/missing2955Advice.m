function t = missing2955Advice(adapters)
%MISSING2955ADVICE What to check when a connected USRP-2955 is not found.
t = 'That is fine if none is connected. Otherwise ';
if ~isempty(adapters) && ~any(~cellfun(@isempty, regexp({adapters.ip}, '^192\.168\.(10|30|40)\.', 'once')))
    t = [t 'no network adapter of this computer has a matching address. Give the adapter that goes to the radio the fixed address ' ...
        '192.168.10.1 (1 Gigabit) or 192.168.40.1 (10 Gigabit), mask 255.255.255.0.'];
else
    t = [t 'check its power and network cable, allow MATLAB in the Windows firewall, switch off any VPN, ' ...
        'and set the radio up once with the Radio Setup wizard (type radioSetupWizard in MATLAB). ' ...
        'A 2955 that was only used with LabVIEW may first need the conversion described in README.txt.'];
end
end
