classdef tDirectionFinding < BenchTest
    % The setups people use, and whether a 2955 is fit for direction finding:
    % four inputs at 1 MS/s without gaps, similar levels, and a fixed phase
    % between the inputs.
    properties (Constant), DF = 'Direction finding', end
    methods (Test)
        function one2955WithTwoB210s(tc)
            r = tc.bench('two_b210_one_2955');
            tc.verifyEqual({r.radios.serial}, {tc.B1,tc.B2,tc.R1});
            tc.passes(r, {tc.B1,tc.B2,tc.R1}); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function everyOtherSetupPassesToo(tc)
            setups = {'typical',{tc.B1,tc.R1}; 'only_2955',{tc.R1}; 'one_b210',{tc.B1}; 'only_b210',{tc.B1,tc.B2}};
            for k = 1:size(setups,1)
                r = tc.bench(setups{k,1});
                tc.passes(r, setups{k,2}); tc.verifyEqual(r.overall, 'PASS', setups{k,1});
            end
        end
        function phaseBetweenTheInputsIsMeasured(tc)
            r = tc.bench('typical');
            tc.verifyEqual(tc.status(r,tc.R1,tc.DF), 'PASS');
            n = tc.notes(r,tc.R1,'PASS'); for want = {'phase','frames'}, tc.verifySubstring(n, want{1}); end
            tc.verifySubstring(fileread(r.report), tc.DF);
        end
        function driftingPhaseIsAFault(tc)
            r = tc.bench('phase_drifts');
            tc.verifyEqual(tc.status(r,tc.R1,tc.DF), 'FAIL'); tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'phase');
            tc.verifyEqual(tc.status(r,tc.R1,'Receive'), 'PASS'); tc.passes(r, {tc.B1});
        end
        function networkThatLosesDataIsAFault(tc)
            r = tc.bench('very_slow_network');
            tc.verifyEqual(tc.status(r,tc.R1,tc.DF), 'FAIL'); tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'frames'); tc.passes(r, {tc.B1});
        end
        function b210ThatJoinsLaterCompletesThePhaseCheck(tc)
            r = tc.bench('b210_joins_2955', 0.03);
            tc.verifySubstring(r.text, 'the phase between the inputs was not checked');     % the first time
            tc.passes(r, {tc.B1,tc.R1}); tc.verifyFalse(r.results.has(tc.R1, tc.DF, 'INFO'), r.text);
        end
        function onlyThe2955IsTestedForIt(tc)
            r = tc.bench('typical');
            tc.verifyEmpty(tc.status(r,tc.B1,tc.DF));
            d = usrptest.LiveView.describe(r.results);
            tc.verifyFalse(ismember(tc.DF, {d.radios(1).tests.name})); tc.verifyTrue(ismember(tc.DF, {d.radios(2).tests.name}));
        end
        function a2955AloneSaysThatThePhaseNeedsAB210(tc)
            r = tc.bench('only_2955');
            tc.verifySubstring(tc.notes(r,tc.R1,'INFO'), 'B210'); tc.passes(r, {tc.R1});
        end
        function networkThatIsFastEnoughForDirectionFindingIsNoFault(tc)
            r = tc.bench('slow_network'); tc.passes(r, {tc.B1,tc.R1});
            tc.verifyEqual(tc.status(r,tc.R1,tc.DF), 'PASS');
        end
        function lostFramesAreCountedAndTimed(tc)
            % a stream that takes too long has lost data, even if the driver does not say so
            judge = @(bad, seconds) usrptest.judgeFrames(bad, 500, seconds, 2);
            tc.verifyEqual(judge(0, 2.0), 'PASS'); tc.verifyEqual(judge(24, 2.2), 'PASS');
            tc.verifyEqual(judge(25, 2.0), 'FAIL'); tc.verifyEqual(judge(0, 3.1), 'FAIL');
            tc.verifyEqual(judge(0, NaN), 'PASS', 'Simulated radios do not run in real time.');
            [~, value] = judge(0, 5); for want = {'500 of 500 frames','5.0 s','2.0 s'}, tc.verifySubstring(value, want{1}); end
        end
        function phaseIsFoundInNoise(tc)
            s = RandStream('twister','Seed',3); n = (0:3999).'; tone = exp(2i*pi*0.01*n); want = [0 40 -100 170];
            x = 0.01*tone.*exp(1i*deg2rad(want)) + 0.01*complex(randn(s,4000,4), randn(s,4000,4));
            [phase, clear] = usrptest.measurePhase(x);
            tc.verifyEqual(phase, want, AbsTol=3); tc.verifyTrue(all(clear));
            [~, clear] = usrptest.measurePhase(0.01*complex(randn(s,4000,4), randn(s,4000,4)));
            tc.verifyFalse(any(clear), 'Noise has no phase.');
        end
    end
end
