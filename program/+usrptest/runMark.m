function isCurrent = runMark(folder)
%RUNMARK Sign for "this is the newest test". An older one that still waits in
%   the background, after its window was closed, notices it and ends itself.
%   isCurrent() is true until a newer test starts in the same folder.
file = fullfile(folder, 'running.txt');
s = RandStream('twister', 'Seed','shuffle');           % does not disturb other random numbers
id = [char(datetime('now'), 'yyyy-MM-dd HH:mm:ss.SSS') ' ' char(randi(s, [97 122], 1, 8))];
fid = fopen(file, 'w'); if fid > 0, fprintf(fid, '%s', id); fclose(fid); end
isCurrent = @() same(file, id);
end

function yes = same(file, id)
% when in doubt go on: the file may be gone or busy for a moment
try now = fileread(file); yes = isempty(now) || strcmp(now, id); catch, yes = true; end
end
