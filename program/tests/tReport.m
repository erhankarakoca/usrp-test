classdef tReport < matlab.unittest.TestCase
    % The report is the proof people keep, so it must not mislead.
    properties, folder, end
    methods (TestClassSetup)
        function onPath(tc)
            program = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(program));
        end
    end
    methods (TestMethodSetup)
        function newFolder(tc), tc.folder = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; end
    end
    methods
        function log = sample(~, mode)
            log = usrptest.Results(mode); f = 1:3; %#ok<NASGU>
            log.radios = struct('serial',{'31AB001','30AD2D5'},'model',{'USRP-2955','USRP B210'},'address',{'192.168.10.2',''}, ...
                'usb',{0,3},'where',{'192.168.10.2','USB 3'},'shown',{'31AB001','30AD2D5'},'connected',{true,true},'bandwidth',{0,0},'verdict',{'PASS','FAIL'},'bestRate',{25e6,10e6},'rxChannels',{4,2},'txChannels',{0,2},'usable',{true,true});
            log.links = struct('tx',{2,2},'txCh',{1,2},'rx',{1,1},'rxCh',{1,1},'snr',{41.3,-7},'heard',{true,false},'level',{-40,-90}, ...
                'on',{abs(randn(2048,1)),abs(randn(2048,1))},'off',{abs(randn(2048,1)),abs(randn(2048,1))});
            evalc('log.add(''31AB001'',''Receive'',1,''PASS'',''hears 30AD2D5'')');
            evalc('log.add(''30AD2D5'',''Transmit'',2,''FAIL'',''nobody hears it'',''driver said <b>a & b</b>, "stop"'')');
        end
        function [html, files] = write(tc, log)
            files = usrptest.writeReport(log, tc.folder); html = fileread(files.html);
        end
        function text = visible(~, html)
            text = regexprep(html, '<(style|script)[^>]*>.*?</\1>', ' ');
            text = regexprep(regexprep(text, '<[^>]*>', ' '), '\s+', ' ');
        end
    end
    methods (Test)
        function virtualReportCannotPassForARealOne(tc)
            [html, files] = tc.write(tc.sample('virtual'));
            [~, name] = fileparts(files.html);
            tc.verifyTrue(startsWith(name, 'VIRTUAL'));
            tc.verifySubstring(regexp(html,'<title>.*?</title>','match','once'), 'VIRTUAL');
            tc.verifySubstring(tc.visible(html), 'No real radio was tested');
            tc.verifySubstring(fileread(files.csv), 'virtual');
        end
        function realReportIsNotMarkedVirtual(tc)
            [html, files] = tc.write(tc.sample('real'));
            [~, name] = fileparts(files.html);
            tc.verifyFalse(contains([name tc.visible(html)], 'virtual', 'IgnoreCase', true));
        end
        function everySerialNumberAndProblemIsShown(tc)
            text = tc.visible(tc.write(tc.sample('real')));
            for want = {'31AB001','30AD2D5','192.168.10.2','nobody hears it'}, tc.verifySubstring(text, want{1}); end
        end
        function virtualPassDoesNotClaimThatThisComputerWorks(tc)
            log = tc.sample('virtual'); log.entries(2) = []; log.radios(2).verdict = 'PASS';
            text = tc.visible(tc.write(log));
            tc.verifySubstring(text, 'simulated radios pass');
            tc.verifyFalse(contains(text, 'with this computer'));
        end
        function passWithAWarningSaysSoInTheHeadline(tc)
            log = tc.sample('real'); log.entries(2).status = 'WARN'; log.radios(2).verdict = 'WARN';
            tc.verifySubstring(tc.visible(tc.write(log)), 'Passed with 1 warning');
        end
        function radiosAreNamedByModelAndSerialNumber(tc)
            text = tc.visible(tc.write(tc.sample('real')));
            tc.verifySubstring(text, 'B210 30AD2D5 sends on ch 1');
        end
        function spreadsheetThatIsOpenElsewhereDoesNotStopTheReport(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; log = usrptest.Results('real');
            first = usrptest.writeReport(log, out); fileattrib(first.csv, '-w'); tc.addTeardown(@() fileattrib(first.csv, '+w'));
            evalc('log.add(''30AD2D5'',''Receive'',1,''PASS'',''measured later'')');
            second = usrptest.writeReport(log, out);
            tc.verifySubstring(fileread(second.html), 'measured later'); tc.verifySubstring(fileread(second.log), 'measured later');
            tc.verifyNotEqual(second.csv, first.csv); tc.verifySubstring(fileread(second.csv), 'measured later');
        end
        function messagesFromTheDriverCannotBreakThePage(tc)
            html = tc.write(tc.sample('real'));
            tc.verifyFalse(contains(html, '<b>a & b</b>'));
            tc.verifySubstring(html, '&lt;b&gt;a &amp; b&lt;/b&gt;');
        end
        function radioWithoutMeasurementsNeverPasses(tc)
            log = usrptest.Results('real');
            evalc('log.add(''A1'',''Connection'',0,''PASS'',''found'')');
            tc.verifyEqual(log.verdict('A1'), 'INCOMPLETE');
            evalc('log.add(''A1'',''Receive'',1,''PASS'',''x''); log.add(''A1'',''Bandwidth'',0,''PASS'',''x'')');
            tc.verifyEqual(log.verdict('A1'), 'PASS');
        end
        function spreadsheetHoldsEveryResult(tc)
            [~, files] = tc.write(tc.sample('real'));
            t = readtable(files.csv, 'TextType','char', 'Delimiter',',');
            tc.verifyEqual(t.Status, {'PASS';'FAIL'});
            tc.verifyEqual(t.Note{2}, 'driver said <b>a & b</b>, "stop"');
        end
        function logFileKeepsTheFullErrorForDiagnosis(tc)
            log = tc.sample('real');
            try error('abc:def', 'driver exploded'); catch e, log.keep('while receiving', e); end
            log.keep('probe of 31AB001', 'FPGA Version: 39.2');
            [~, files] = tc.write(log); text = fileread(files.log);
            for want = {'driver exploded','tReport/logFileKeeps','FPGA Version: 39.2','nobody hears it'}
                tc.verifySubstring(text, want{1});
            end
        end
        function reportIsWrittenEvenWhenNothingWasFound(tc)
            log = usrptest.Results('real'); evalc('log.add('''',''Connection'',0,''FAIL'',''No USRP was found'')');
            tc.verifySubstring(tc.visible(tc.write(log)), 'No USRP was found');
        end
        function readOnlyFolderFallsBackToAnother(tc)
            locked = fullfile(tc.folder,'blocked'); fid = fopen(locked,'w'); fclose(fid);   % a file where a folder is wanted
            files = usrptest.writeReport(tc.sample('real'), fullfile(locked,'results'));
            tc.addTeardown(@() delete(files.html, files.csv, files.log));
            tc.verifyTrue(isfile(files.html));
        end
    end
end
