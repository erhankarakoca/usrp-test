function folder = resultsFolder(folder)
%RESULTSFOLDER A folder that can be written to: the wanted one, or else the temporary folder.
for f = {char(folder), fullfile(tempdir, 'USRP_results')}
    folder = f{1}; [~, ~] = mkdir(folder); probe = fullfile(folder, 'write_test.tmp');
    fid = fopen(probe, 'w');
    if fid > 0, fclose(fid); delete(probe); return; end
end
error('usrptest:folder', 'The report could not be saved in "%s".', folder);
end
