function files = writeReport(log, folder)
%WRITEREPORT One self-contained web page and one spreadsheet with all results.
%   files.html, files.csv and files.log say where they are. If the folder
%   cannot be written to, they go to the temporary folder instead. A spreadsheet
%   that is open in Excel is locked; the new one then gets another name.
virtual = strcmp(log.mode, 'virtual');
name = ['USRP_report_' char(log.started, 'yyyy-MM-dd_HHmmss')];
if virtual, name = ['VIRTUAL_' name]; end
folder = usrptest.resultsFolder(folder);
files.html = fullfile(folder, [name '.html']);
files.csv = fullfile(folder, [name '.csv']);
files.log = fullfile(folder, [name '_log.txt']);
writeLog(log, files.log);

here = fileparts(fileparts(mfilename('fullpath')));
title = sprintf('USRP test report: %s, %s', log.overall, char(log.started, 'yyyy-MM-dd'));
if virtual, title = ['VIRTUAL ' title]; end
h = {'<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">', ...
    ['<title>' esc(title) '</title><style>' fileread(fullfile(here,'report.css')) '</style></head><body><main>']};
if virtual
    h{end+1} = ['<div class="virtual">VIRTUAL TEST: all radios on this page are simulated.' ...
        '<span>No real radio was tested. Do not use this page as proof that real hardware works.</span></div>'];
end
h{end+1} = ['<h1>USRP test report</h1><p class="meta">' esc(strjoin(facts(log), ' · ')) '</p>' verdict(log)];
if ~isempty(log.radios), h{end+1} = ['<h2>Radios</h2><div class="card scroll">' radioTable(log) '</div>']; end
h{end+1} = attention(log);
if ~isempty(log.links), h{end+1} = linkMatrix(log); end
h{end+1} = radioCards(log);
h{end+1} = ['<h2>All results</h2><details class="card"><summary>' sprintf('%d results', numel(log.entries)) '</summary><div class="scroll">' allResults(log) '</div></details>'];
h{end+1} = notes(log);
h{end+1} = ['</main><script>' fileread(fullfile(here,'report.js')) '</script></body></html>'];
fid = fopen(files.html, 'w', 'n', 'UTF-8');
fwrite(fid, strjoin(h, newline), 'char'); fclose(fid);
for n = 2:9
    try writeSpreadsheet(log, files.csv); return; catch, files.csv = fullfile(folder, sprintf('%s_%d.csv', name, n)); end
end
files.csv = '';
end

% ---------------------------------------------------------------- sections
function f = facts(log)
f = {char(log.started, 'yyyy-MM-dd HH:mm')};
s = round(log.seconds);
if s >= 60, f{end+1} = sprintf('took %d min %d s', floor(s/60), mod(s,60)); elseif s > 0, f{end+1} = sprintf('took %d s', s); end
if ~isempty(log.computer.MATLAB), f{end+1} = ['MATLAB ' log.computer.MATLAB ' on ' log.computer.System]; end
if ~isempty(log.computer.Driver), f{end+1} = ['USRP driver ' log.computer.Driver]; end
if ~any(isnan(log.frequency)), f{end+1} = ['tone tests at ' strjoin(compose('%.0f', log.frequency/1e6), ' and ') ' MHz']; end
end

function t = verdict(log)
[cls, head, line] = log.summary();
t = ['<div class="card verdict ' cls '">' icon(cls) '<div><strong>' esc(head) '</strong><span class="meta">' line '</span></div></div>'];
end

function t = radioTable(log)
tests = usrptest.testNames(any([log.radios.txChannels] == 0));
t = ['<table><tr><th>Radio</th><th>Serial number</th>' sprintf('<th>%s</th>', tests{:}) '<th>Verdict</th></tr>'];
for r = log.radios
    t = [t '<tr><td class="nowrap">' esc(r.model) '</td><td class="serial">' esc(r.shown) '</td>']; %#ok<AGROW>
    for i = 1:numel(tests)
        e = log.entries(strcmp({log.entries.radio}, r.serial) & strcmp({log.entries.test}, tests{i}));
        s = usrptest.worst({e.status}); extra = '';
        if i == 1, extra = r.where; elseif strcmp(tests{i},'Bandwidth') && isfield(r,'bestRate') && r.bestRate > 0, extra = sprintf('up to %g MS/s', r.bestRate/1e6);
        elseif strcmp(s,'N/A'), extra = 'receive-only'; end
        t = [t '<td class="nowrap">' chip(s) '<div class="small">' esc(extra) '</div></td>']; %#ok<AGROW>
    end
    t = [t '<td class="nowrap">' chip(r.verdict) '</td></tr>']; %#ok<AGROW>
end
t = [t '</table>'];
end

function t = attention(log)
t = '';
for s = {'FAIL','WARN','SKIP','INFO'}
    for e = log.entries(strcmp({log.entries.status}, s{1}))
        if strcmp(s{1},'INFO') && isempty(e.note), continue; end     % measurements belong in the full list
        who = strtrim([e.radio ' ' channel(e)]); if isempty(who), who = e.test; else, who = [who ', ' lower(e.test)]; end %#ok<AGROW>
        t = [t '<div class="' s{1} '">' icon(s{1}) '<b>' esc(who) '</b>: ' esc(e.value)]; %#ok<AGROW>
        if ~isempty(e.note), t = [t '<p class="small">' esc(e.note) '</p>']; end %#ok<AGROW>
        t = [t '</div>']; %#ok<AGROW>
    end
end
if isempty(t), return; end
head = 'What needs attention'; if log.count('FAIL') + log.count('WARN') + log.count('SKIP') == 0, head = 'Good to know'; end
t = ['<h2>' head '</h2><div class="card list">' t '</div>'];
end

function t = linkMatrix(log)
L = log.links; ramp = {'#cce3fd','#9dc8f7','#6aabf1','#338ced','#2370cd','#0f4a96'};
rx = unique([L.rx]); head = '<tr><th></th>'; sub = '<tr><th></th>';
for k = rx
    ch = unique([L([L.rx] == k).rxCh]);
    head = [head sprintf('<th class="group" colspan="%d">%s</th>', numel(ch), esc(log.label(k)))]; %#ok<AGROW>
    for c = ch, sub = [sub sprintf('<th%s>ch %d</th>', gap(c, ch), c)]; end %#ok<AGROW>
end
t = ['<table class="matrix">' head '</tr>' sub '</tr>'];
for s = unique([[L.tx].' [L.txCh].'], 'rows').'
    t = [t '<tr><th class="row">' esc(log.label(s(1))) sprintf(' sends on ch %d</th>', s(2))]; %#ok<AGROW>
    for k = rx
        ch = unique([L([L.rx] == k).rxCh]);
        for c = ch
            l = L([L.tx] == s(1) & [L.txCh] == s(2) & [L.rx] == k & [L.rxCh] == c);
            if isempty(l), cell = '<span class="small">&ndash;</span>';
            elseif ~l(1).heard, cell = '<span class="none" title="not heard">&#10005;</span>';
            else
                i = min(max(floor(l(1).snr/10) + 1, 1), 6); ink = '#0b0b0b'; if i >= 5, ink = '#fff'; end
                cell = sprintf('<span style="background:%s;color:%s">%.0f</span>', ramp{i}, ink, l(1).snr);
            end
            t = [t '<td' gap(c, ch) '>' cell '</td>']; %#ok<AGROW>
        end
    end
    t = [t '</tr>']; %#ok<AGROW>
end
t = ['<h2>Who hears whom</h2><div class="card"><p class="small">How far the test tone stands above the noise in a 1 MHz channel, in dB. Higher is stronger. ' ...
    '&#10005; means not heard.</p><div class="scroll">' t '</table></div></div>'];
end

function a = gap(c, ch), a = ''; if c == ch(end), a = ' class="gap"'; end, end

function t = radioCards(log)
t = '';
for k = 1:numel(log.radios)
    r = log.radios(k); figs = '';
    if ~isempty(log.links)
        L = log.links([log.links.rx] == k & [log.links.heard]);
        L = L(~arrayfun(@(l) isempty(l.off), L));
        if any([L.tx] ~= k), L = L([L.tx] ~= k); end
        if ~isempty(L)
            [~, i] = max([L.snr]); l = L(i);
            figs = [figs toneChart(log, l)]; %#ok<AGROW>
        end
    end
    if ~isempty(log.air)
        s = log.air(strcmp({log.air.radio}, r.serial));
        if ~isempty(s), figs = [figs airChart(s(1))]; end %#ok<AGROW>
    end
    if ~isempty(log.combs)
        s = log.combs(strcmp({log.combs.radio}, r.serial));
        if ~isempty(s), figs = [figs combChart(s(1))]; end %#ok<AGROW>
    end
    if isempty(figs), continue; end
    t = [t '<div class="card radio"><header><h3>' esc(r.model) ' <span class="serial">' esc(r.serial) '</span></h3><span>' chip(r.verdict) '</span></header><div class="charts">' figs '</div></div>']; %#ok<AGROW>
end
if ~isempty(t), t = ['<h2>What each radio received</h2>' t]; end
end

function t = toneChart(log, l)
from = log.label(l.tx);
f = (-1024:4:1023)*1e6/2048/1e3;
cap = sprintf('<b>Test tone from %s, input %d</b><span class="legend"><span><i></i>transmitter on</span><span><i class="o"></i>transmitter off</span></span>', esc(from), l.rxCh);
t = chart(cap, f, {shrink(l.on,4), shrink(l.off,4)}, {'on','off'}, 'kHz', 0, [-400 -200 0 200 400], 'kHz from the centre frequency', 'test tone');
end

function t = combChart(s)
g = max(floor(numel(s.P)/640), 1);
f = (s.centre + s.freq(1:g:end))/1e6; lo = min(f); hi = max(f);
step = [1 2 5 10 20 50]; step = step(find((hi - lo)./step <= 6, 1)); ticks = ceil(lo/step)*step:step:hi;
cap = sprintf('<b>Wideband signal at %g MS/s</b><span class="small">32 tones spread over the band</span>', s.rate/1e6);
if s.byNoise, cap = sprintf('<b>Its own noise at %g MS/s</b><span class="small">Shows which part of the band the receiver passes</span>', s.rate/1e6); end
t = chart(cap, f, {shrink(s.P,g)}, {'received'}, 'MHz', 2, ticks, 'MHz');
end

function t = airChart(s)
% one column per frequency: how far the strongest input rises above the quietest frequencies
[f, band, names] = usrptest.publicBands(); y = round(max(max(s.over, [], 2), 0), 1).';
W = 480; H = 230; left = 44; right = 10; top = 8; bottom = 36; w = W - left - right; h = H - top - bottom;
hi = max(ceil((max(y) + 3)/10)*10, 20); slot = (1:numel(f)) + 2*(band - 1); step = w/(slot(end) + 1);
X = left + slot*step; Y = @(v) top + (hi - v)/hi*h; t = '';
for v = 0:10*ceil(hi/50):hi
    t = [t sprintf('<line class="gridline" x1="%d" x2="%d" y1="%.1f" y2="%.1f"/><text x="%d" y="%.1f" text-anchor="end">%d</text>', left, W-right, Y(v), Y(v), left-6, Y(v)+4, v)]; %#ok<AGROW>
end
for i = 1:numel(f), t = [t sprintf('<rect class="column" x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="1"/>', X(i)-0.4*step, Y(y(i)), 0.8*step, Y(0)-Y(y(i)))]; end %#ok<AGROW>
for b = 1:numel(names), t = [t sprintf('<text x="%.1f" y="%d" text-anchor="middle">%s</text>', mean(X(band == b)), H-bottom+16, strrep(names{b},' MHz',''))]; end %#ok<AGROW>
t = [t sprintf(['<line class="limit" x1="%d" x2="%d" y1="%.1f" y2="%.1f"/><line class="axis" x1="%d" x2="%d" y1="%d" y2="%d"/>' ...
    '<text x="%.0f" y="%d" text-anchor="middle">FM radio and mobile network bands (MHz)</text><line class="cross" y1="%d" y2="%d"/>'], ...
    left, W-right, Y(15), Y(15), left, W-right, H-bottom, H-bottom, left+w/2, H-3, top, H-bottom)];
data = jsonencode(struct('px',round(X,1), 'labels',{compose('%.1f MHz', f/1e6)}, 'total',W, 'yunit','dB', 'names',{{'above the noise'}}, 'y',{{y}}));
t = ['<figure><figcaption><b>Signals from the air</b><span class="small">Above the dashed line (15 dB) counts as a signal</span></figcaption>' ...
    '<svg class="chart" viewBox="0 0 ' sprintf('%d %d', W, H) '" tabindex="0" role="img" aria-label="Strength of public signals in dB above the noise" data-points="' esc(data) '">' t '</svg><div class="tip"></div></figure>'];
end

function p = shrink(P, g)
% strongest value of each group of g neighbours, in dB, so that no tone is lost
P = P(:); n = ceil(numel(P)/g); P(end+1:n*g) = P(end);
p = round(10*log10(max(max(reshape(P, g, n), [], 1), 1e-20)), 1);
end

function t = chart(caption, x, y, names, unit, digits, ticks, axisName, peakName)
W = 480; H = 230; left = 44; right = 10; top = 8; bottom = 36; w = W - left - right; h = H - top - bottom;
all = [y{:}]; hi = ceil((max(all) + 3)/10)*10; lo = floor((min(all) - 1)/10)*10; jump = 20; if hi - lo <= 50, jump = 10; end
X = @(v) left + (v - x(1))/(x(end) - x(1))*w; Y = @(v) top + (hi - v)/(hi - lo)*h;
t = '';
for v = ceil(lo/jump)*jump:jump:hi
    t = [t sprintf('<line class="gridline" x1="%d" x2="%d" y1="%.1f" y2="%.1f"/><text x="%d" y="%.1f" text-anchor="end">%d</text>', left, W-right, Y(v), Y(v), left-6, Y(v)+4, v)]; %#ok<AGROW>
end
for v = ticks, t = [t sprintf('<text x="%.1f" y="%d" text-anchor="middle">%g</text>', X(v), H-bottom+16, v)]; end %#ok<AGROW>
t = [t sprintf('<line class="axis" x1="%d" x2="%d" y1="%d" y2="%d"/><text x="%.0f" y="%d" text-anchor="middle">%s</text>', left, W-right, H-bottom, H-bottom, left+w/2, H-3, axisName)];
cls = {'on','off'};
for i = 1:numel(y)                                   % "off" goes on top: what stays blue is there only while transmitting
    n = numel(y{i}); p = [linspace(left, W-right, n); Y(y{i})];
    t = [t '<path class="' cls{i} '" d="M' strtrim(sprintf('%.1f %.1f ', p)) '"/>']; %#ok<AGROW>
end
if nargin > 8                                        % name the strongest peak that the second line does not have
    [~, i] = max(y{1} - y{2}); t = [t sprintf('<text x="%.1f" y="%.1f">%s</text>', X(x(i))+7, max(Y(y{1}(i))+10, top+10), peakName)];
end
t = [t sprintf('<line class="cross" y1="%d" y2="%d"/>', top, H-bottom)];
data = jsonencode(struct('x0',x(1),'x1',x(end),'left',left,'width',w,'total',W,'unit',unit,'digits',digits,'names',{names},'y',{y}));
t = ['<figure><figcaption>' caption '</figcaption><svg class="chart" viewBox="0 0 ' sprintf('%d %d', W, H) '" tabindex="0" role="img" aria-label="Received power in dBFS over ' ...
    esc(axisName) '" data-points="' esc(data) '">' t '</svg><div class="tip"></div></figure>'];
end

function t = allResults(log)
t = '<table><tr><th>Radio</th><th>Test</th><th>Result</th><th>Measured</th><th>Note</th></tr>';
for e = log.entries
    t = [t '<tr><td class="serial">' esc(e.radio) '</td><td>' esc(strtrim([e.test ' ' channel(e)])) '</td><td class="nowrap">' chip(e.status) '</td><td>' esc(e.value) '</td><td class="small">' esc(e.note) '</td></tr>']; %#ok<AGROW>
end
t = [t '</table>'];
end

function t = notes(log)
t = ['<h2>How to read this</h2><div class="card small"><p>A signal counts as received only if it is there while the transmitter is on and gone when it is off.</p>' ...
    '<p>A radio that no other radio sends to is checked with public signals from the air: FM radio and mobile networks. Its own noise then shows the bandwidth.</p>' ...
    '<p>Levels are in dBFS: 0 is the strongest signal the receiver can represent. They compare channels and radios with each other. They are not calibrated power in dBm.</p>'];
if ~isempty(log.radios) && any([log.radios.txChannels] == 0)
    t = [t '<p>The USRP-2955 has receivers only, so there is nothing to test for transmitting.</p>' ...
        '<p>Direction finding compares the phase of the four inputs of a 2955. The test receives on all of them at 1 MS/s, checks that no data gets lost, and, with a B210 as the transmitter, that the phase between the inputs holds still. It does not measure an angle.</p>'];
end
t = [t '<p>The highest sample rate is measured on one channel in bursts of a tenth of a second. It depends on the radio and also on the cable, the USB port or network adapter, and the computer. A program that processes the data as it arrives may reach less.</p></div>'];
end

% ---------------------------------------------------------------- helpers
function writeSpreadsheet(log, file)
e = log.entries; model = repmat({''}, numel(e), 1);
for r = log.radios, model(strcmp({e.radio}, r.serial)) = {r.model}; end
T = table(repmat({log.mode}, numel(e), 1), {e.radio}.', model, {e.test}.', [e.channel].', {e.status}.', {e.value}.', {e.note}.', ...
    'VariableNames', {'Mode','Radio','Model','Test','Channel','Status','Measured','Note'});
writetable(T, file, 'QuoteStrings','all', 'Encoding','UTF-8');
end

function writeLog(log, file)
% everything somebody else needs to find out what went wrong
fid = fopen(file, 'w', 'n', 'UTF-8');
fprintf(fid, 'USRP test log, %s radios, %s, result %s\n%s\n\n', log.mode, char(log.started), log.overall, strjoin(facts(log), ', '));
for e = log.entries
    fprintf(fid, '[%s] %s | %s %s | %s | %s\n', e.status, e.radio, e.test, channel(e), e.value, e.note);
end
fprintf(fid, '\n%s\n', strjoin(log.details, newline));
fclose(fid);
end

function t = channel(e), t = ''; if e.channel > 0, t = sprintf('channel %d', e.channel); end, end
function t = chip(s)
word = struct('PASS','Pass','FAIL','Fail','WARN','Check','SKIP','Not tested','INCOMPLETE','Incomplete','INFO','Info','NA','n/a','NONE','&ndash;');
key = strrep(s,'/',''); if isempty(key), key = 'NONE'; end
t = word.(key); if any(strcmp(key, {'NA','INFO','NONE'})), return; end
t = ['<span class="chip ' key '">' icon(key) t '</span>'];
end
function t = icon(s)
mark = struct('PASS','&#10003;','FAIL','&#10005;','WARN','!','SKIP','?','INCOMPLETE','?','INFO','i');
t = ['<span class="icon" aria-hidden="true">' mark.(s) '</span>'];
end
function t = esc(t)
t = strrep(strrep(strrep(strrep(char(t), '&','&amp;'), '<','&lt;'), '>','&gt;'), '"','&quot;');
end
