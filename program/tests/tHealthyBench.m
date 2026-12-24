classdef tHealthyBench < BenchTest
    % Working radios must pass, whatever the room is like.
    methods (Test)
        function everythingPasses(tc)
            r = tc.bench('healthy');
            tc.verifyEqual(r.overall, 'PASS', r.text); tc.verifyEqual(r.exitCode, 0);
            tc.verifyFalse(contains(r.text, 'Checking radio connections'), 'The black window is for the test, not for the driver.');
            tc.verifyEqual(sort({r.radios.serial}), sort({tc.R1,tc.R2,tc.B1,tc.B2}));
            tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
            tc.verifyFalse(any(ismember({r.entries.status}, {'FAIL','WARN','SKIP'})));
            tc.verifyEqual(tc.status(r,tc.R1,'Transmit'), 'N/A');      % receive-only hardware
            % the fastest clean rate is a property of the simulated cables
            best = @(s) r.radios(strcmp({r.radios.serial}, s)).bestRate/1e6;
            tc.verifyEqual([best(tc.B1) best(tc.R1) best(tc.R2)], [40 25 100]);
        end
        function driverThatDoesNotWaitForDataIsNoFault(tc)
            r = tc.bench('not_waiting');                     % MathWorks documents waiting, but nothing here depends on it
            tc.passes(r, {tc.B1,tc.R1}); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function transmitPowerStaysUnderTheSafeLimit(tc)
            tc.bench('only_b210');
            % UHD manual: at most +20 dBm at 89.8 dB gain; a B210 input survives -15 dBm.
            % Even over a bare cable at least 5 dB of margin must remain.
            strongest = 20 - (89.8 - VirtualBench.current.HighestGain) + 20*log10(VirtualBench.current.HighestAmplitude);
            tc.verifyLessThanOrEqual(strongest, -20);
        end
        function oneB210ChecksItself(tc)
            r = tc.bench('one_b210');
            tc.verifyEqual(r.overall, 'PASS', r.text);
            % says how far that proof goes, where the report shows it openly
            tc.verifySubstring(tc.notes(r,tc.B1,'INFO'), 'antenna');
            page = regexp(fileread(r.report), 'Good to know.*?All results', 'match', 'once');
            tc.verifySubstring(page, 'second B210');
        end
        function antennasAlmostTouchingStillPass(tc)
            r = tc.bench('very_close'); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function transmitterThatStartsSlowlyStillPasses(tc)
            r = tc.bench('slow_start'); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function transmitterThatStopsSlowlyStillPasses(tc)
            r = tc.bench('slow_stop'); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function busyWifiStillPasses(tc)
            r = tc.bench('busy_wifi'); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
    end
end
