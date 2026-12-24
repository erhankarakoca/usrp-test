function f = windowsFacts(mode)
%WINDOWSFACTS What Windows knows about network adapters, USRPs on USB and the address of the 2955.
%   Only used to give better advice; empty on other systems, for simulated
%   radios, or when Windows does not answer.
f = struct('adapters', usrptest.parseAdapters(''), 'usb', '', 'answers2955', false);
if ~ispc || nargin > 0 && strcmp(mode, 'virtual'), return; end
f.adapters = usrptest.parseAdapters(ask(['Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { $i = $_.InterfaceIndex; ' ...
    '$m = (Get-NetIPInterface -AddressFamily IPv4 -InterfaceIndex $i).NlMtu; ' ...
    '$s = (Get-NetAdapter -InterfaceIndex $i -ErrorAction SilentlyContinue).LinkSpeed; ' ...
    '''{0}|{1}|{2}|{3}'' -f $_.IPAddress, $m, $s, $_.InterfaceAlias }']));
% 2500 is the USB vendor number of Ettus Research, 3923 the one of NI
f.usb = ask(['Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -match ''VID_2500|VID_3923'' } | ' ...
    'ForEach-Object { ''{0}|{1}|{2}'' -f $_.InstanceId, $_.Status, $_.FriendlyName }']);
[~, t] = system('ping -n 1 -w 1000 192.168.10.2'); f.answers2955 = contains(t, 'TTL=');      % the same in every language
end

function t = ask(command)
% The answer travels as numbers. On the way from PowerShell to MATLAB, Windows
% replaces letters it does not know, such as those in Turkish adapter names.
try
    [bad, t] = system(['powershell -NoProfile -NonInteractive -Command "$t = @(' command ') -join [char]10; ' ...
        '[BitConverter]::ToString([Text.Encoding]::UTF8.GetBytes($t))"']);
    if bad, t = ''; else, t = native2unicode(uint8(sscanf(strrep(t, '-', ' '), '%x')).', 'UTF-8'); end
catch
    t = '';
end
end
