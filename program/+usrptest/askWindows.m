function t = askWindows(command)
%ASKWINDOWS What a PowerShell command says, one line per answer; '' if it fails.
%   The answer travels as numbers. On the way from PowerShell to MATLAB, Windows
%   replaces letters it does not know, such as those in Turkish adapter names.
try
    [bad, t] = system(['powershell -NoProfile -NonInteractive -Command "$t = @(' command ') -join [char]10; ' ...
        '[BitConverter]::ToString([Text.Encoding]::UTF8.GetBytes($t))"']);
    if bad, t = ''; else, t = native2unicode(uint8(sscanf(strrep(t, '-', ' '), '%x')).', 'UTF-8'); end
catch
    t = '';
end
end
