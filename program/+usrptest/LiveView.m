classdef LiveView < handle
%LIVEVIEW The window that shows what the test is doing.
%   It is a web page in results/live. The page reads the file live.js about
%   once a second; this class rewrites that file whenever something changes.
    properties (SetAccess = private)
        page, data
    end
    methods
        function v = LiveView(folder)
            home = fullfile(char(folder), 'live');
            if ~isfolder(home)
                [ok, why] = mkdir(home); if ~ok, error('usrptest:live', 'Cannot create "%s": %s', home, why); end
            end
            v.page = fullfile(home, 'USRP_test.html'); v.data = fullfile(home, 'live.js');
            program = fileparts(fileparts(mfilename('fullpath'))); part = @(f) fileread(fullfile(program, f));
            text = strrep(part('live.html'), '/*STYLE*/', [part('report.css') part('live.css')]);
            write(v.page, strrep(text, '/*SCRIPT*/', part('livepage.js')));
        end

        function show(v, log)
            % replace the file in one go, so that the page never reads half of it
            write([v.data '.tmp'], ['update(' jsonencode(usrptest.LiveView.describe(log)) ');']);
            for attempt = 1:5                               % the browser may be reading it right now
                if movefile([v.data '.tmp'], v.data, 'f'), return; end
                pause(0.05);
            end
        end

        function open(v), usrptest.LiveView.openFile(v.page); end
    end

    methods (Static)
        function openFile(file)
            if ispc, winopen(file);
            elseif ismac, system(['open "' file '"']);
            else, system(['xdg-open "' file '" &']);
            end
        end

        function d = describe(log)
            % everything the page shows, as plain data
            names = {'Connection','Receive','Transmit','Signal strength','Bandwidth'};
            d = struct('virtual',strcmp(log.mode,'virtual'), 'phase',log.phase, 'headline',log.headline, 'detail',log.detail, ...
                'step',log.step, 'report',log.report, 'time',posixtime(datetime('now','TimeZone','UTC')), 'radios',[], 'latest',{{}}, 'hints',{{}});
            d.radios = struct('model',{},'serial',{},'where',{},'here',{},'verdict',{},'speed',{},'tests',{},'notes',{});
            for r = log.radios
                verdict = log.verdict(r.serial);
                if any(strcmp(log.testing, r.serial)), verdict = 'TESTING'; end
                tests = struct('name',names, 'status','');
                for i = 1:numel(names)
                    tests(i).status = usrptest.worst({log.entries(strcmp({log.entries.radio}, r.serial) & strcmp({log.entries.test}, names{i})).status});
                end
                notes = {};
                for e = log.entries(strcmp({log.entries.radio}, r.serial) & ismember({log.entries.status}, {'FAIL','WARN','SKIP'}))
                    notes{end+1} = strtrim([e.test channel(e) ': ' e.value '. ' e.note]); %#ok<AGROW>
                end
                speed = ''; if r.bestRate > 0, speed = sprintf('up to %g MS/s', r.bestRate/1e6); end
                d.radios(end+1) = struct('model',r.model, 'serial',r.shown, 'where',r.where, 'here',r.connected, ...
                    'verdict',verdict, 'speed',speed, 'tests',tests, 'notes',{notes});
            end
            % what to check on the computer, and for radios that were not found
            for e = log.entries(cellfun(@isempty, {log.entries.radio}) & ~cellfun(@isempty, {log.entries.note}))
                d.hints{end+1} = [regexprep(e.value, '\.$', '') '. ' e.note];
            end
            for e = log.entries(max(end-6,1):end)
                d.latest{end+1} = strtrim([e.radio ' ' lower(e.test) channel(e) ': ' e.value]);
            end
        end
    end
end

function t = channel(e), t = ''; if e.channel > 0, t = sprintf(', channel %d', e.channel); end, end
function write(file, text)
fid = fopen(file, 'w', 'n', 'UTF-8');
if fid < 0, error('usrptest:live', 'Cannot write "%s".', file); end
fwrite(fid, text, 'char'); fclose(fid);
end
