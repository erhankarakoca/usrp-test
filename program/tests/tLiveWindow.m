classdef tLiveWindow < BenchTest
    % What the person at the bench sees while the test runs.
    methods
        function [r, live] = watch(tc, scenario, wait)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; live = Recorder;
            s = usrp_test_settings; s.waitForNext = wait; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario=scenario, Folder=out, Show=false, Settings=s, Live=live)');
        end
    end
    methods (Test)
        function serialNumbersAppearBeforeTheFirstMeasurement(tc)
            [~, live] = tc.watch('typical', 0);
            d = live.shown{find(cellfun(@(q) numel(q.radios) == 2, live.shown), 1)};
            tc.verifyEqual({d.radios.serial}, {tc.B1, tc.R1});
            tc.verifyEqual({d.radios.model}, {'USRP B210','USRP-2955'});
            tc.verifyEqual({d.radios.where}, {'USB 3','192.168.10.2'});
            tc.verifyEqual({d.radios.verdict}, {'TESTING','TESTING'});
            tc.verifyFalse(any(strcmp({d.radios(2).tests.name}, 'Receive') & ~strcmp({d.radios(2).tests.status}, '')));
        end
        function personIsToldToMoveTheCable(tc)
            [r, live] = tc.watch('typical', 0.03);
            d = live.first('wait');
            tc.verifySubstring(d.detail, 'cable');
            tc.verifyEqual(live.radio(d, tc.R1).verdict, 'PASS');
            tc.verifyNotEmpty(d.report);                                     % the report is there already
            again = live.shown{find(cellfun(@(q) numel(q.radios) == 3, live.shown), 1)};
            tc.verifyEqual(live.radio(again, tc.R2).verdict, 'TESTING');
            tc.verifyEqual(live.radio(again, tc.R1).verdict, 'PASS');       % keeps its result meanwhile
            tc.verifyEqual(live.shown{end}.phase, 'done');
            tc.verifyTrue(endsWith(r.report, live.shown{end}.report));
        end
        function personIsRemindedOfTheAntennasBeforeTheTest(tc)
            [~, live] = tc.watch('typical', 0); first = find(cellfun(@(d) strcmp(d.phase,'test'), live.shown), 1);
            tc.verifySubstring(strjoin(cellfun(@(d) d.detail, live.shown(1:first), 'UniformOutput', false)), 'antenna');
        end
        function personLearnsWhatElseMattersWhileTheTestWaits(tc)
            [~, live] = tc.watch('typical', 0.02); d = live.first('wait');
            tc.verifySubstring(d.detail, 'restart the network card');        % it often misses a radio that was only just connected
            tc.verifySubstring(d.detail, 'before another program uses the radios');
        end
        function missing2955IsExplainedInTheWindowToo(tc)
            [~, live] = tc.watch('one_b210', 0.02);
            d = live.first('wait');
            tc.verifySubstring(strjoin(d.hints), 'No USRP-2955 was found');
            tc.verifySubstring(strjoin(d.hints), 'network cable');
        end
        function nothingFoundIsNotCalledReady(tc)
            [~, live] = tc.watch('no_radios', 0.02);
            d = live.first('wait');
            tc.verifySubstring(d.headline, 'No radio');
            tc.verifySubstring(strjoin(d.hints), 'USB');
        end
        function hintsGoWhenTheRadioIsThere(tc)
            [~, live] = tc.watch('b210_joins_later', 0.03);
            tc.verifySubstring(strjoin(live.first('wait').hints), 'No B210 was found');
            tc.verifyFalse(contains(strjoin([{''} live.shown{end}.hints]), 'was found'));
        end
        function unpluggedRadioIsShownAsNotConnected(tc)
            [~, live] = tc.watch('repaired', 0.03);
            here = cellfun(@(d) numel(d.radios) == 2 && strcmp(d.phase,'wait') && ~d.radios(2).here, live.shown);
            tc.verifyTrue(any(here), 'Nobody could tell when to connect the radio again.');
            tc.verifyTrue(live.shown{end}.radios(2).here);
        end
        function simulationIsMarked(tc)
            [~, live] = tc.watch('no_radios', 0);
            tc.verifyTrue(live.shown{end}.virtual);
        end
        function pageCanReadTheFile(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            log = usrptest.Results('real'); view = usrptest.LiveView(out);
            evalc('log.add(''30AD2D5'',''Transmit'',1,''FAIL'',''said "</script>" & more'')');
            view.show(log);
            text = fileread(view.data);
            tc.verifyTrue(startsWith(text, 'update(') && endsWith(strtrim(text), ');'));
            d = jsondecode(regexprep(strtrim(text), '^update\((.*)\);$', '$1'));
            tc.verifySubstring(d.latest{end}, 'said "</script>" & more');
            tc.verifyTrue(isfile(view.page)); tc.verifySubstring(fileread(view.page), 'A complete test takes');
        end
        function testGoesOnWhenTheWindowCannotBeMade(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            fid = fopen(fullfile(out,'live'),'w'); fclose(fid);             % a file where its folder should be
            s = usrp_test_settings; s.waitForNext = 0; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario="one_b210", Folder=out, Show="prepare", Settings=s)');
            tc.verifyEqual(r.overall, 'PASS');
        end
    end
end
