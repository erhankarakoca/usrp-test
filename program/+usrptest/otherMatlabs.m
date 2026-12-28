function ids = otherMatlabs(mode)
%OTHERMATLABS The process numbers of all MATLAB programs that this one did not start.
%   Empty on other systems, for simulated radios, or when Windows does not answer.
ids = []; if ~ispc || strcmp(mode, 'virtual'), return; end
ids = sscanf(usrptest.askWindows(sprintf(['Get-CimInstance Win32_Process -Filter ''Name=''''MATLAB.exe'''''' | ' ...
    'Where-Object { $_.ParentProcessId -ne %d } | ForEach-Object { $_.ProcessId }'], feature('getpid'))), '%d').';
end
