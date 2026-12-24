classdef tConnectionFaults < BenchTest
    % Radios that are missing, blocked or misconfigured.
    methods (Test)
        function noRadiosIsAFailureNotAPass(tc)
            r = tc.bench('no_radios');
            tc.verifyEqual(r.overall, 'FAIL'); tc.verifyEmpty(r.radios); tc.verifyEqual(r.exitCode, 1);
        end
        function imageThatDoesNotFitIsNamedAndLeftAlone(tc)
            r = tc.bench('old_firmware');
            tc.verifyEqual(tc.status(r,'192.168.10.2','Connection'), 'FAIL');       % its serial number cannot be read
            n = tc.notes(r,'192.168.10.2','FAIL');
            for want = {'36.0','39.0','README.txt'}, tc.verifySubstring(n, want{1}); end
            tc.verifySubstring(fileread(r.report), 'not readable');
            tc.passes(r, {tc.R2,tc.B1,tc.B2});
            tc.verifyEqual(r.overall, 'FAIL');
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
