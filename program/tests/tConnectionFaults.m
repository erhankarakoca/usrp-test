classdef tConnectionFaults < BenchTest
    % Radios that are missing, blocked or misconfigured.
    methods (Test)
        function unansweredReadingIsRepeated(tc)
            r = tc.bench('probe_fails_once'); tc.passes(r, {tc.B1,tc.R1}); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function pulledCableIsNotAnImageAlarm(tc)
            r = tc.bench('cable_pulled', 0.02);
            tc.verifyEqual(r.radios(2).verdict, 'FAIL'); tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'network cable');
            tc.verifyEmpty(r.results.halt); tc.verifyFalse(contains(r.text, 'Do not unplug'));
            tc.verifyNotEqual(tc.status(r,tc.B1,'Transmit'), 'FAIL', 'The B210 has nothing to do with it.');
        end
        function computerForB210sOnlyIsNoProblem(tc)
            r = tc.bench('b210_addon_only'); tc.passes(r, {tc.B1,tc.B2}); tc.verifyEqual(r.overall, 'PASS', r.text);
            tc.verifySubstring(tc.notes(r,'','INFO'), 'USRP-2955 radios cannot be tested');
        end
        function a2955ThatDeliversNoBurstsIsReadContinuously(tc)
            % nobody has tried bursts with a real 2955 yet; a continuous stream is known to work
            r = tc.bench('no_bursts');
            tc.passes(r, {tc.B1, tc.R1}); tc.verifyEqual(r.overall, 'PASS', r.text);
            for test = {'Receive','Signal strength','Direction finding'}, tc.verifyEqual(tc.status(r, tc.R1, test{1}), 'PASS', test{1}); end
            tc.verifySubstring(tc.notes(r, tc.R1, 'INFO'), 'bandwidth was not measured');
            tc.verifyLessThan(VirtualBench.current.Opened2955, 6, 'Every connection to a real 2955 takes 20 seconds.');
        end
        function onlySideAOfAB210CanBeTested(tc)
            % side B has no antennas, and the settings say so: nobody may call it faulty
            s = usrp_test_settings; s.waitForNext = 0; s.channelsB210 = 1; %#ok<STRNU>
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            [text, r] = evalc('run_usrp_test("virtual", Scenario="side_a_only", Folder=out, Show=false, Settings=s)');
            tc.verifyEqual(r.overall, 'PASS', text); tc.passes(r, {tc.B1, tc.R1});
            tc.verifyFalse(any(strcmp({r.entries.radio}, tc.B1) & [r.entries.channel] == 2));
            tc.verifySubstring(tc.notes(r, tc.B1, 'INFO'), 'side A');
            r = tc.bench('side_a_only'); tc.verifyEqual(tc.status(r, tc.B1, 'Transmit', 2), 'FAIL', 'Without the setting it has to be noticed.');
        end
        function noRadiosIsAFailureNotAPass(tc)
            r = tc.bench('no_radios');
            tc.verifyEqual(r.overall, 'FAIL'); tc.verifyEmpty(r.radios); tc.verifyEqual(r.exitCode, 1);
        end
        function imageThatDoesNotFitIsNamedAndLeftAlone(tc)
            r = tc.bench('old_firmware');
            tc.verifyEqual(tc.status(r,'192.168.10.2','Connection'), 'FAIL');       % its serial number cannot be read
            n = tc.notes(r,'192.168.10.2','FAIL');
            for want = {'36.0','39.2','was not opened'}, tc.verifySubstring(n, want{1}); end
            tc.verifyFalse(VirtualBench.current.OpenedWrongImage);
            tc.verifySubstring(fileread(r.report), 'not readable');
            tc.passes(r, {tc.R2,tc.B1,tc.B2});
            tc.verifyEqual(r.overall, 'FAIL');
        end
        function otherImageIsNeverOpened(tc)
            for scenario = {'image_39_3','image_custom','image_unreadable'}
                r = tc.bench(scenario{1});
                b = VirtualBench.current; tc.verifyEqual(b.Opened2955, 0, scenario{1}); tc.verifyFalse(b.AskedInDetail, scenario{1});
                tc.verifySubstring(tc.notes(r,r.radios(2).serial,'FAIL'), 'was not opened');
                tc.passes(r, {tc.B1}); tc.verifyEqual(r.overall, 'FAIL');
            end
        end
        function otherReleaseTestsTheB210ButNeverOpensThe2955(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; %#ok<NASGU>
            s = usrp_test_settings; s.waitForNext = 0; s.release = 'R2026b'; %#ok<STRNU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario="typical", Folder=out, Show=false, Settings=s)');
            b = VirtualBench.current; tc.verifyEqual([b.Opened2955 b.Prepared2955 b.Probed], [0 0 0]);
            tc.verifySubstring(tc.notes(r,'','INFO'), 'B210s only');
            tc.verifyEqual(tc.status(r,tc.R1,'Connection'), 'SKIP'); tc.verifySubstring(tc.notes(r,tc.R1,'SKIP'), 'R2026a');
            tc.passes(r, {tc.B1}); tc.verifyEqual(r.overall, 'INCOMPLETE');
        end
        function swappedRadioIsNeverOpened(tc)
            for scenario = {'swapped_after_reading','swapped_while_testing'}
                r = tc.bench(scenario{1}); b = VirtualBench.current;
                tc.verifyFalse(b.OpenedWrongImage, scenario{1}); tc.verifyEqual(tc.status(r,tc.R1,'Connection'), 'FAIL', scenario{1});
                tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'only one 2955'); tc.passes(r, {tc.B1});
            end
        end
        function radioWithOneReceiverCardIsNotOpened(tc)
            r = tc.bench('one_card');
            tc.verifyEqual(VirtualBench.current.Opened2955, 0); tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), '1 of 2 receiver cards');
        end
        function unknownErrorWhileConnectingIsNotRepeated(tc)
            r = tc.bench('cannot_connect');                  % nobody knows what the radio is doing: leave it alone
            tc.verifyEqual(VirtualBench.current.Opened2955, 1); tc.verifyEqual(tc.status(r,tc.R1,'Receive'), 'FAIL'); tc.passes(r, {tc.B1});
        end
        function connectingMayTakeLongerThanWaitingForData(tc)
            r = tc.bench('slow_connect_not_waiting'); tc.passes(r, {tc.B1,tc.R1});
        end
        function slowConnectionSetupIsTriedAgain(tc)
            for scenario = {'slow_to_connect','late_command'}
                r = tc.bench(scenario{1}); tc.passes(r, {tc.B1,tc.R1});
                tc.verifyTrue(contains(strjoin(r.results.details), {'management transaction','LateCommand'}));
            end
        end
        function changedImageIsReported(tc)
            r = tc.bench('new_image');
            n = tc.notes(r,tc.R1,'WARN');
            for want = {'39.2','39.3','another 2955'}, tc.verifySubstring(n, want{1}); end
        end
        function changedImageEndsTheTestBeforeTheNext2955(tc)
            r = tc.bench('new_image', 0.03);
            tc.verifyNotEmpty(r.results.halt); tc.verifyEqual(r.results.phase, 'stopped');
            tc.verifySubstring(r.results.headline, 'another 2955');
        end
        function imageThatCannotBeReadAfterAFailureEndsTheTestToo(tc)
            r = tc.bench('image_lost', 0.03);
            tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'Do not unplug');
            tc.verifySubstring(r.results.halt, 'Do not unplug'); tc.passes(r, {tc.B1});
        end
        function imageIsComparedEvenIfTheTestStopsEarly(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario="new_image_and_stuck", Folder=out, Show=false)');
            tc.verifySubstring(tc.notes(r,tc.R1,'WARN'), '39.3');
            tc.verifyEqual(r.results.headline, 'Unplug the radio now');       % the transmitter is more urgent
        end
        function unchangedImageIsShownAsProof(tc)
            r = tc.bench('typical');
            tc.verifySubstring(tc.notes(r,tc.R1,'PASS'), 'FPGA image 39.2 is unchanged');
            tc.verifySubstring(fileread(r.report), 'FPGA image 39.2 is unchanged');
        end
        function radioThatAnotherProgramUsesIsMentioned(tc)
            r = tc.bench('used_elsewhere');                  % the real search leaves it out
            tc.verifySubstring(strjoin({r.entries.note}), 'another program');
        end
        function radioThatNeedsASecondSearchIsStillFound(tc)
            r = tc.bench('slow_usb');
            tc.verifyEqual(sort({r.radios.serial}), sort({tc.R1,tc.R2,tc.B1,tc.B2}));
        end
        function otherUsrpTypesAreListedButNotAccused(tc)
            r = tc.bench('other_radio');
            tc.verifyEqual(tc.status(r,tc.N1,'Connection'), 'SKIP');
            tc.verifyEqual(r.radios(strcmp({r.radios.serial},tc.N1)).verdict, 'INCOMPLETE');
            tc.passes(r, {tc.R1,tc.B1,tc.B2});
        end
        function radioInUseElsewhereIsNamed(tc)
            r = tc.bench('busy');
            tc.verifyEqual(tc.status(r,tc.B2,'Connection'), 'FAIL');
            tc.verifySubstring(tc.notes(r,tc.B2,'FAIL'), 'in use');
            tc.passes(r, {tc.R1,tc.R2,tc.B1});
        end
        function missingAddOnIsNamed(tc)
            r = tc.bench('missing_addon');
            tc.verifyNotEqual(r.overall, 'PASS');
            tc.verifyEqual(tc.status(r,tc.R1,'Connection'), 'FAIL');
            tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'Wireless Testbench Support Package for NI USRP Radios');
            tc.passes(r, {tc.B1,tc.B2});
        end
        function usb2PortIsExplained(tc)
            r = tc.bench('usb2');
            tc.verifyEqual(tc.status(r,tc.B2,'Bandwidth'), 'FAIL');
            tc.verifySubstring(tc.notes(r,tc.B2,'FAIL'), 'USB 3');
            tc.passes(r, {tc.R1,tc.R2,tc.B1});
        end
        function expectedNumberOfRadiosIsChecked(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            s = usrp_test_settings; s.expectedB210 = 3; s.expected2955 = 0; s.waitForNext = 0; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario="one_b210", Folder=out, Show=false, Settings=s)');
            tc.verifyEqual(r.overall, 'FAIL');
        end
        function realModeWithoutAddOnsFailsAndNeverUsesVirtualRadios(tc)
            real = which('findsdru','-all'); real = real(~contains(real,'virtual_radios'));
            tc.assumeEmpty(real, 'This computer has a USRP add-on installed.');
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("real", Folder=out, Show=false)');
            tc.verifyEqual(r.overall, 'FAIL'); tc.verifyEmpty(r.radios);
            tc.verifySubstring(tc.notes(r,'','FAIL'), 'Communications Toolbox Support Package for USRP Radio');
        end
    end
end
