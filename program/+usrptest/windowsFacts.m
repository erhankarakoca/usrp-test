function f = windowsFacts()
%WINDOWSFACTS What Windows knows about network adapters and USRPs on USB.
%   Only used to give better advice; empty on other systems or when it fails.
f = struct('adapters', usrptest.parseAdapters(''), 'usb', '');
if ~ispc, return; end
f.adapters = usrptest.parseAdapters(ask(['Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { $i = $_.InterfaceIndex; ' ...
    '$m = (Get-NetIPInterface -AddressFamily IPv4 -InterfaceIndex $i).NlMtu; ' ...
    '$s = (Get-NetAdapter -InterfaceIndex $i -ErrorAction SilentlyContinue).LinkSpeed; ' ...
    '''{0}|{1}|{2}|{3}'' -f $_.IPAddress, $m, $s, $_.InterfaceAlias }']));
% 2500 is the USB vendor number of Ettus Research, 3923 the one of NI
f.usb = ask(['Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -match ''VID_2500|VID_3923'' } | ' ...
    'ForEach-Object { ''{0}|{1}|{2}'' -f $_.InstanceId, $_.Status, $_.FriendlyName }']);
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
