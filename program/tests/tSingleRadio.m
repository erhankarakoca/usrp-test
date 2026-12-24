classdef tSingleRadio < BenchTest
    % One radio on its own: nobody sends it a test signal, so it is checked with
    % public signals from the air and with its own noise.
    methods (Test)
        function lone2955PassesWithPublicSignals(tc)
            r = tc.bench('only_2955');
            tc.verifyEqual(r.overall, 'PASS', r.text);
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength'), 'PASS');
            tc.verifySubstring(tc.notes(r,tc.R1,'PASS'), 'from the air');
            tc.verifyEqual(r.radios.bestRate, 25e6);
            page = fileread(r.report);
            for want = {'Signals from the air','FM radio','own noise'}, tc.verifySubstring(page, want{1}); end
            tc.verifyFalse(contains(page, 'What needs attention'), 'One radio alone is a normal setup, not a problem.');
        end
        function lone2955WhereNoSignalReachesIsIncomplete(tc)
            r = tc.bench('only_2955_basement');              % no antenna, or no reception? nobody can tell
            tc.verifyEqual(r.overall, 'INCOMPLETE', r.text);
            tc.verifyFalse(any(strcmp({r.entries.status}, 'FAIL')));
            tc.verifySubstring(tc.notes(r,tc.R1,'SKIP'), 'B210');
        end
        function weakPublicSignalsNeverFailAHealthyRadio(tc)
            for scenario = {'weak_air_1','weak_air_2','weak_air_3','weak_air_typical'}
                r = tc.bench(scenario{1});
                bad = r.entries(strcmp({r.entries.status}, 'FAIL'));
                tc.verifyEmpty(bad, [scenario{1} ': ' strjoin([{bad.value} {bad.note}], ' | ')]);
            end
        end
        function lone2955WithOneMissingAntenna(tc)
            r = tc.bench('only_2955_no_antenna');
            tc.verifyEqual(tc.status(r,tc.R1,'Receive',2), 'FAIL');
            tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'antenna');
            tc.verifyEqual({tc.status(r,tc.R1,'Receive',1) tc.status(r,tc.R1,'Receive',3) tc.status(r,tc.R1,'Receive',4)}, {'PASS','PASS','PASS'});
        end
        function lone2955WithADeadInput(tc)
            r = tc.bench('only_2955_dead_input');
            tc.verifyEqual(tc.status(r,tc.R1,'Receive',3), 'FAIL');
            tc.verifyEqual(tc.status(r,tc.R1,'Receive',4), 'PASS');
        end
        function lone2955WithHalfItsBandMissing(tc)
            r = tc.bench('only_2955_half_band');
            tc.verifyEqual(tc.status(r,tc.R1,'Bandwidth'), 'FAIL');
        end
        function lone2955WhoseGainDoesNothing(tc)
            r = tc.bench('only_2955_stuck_gain');
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength'), 'FAIL');
        end
        function loneB210ProvesItsReceiveAntennas(tc)
            r = tc.bench('one_b210');
            tc.verifyEqual(r.overall, 'PASS', r.text);
            open = r.entries(strcmp({r.entries.status},'INFO') & strcmp({r.entries.value},'the antennas are not proven'));
            tc.verifyEqual({open.test}, {'Transmit'});        % only another radio can prove the transmit side
        end
        function loneB210WithADeadAmplifierDoesNotSimplyPass(tc)
            r = tc.bench('one_b210_weak_tx');                % only a trace leaks to its own receiver
            tc.verifyEqual({tc.status(r,tc.B1,'Transmit',1) tc.status(r,tc.B1,'Transmit',2)}, {'PASS','WARN'});
            tc.verifySubstring(tc.notes(r,tc.B1,'WARN'), 'second radio');
        end
        function loneB210InABasementStillSaysWhatIsNotProven(tc)
            r = tc.bench('one_b210_basement');
            open = r.entries(strcmp({r.entries.status},'INFO') & strcmp({r.entries.value},'the antennas are not proven'));
            tc.verifyEqual(sort({open.test}), {'Receive','Transmit'});
        end
    end
end
