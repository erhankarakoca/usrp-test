function f = windowsFacts(mode)
%WINDOWSFACTS What Windows knows about network adapters, USRPs on USB and the address of the 2955.
%   Only used to give better advice; empty on other systems, for simulated
%   radios, or when Windows does not answer.
f = struct('adapters', usrptest.parseAdapters(''), 'usb', '', 'answers2955', false);
if ~ispc || nargin > 0 && strcmp(mode, 'virtual'), return; end
f.adapters = usrptest.parseAdapters(usrptest.askWindows(['Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { $i = $_.InterfaceIndex; ' ...
    '$m = (Get-NetIPInterface -AddressFamily IPv4 -InterfaceIndex $i).NlMtu; ' ...
    '$s = (Get-NetAdapter -InterfaceIndex $i -ErrorAction SilentlyContinue).LinkSpeed; ' ...
    '''{0}|{1}|{2}|{3}'' -f $_.IPAddress, $m, $s, $_.InterfaceAlias }']));
f.usb = usrptest.usbDevices; f.answers2955 = usrptest.answersPing('192.168.10.2');
end
