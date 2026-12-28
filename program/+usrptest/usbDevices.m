function t = usbDevices
%USBDEVICES The USRPs that Windows sees on USB, one per line: InstanceId|Status|FriendlyName.
%   2500 is the USB vendor number of Ettus Research, 3923 the one of NI. The
%   InstanceId of a B210 ends with its serial number.
t = usrptest.askWindows(['Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -match ''VID_2500|VID_3923'' } | ' ...
    'ForEach-Object { ''{0}|{1}|{2}'' -f $_.InstanceId, $_.Status, $_.FriendlyName }']);
end
