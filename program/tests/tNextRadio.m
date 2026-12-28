classdef tNextRadio < BenchTest
    % All 2955s share the address 192.168.10.2, so they are tested one after
    % another: the person moves the cable and the test goes on by itself.
    properties (Constant), Wait = 0.03, end             % minutes until the tool stops waiting
    methods
        function [text, r, live] = follow(tc, scenario, wait, makeWay)
            % like bench, but also returns what the live window showed
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; live = Recorder;
            s = usrp_test_settings; s.waitForNext = wait; if nargin > 3, s.makeWay = makeWay; end %#ok<STRNU>
            [text, r] = evalc('run_usrp_test("virtual", Scenario=scenario, Folder=out, Show=false, Settings=s, Live=live)');
        end
    end
    methods (Test)
        function next2955IsTestedAfterTheCableMoves(tc)
            r = tc.bench('typical', tc.Wait);
            tc.verifyEqual({r.radios.serial}, {tc.B1, tc.R1, tc.R2});
            tc.passes(r, {tc.B1, tc.R1, tc.R2});
            tc.verifyEqual(r.overall, 'PASS', r.text);
            page = fileread(r.report);                  % one report for all of them
            for s = {tc.B1, tc.R1, tc.R2}, tc.verifySubstring(page, s{1}); end
            L = r.results.links;                        % the second 2955 was tested with the B210, not with old data
            tc.verifyTrue(any([L.rx] == 3 & [L.tx] == 1 & [L.heard]));
        end
        function radioThatPassedIsNotTestedAgain(tc)
            r = tc.bench('cable_goes_back', tc.Wait);
            tc.verifyEqual(nnz(strcmp({r.entries.radio}, tc.R1) & startsWith({r.entries.value}, 'USRP-2955 on')), 1);
            tc.passes(r, {tc.B1, tc.R1, tc.R2});
        end
        function repairedRadioIsTestedAgain(tc)
            r = tc.bench('repaired', tc.Wait);          % the first time without one antenna, the second time complete
            tc.verifySubstring(r.text, 'RESULT: FAIL');
            tc.verifyEqual(r.overall, 'PASS', 'The old result must not stay in the report.');
            tc.passes(r, {tc.B1, tc.R1});
        end
        function radioWithAWarningIsTestedAgainAfterTheRepair(tc)
            for scenario = {'check_repaired','bare_repaired'}
                r = tc.bench(scenario{1}, tc.Wait);
                tc.verifyTrue(contains(r.text, {'RESULT: PASS with','RESULT: FAIL'}), r.text);     % the first time
                tc.verifyEqual(r.overall, 'PASS'); tc.passes(r, {tc.B1, tc.R1}); tc.verifyFalse(any(strcmp({r.entries.status}, 'WARN')), scenario{1});
            end
        end
        function cableThatGoesStraightBackToTheRepairedRadio(tc)
            r = tc.bench('quick_swap_back', tc.Wait);
            tc.passes(r, {tc.B1, tc.R1, tc.R2}); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function clockOfTheSecond2955IsCheckedToo(tc)
            r = tc.bench('clock_second_2955', tc.Wait);
            tc.verifySubstring(tc.notes(r,tc.R2,'WARN'), 'ppm'); tc.passes(r, {tc.B1, tc.R1});
        end
        function b210ThatJoinsLaterProvesBothRadios(tc)
            r = tc.bench('b210_joins_later', tc.Wait);
            tc.verifySubstring(r.text, 'RESULT: INCOMPLETE');
            tc.passes(r, {tc.B1, tc.R1});
        end
        function startingWithNothingConnectedIsFine(tc)
            r = tc.bench('started_too_early', tc.Wait);
            tc.verifySubstring(r.text, 'No USRP was found');
            tc.verifyEqual(r.overall, 'PASS', r.text); tc.passes(r, {tc.B1});
        end
        function radioWithoutReadableSerialNumberIsTestedOnce(tc)
            r = tc.bench('old_firmware_waiting', tc.Wait);
            tc.verifyEqual(count(string(r.text), 'RESULT:'), 1, 'Nobody touched anything, so there is nothing to test again.');
        end
        function radioWithNewFirmwareReplacesItsPlaceholder(tc)
            r = tc.bench('firmware_fixed', tc.Wait);
            tc.verifyEqual({r.radios.serial}, {tc.B1, tc.R1});
            tc.passes(r, {tc.B1, tc.R1}); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function oneLostReplyIsNotAnUnpluggedRadio(tc)
            r = tc.bench('lost_reply', tc.Wait);
            tc.verifyEqual(count(string(r.text), 'RESULT:'), 1);
        end
        function olderTestStopsWaitingWhenANewOneStarts(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            old = usrptest.runMark(out); tc.verifyTrue(old());
            new = usrptest.runMark(out); tc.verifyFalse(old()); tc.verifyTrue(new());
            VirtualBench.current(VirtualBench('no_radios'));
            s = struct('waitForNext',1, 'lookEvery',0.02, 'isCurrent',old); clock = tic; %#ok<NASGU>
            [~, fresh] = evalc('usrptest.waitForRadio(usrptest.Results("virtual"), s)');
            tc.verifyEmpty(fresh); tc.verifyLessThan(toc(clock), 5);
        end
        function testMakesWayForAnotherMatlabProgram(tc)
            % somebody opens another MATLAB program for the radios while the test waits for the next one
            [text, r, live] = tc.follow('typical', 5, @() true);
            tc.verifyEqual({r.radios.serial}, {tc.B1, tc.R1}, 'It must not touch the radios any more.');
            tc.verifyEqual(r.overall, 'PASS', text); tc.verifyEqual(live.shown{end}.phase, 'done');
            tc.verifySubstring(live.shown{end}.detail, 'Another program');
        end
        function radioInUseByAnotherProgramIsNotAnUnpluggedRadio(tc)
            % a program that was open already takes the B210 and gives it back; the B210 had not passed
            [text, r, live] = tc.follow('lent_out', 5);
            tc.verifyEqual(count(string(text), 'RESULT:'), 1, 'The test must not take the radio back.');
            tc.verifyEqual(live.shown{end}.phase, 'done'); tc.verifySubstring(live.shown{end}.detail, 'Another program');
            tc.verifyTrue(live.shown{end}.radios(1).here, 'It is still connected.'); tc.verifyEqual(numel(r.radios), 2);
        end
        function radioThatOurOwnMatlabStillHoldsDoesNotEndTheTest(tc)
            % never found since the test ended: maybe this MATLAB has not let go of it yet
            VirtualBench.current(VirtualBench('used_elsewhere')); log = usrptest.Results('virtual');
            log.radios = struct('serial',{tc.B1,tc.R1}, 'address',{'','192.168.10.2'}, 'connected',true);
            s = struct('waitForNext',0.01, 'lookEvery',0.02); %#ok<NASGU>
            [~, fresh, ~, madeWay] = evalc('usrptest.waitForRadio(log, s)');
            tc.verifyEmpty(fresh); tc.verifyFalse(madeWay); tc.verifyFalse(log.radios(2).connected);
        end
        function earlierProgramErrorDoesNotStayInTheReport(tc)
            VirtualBench.current(VirtualBench('one_b210')); log = usrptest.Results('virtual'); s = usrp_test_settings; s.release = 'R2026a'; %#ok<STRNU>
            [~, can] = evalc('usrptest.checkComputer(log, s)');
            evalc('log.add('''', ''Test program'', 0, ''FAIL'', ''The test stopped early'')');
            [~, here] = evalc('usrptest.uniqueRadios(findsdru)');
            [~, focus] = evalc('usrptest.takeIn(log, can, here, here, s)');
            tc.verifyTrue(focus); tc.verifyFalse(any(strcmp({log.entries.test}, 'Test program')));
        end
        function two2955sAtOneAddressAreNoticed(tc)
            r = tc.bench('two_at_one_address');
            tc.verifyEqual(r.radios(strcmp({r.radios.serial}, tc.R1)).verdict, 'FAIL');
            tc.verifySubstring(tc.notes(r, tc.R1, 'FAIL'), 'only one 2955');
        end
        function expectedNumberCountsAllRadiosOfTheRun(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            s = usrp_test_settings; s.waitForNext = 5; s.expected2955 = 2; s.expectedB210 = 1; %#ok<NASGU>
            clock = tic; [text, r] = evalc('run_usrp_test("virtual", Scenario="typical", Folder=out, Show=false, Settings=s)');
            tc.verifyEqual(r.overall, 'PASS', text);
            tc.verifySubstring(text, '1 of 2 USRP-2955 tested so far');
            tc.verifyLessThan(toc(clock), 60);          % ends as soon as all are done, without waiting
        end
    end
end
