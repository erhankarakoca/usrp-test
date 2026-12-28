classdef Results < handle
%RESULTS Collects every result, prints it as it arrives and works out verdicts.
%   PASS  works                     FAIL  does not work
%   WARN  works, but look at it     SKIP  could not be tested
%   INFO  a measurement only        N/A   does not apply to this radio
    properties
        mode                                   % 'real' or 'virtual'
        started = datetime('now')
        seconds = 0
        computer = struct('MATLAB','','Driver','','System','')
        entries = struct('radio',{},'test',{},'channel',{},'status',{},'value',{},'note',{})
        radios = struct([])                    % what was found, one element per radio
        combs = struct([])                     % wideband spectra
        air = struct([])                       % public signals heard by single radios
        links = struct([])                     % every transmitter-receiver pair
        frequency = NaN
        phase = 'search'                       % search, test, wait, done or stopped
        headline = 'Starting', detail = '', step = 0
        testing = {}                           % serial numbers of the radios being tested right now
        report = ''                            % file name of the newest report
        halt = ''                              % why no further radio may be connected
        address2955 = '192.168.10.2'           % where a 2955 is searched for
        live = []                              % the live window, or empty
        details = {}                           % raw driver texts and full errors, for the log file
    end
    methods
        function obj = Results(mode), obj.mode = char(mode); end

        function changed(obj)
            if isempty(obj.live), return; end
            try obj.live.show(obj); catch, end     % the test matters more than its display
        end
        function heading(obj, text, step), fprintf('\n%s\n', text); if nargin > 2, obj.step = step; end, obj.changed(); end
        function say(obj, text), fprintf('  %s ...\n', text); obj.detail = text; obj.changed(); end
        function state(obj, phase, headline, detail), obj.phase = phase; obj.headline = headline; obj.detail = detail; obj.changed(); end

        function forget(obj, serial)
            % a radio is tested again: its old results go
            k = find(strcmp({obj.radios.serial}, serial));
            obj.entries(strcmp({obj.entries.radio}, serial)) = [];
            if ~isempty(obj.links), obj.links(ismember([obj.links.tx], k) | ismember([obj.links.rx], k)) = []; end
            if ~isempty(obj.combs), obj.combs(strcmp({obj.combs.radio}, serial)) = []; end
            if ~isempty(obj.air), obj.air(strcmp({obj.air.radio}, serial)) = []; end
        end
        function forgetTest(obj, test), obj.entries(strcmp({obj.entries.test}, test)) = []; end
        function yes = unproven(obj, serial, test)
            yes = any(strcmp({obj.entries.radio}, serial) & strcmp({obj.entries.test}, test) & strcmp({obj.entries.value}, 'the antennas are not proven'));
        end

        function [cls, head, line] = summary(obj)
            % the result in one sentence, for the report and the live window
            n = numel(obj.radios); warned = obj.count('WARN'); bad = 0; good = 0;
            if n > 0, bad = nnz(strcmp({obj.radios.verdict},'FAIL')); good = nnz(ismember({obj.radios.verdict},{'PASS','WARN'})); end
            cls = 'FAIL';
            switch obj.overall
                case 'PASS'
                    cls = 'PASS'; head = sprintf('Passed: %s with this computer and MATLAB', plural(n,'the radio works','all %d radios work'));
                    if warned > 0, cls = 'WARN'; head = sprintf('Passed with %s: see what needs attention below', plural(warned,'1 warning','%d warnings')); end
                case 'INCOMPLETE', cls = 'SKIP'; head = 'Incomplete: nothing failed, but not everything could be tested';
                otherwise
                    if n == 0, head = 'Failed: no radio could be tested';
                    elseif bad == 0, head = 'Failed: see below';
                    else, head = sprintf('Failed: %d of %d radios %s a problem', bad, n, plural(bad,'has','have')); end
            end
            if strcmp(obj.mode, 'virtual')
                if strcmp(cls,'PASS'), head = ['Passed: ' plural(n,'the simulated radio passes','all %d simulated radios pass')]; end
                head = ['Virtual run ' lower(head(1)) head(2:end)];
            end
            line = sprintf('%d checks passed, %d failed, %s, %d not tested', obj.count('PASS'), obj.count('FAIL'), plural(warned,'1 warning','%d warnings'), obj.count('SKIP'));
            if strcmp(cls,'FAIL') && good > 0, line = sprintf('%d of %d radios passed. %s', good, n, line); end
        end

        function t = label(obj, k, radios)
            % model and serial number, the way people talk about a radio
            if nargin < 3, radios = obj.radios; end
            t = [regexprep(radios(k).model, '^USRP[ -]', '') ' ' radios(k).serial];        % the address, if the serial is not readable
        end

        function keepComb(obj, s), obj.combs = replace(obj.combs, s); end
        function keepAir(obj, s), obj.air = replace(obj.air, s); end

        function add(obj, radio, test, channel, status, value, note)
            if nargin < 7, note = ''; end
            obj.entries(end+1) = struct('radio',radio,'test',test,'channel',channel,'status',status,'value',value,'note',note);
            label = struct('PASS',' OK ','FAIL','FAIL','WARN','WARN','SKIP','SKIP','INFO','INFO','NA','N/A ');
            what = test; if channel > 0, what = sprintf('%s, channel %d', test, channel); end
            fprintf('  [%s] %-11s %-27s %s\n', label.(strrep(status,'/','')), radio, what, value);
            if ~isempty(note), fprintf('         %-11s -> %s\n', '', note); end
            obj.changed();
        end

        function keep(obj, title, what)
            % remember something for the log file: a text or an error with its full stack
            if isa(what, 'MException'), what = getReport(what, 'extended', 'hyperlinks', 'off'); end
            obj.details{end+1} = sprintf('--- %s\n%s\n', title, char(what));
        end

        function keepNew(obj, title, what)
            % the same, but only if it is not the same text again: the search repeats while waiting
            text = sprintf('--- %s\n%s\n', title, char(what));
            if ~any(strcmp(obj.details, text)), obj.details{end+1} = text; end
        end

        function yes = has(obj, serial, test, status, channel)
            e = obj.entries(strcmp({obj.entries.radio}, serial) & strcmp({obj.entries.test}, test) & strcmp({obj.entries.status}, status));
            yes = ~isempty(e) && (nargin < 5 || any([e.channel] == channel));
        end

        function v = verdict(obj, serial)
            v = usrptest.worst({obj.entries(strcmp({obj.entries.radio}, serial)).status});
            if any(strcmp(v, {'SKIP'})), v = 'INCOMPLETE'; end
            if any(strcmp(v, {'INFO','N/A',''})), v = 'INCOMPLETE'; end      % nothing was actually proven
            done = {obj.entries(strcmp({obj.entries.radio}, serial)).test};     % being found is not enough to pass
            if ~strcmp(v,'FAIL') && ~all(ismember({'Receive','Bandwidth'}, done)), v = 'INCOMPLETE'; end
        end

        function v = overall(obj)
            w = usrptest.worst({obj.entries.status});
            if strcmp(w,'FAIL') || isempty(obj.radios), v = 'FAIL';
            elseif strcmp(w,'SKIP'), v = 'INCOMPLETE';
            else, v = 'PASS';
            end
        end

        function n = count(obj, status), n = nnz(strcmp({obj.entries.status}, status)); end
    end
end

function t = plural(n, one, many)
if n == 1, t = one; elseif contains(many,'%d'), t = sprintf(many, n); else, t = many; end
end

function list = replace(list, s)
% one entry per radio, the newest counts
if isempty(list), list = s; return; end
list(strcmp({list.radio}, s.radio)) = [];
list(end+1) = s;
end
