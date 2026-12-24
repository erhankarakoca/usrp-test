function t = missing2955Advice(adapters)
%MISSING2955ADVICE What to check when a connected USRP-2955 is not found.
%   The search leaves out a radio that another program is using.
t = 'That is fine if none is connected. Otherwise ';
if ~isempty(adapters) && ~any(~cellfun(@isempty, regexp({adapters.ip}, '^192\.168\.(10|30|40)\.', 'once')))
    t = [t 'no network adapter of this computer has a matching address. Give the adapter that goes to the radio the fixed address ' ...
        '192.168.10.1 (1 Gigabit) or 192.168.40.1 (10 Gigabit), mask 255.255.255.0.'];
else
    t = [t 'check its power and network cable, close other MATLAB windows, GNU Radio and LabVIEW (another program may be using it), ' ...
        'allow MATLAB in the Windows firewall and switch off any VPN. ' ...
        'A 2955 that never worked with MATLAB, for example because it was only used with LabVIEW, needs the preparation in README.txt.'];
end
end
