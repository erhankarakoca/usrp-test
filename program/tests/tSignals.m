classdef tSignals < matlab.unittest.TestCase
    % Signal measurements, checked against signals built by hand.

    methods (TestClassSetup)
        function onPath(tc)
            program = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(program));
        end
    end

    methods (Static)
        function n = noise(N, dBFS, seed)
            s = RandStream('twister','Seed',seed);
            n = 10^(dBFS/20)/sqrt(2)*(randn(s,N,1) + 1i*randn(s,N,1));
        end
        function x = shaped(N, fs, lo, hi)
            % noise that a filter has limited to lo..hi, on a 25 dB lower floor
            f = (0:N-1).'*fs/N; f(f >= fs/2) = f(f >= fs/2) - fs;
            x = ifft(fft(tSignals.noise(N, -50, 21)).*(f >= lo & f <= hi)) + tSignals.noise(N, -75, 22);
        end
        function x = tone(N, fs, f, dBFS)
            x = 10^(dBFS/20)*exp(2i*pi*f/fs*(0:N-1).');
        end
    end

    methods (Test)
        % ---- waveforms we transmit ----
        function toneRepeatsWithoutAJump(tc)
            [w, f] = usrptest.makeTone(1e6, 100e3, 0.5);
            step = diff(unwrap(angle([w; w])));
            tc.verifyEqual(f, 100e3, 'AbsTol', 1e-6);
            tc.verifyLessThan(max(abs(step - 2*pi*0.1)), 1e-9);
            tc.verifyEqual(max(abs(w)), 0.5, 'AbsTol', 1e-12);
        end

        function awkwardToneFrequencyStillRepeatsWithoutAJump(tc)
            [w, f] = usrptest.makeTone(1e6, 123456.7, 0.5);
            step = diff(unwrap(angle([w; w])));
            tc.verifyEqual(f, 123456.7, 'AbsTol', 50);
            tc.verifyLessThan(max(step) - min(step), 1e-9);
        end

        function combFillsTheBandAndNeverOverdrives(tc)
            [w, f] = usrptest.makeComb(5e6, 4e6, 0.5);
            tc.verifyGreaterThan(max(f) - min(f), 0.95*4e6);
            tc.verifyLessThanOrEqual(max(abs(f)), 2e6);
            tc.verifyLessThanOrEqual(max(abs(w)), 0.5 + 1e-12);        % the envelope, not only I and Q
            % all energy sits exactly on the listed tones, so it repeats cleanly
            N = numel(w); W = abs(fft(w)).^2;
            onTone = mod(round(f/5e6*N), N) + 1;
            tc.verifyGreaterThan(sum(W(onTone))/sum(W), 0.99999);
        end

        function combMirrorImagesNeverLandOnARealTone(tc)
            % a receiver's mirror image of +f appears at -f; if a real tone sat
            % there, a dead half of the band would look alive
            for bw = [4e6 8e6 20e6 40e6]
                [~, f] = usrptest.makeComb(bw/0.8, bw, 0.5);
                gap = abs(f(:) + f(:).');
                tc.verifyGreaterThan(min(gap(:)), 50e3);
            end
        end

        % ---- tone measurement ----
        function toneLevelAndSnrAreRight(tc)
            x = tc.tone(131072, 1e6, 100e3, -40) + tc.noise(131072, -60, 1);
            m = usrptest.measureTone(x, 1e6, 100e3, 25e3);
            tc.verifyEqual(m.level, -40, 'AbsTol', 0.3);
            tc.verifyEqual(m.snr, 20, 'AbsTol', 1);
            tc.verifyEqual(m.noise, -60, 'AbsTol', 1);
        end

        function toneIsFoundWhenRadioClocksDiffer(tc)
            x = tc.tone(131072, 1e6, 100e3 - 12340, -50) + tc.noise(131072, -60, 2);
            m = usrptest.measureTone(x, 1e6, 100e3, 25e3);
            tc.verifyEqual(m.offset, -12340, 'AbsTol', 30);
            tc.verifyEqual(m.level, -50, 'AbsTol', 0.5);
        end

        function dcSpikeAndMirrorImageAreNotMistakenForTheTone(tc)
            N = 131072;
            x = tc.noise(N, -60, 3) + 0.2 + tc.tone(N, 1e6, -100e3, -20);
            m = usrptest.measureTone(x, 1e6, 100e3, 25e3);
            tc.verifyLessThan(m.prominence, 10);
        end

        function noiseAloneNeverLooksLikeATone(tc)
            worst = -inf;
            for seed = 1:25
                m = usrptest.measureTone(tc.noise(131072, -50, 100+seed), 1e6, 100e3, 25e3);
                worst = max(worst, m.prominence);
            end
            tc.verifyLessThan(worst, 10);
        end

        function wifiBurstsDoNotChangeTheToneLevel(tc)
            N = 131072; x = tc.tone(N, 1e6, 100e3, -50) + tc.noise(N, -70, 4);
            burst = tc.noise(N, -40, 5); on = false(N,1);
            for k = 0:3, on(k*32768 + (1:6500)) = true; end   % about 20 % of the time
            m = usrptest.measureTone(x + burst.*on, 1e6, 100e3, 25e3);
            tc.verifyEqual(m.level, -50, 'AbsTol', 0.7);
            tc.verifyLessThan(m.noise, -66);
        end

        % ---- bandwidth measurement ----
        function wholeBandIsReportedWhenAllTonesArrive(tc)
            [w, f] = usrptest.makeComb(10e6, 8e6, 0.5);
            x = repmat(w, ceil(262144/numel(w)), 1); x = x(1:262144);
            x = 0.01*x.*exp(2i*pi*9e3/10e6*(0:numel(x)-1).') + tc.noise(262144, -65, 6);
            m = usrptest.measureComb(x, 10e6, f, 25e3);
            tc.verifyEqual(m.fraction, 1);
            tc.verifyEqual(m.bandwidth, 7.75e6, 'AbsTol', 0.05e6);
            tc.verifyEqual(m.offset, 9e3, 'AbsTol', 1500);
        end

        function missingHalfOfTheBandIsSeen(tc)
            [w, f] = usrptest.makeComb(10e6, 8e6, 0.5);
            N = numel(w); W = fft(w); k = (0:N-1).'; k(k >= N/2) = k(k >= N/2) - N;
            W(k < 0) = 0; w = ifft(W);                         % lower half removed
            x = repmat(w, ceil(262144/N), 1); x = 0.02*x(1:262144) + tc.noise(262144, -65, 7);
            m = usrptest.measureComb(x, 10e6, f, 25e3);
            tc.verifyEqual(m.fraction, 0.5, 'AbsTol', 0.04);
            tc.verifyLessThan(m.bandwidth, 4.1e6);
            tc.verifyGreaterThan(m.strength, 30);               % what does arrive is strong: a real defect
        end

        function weakSignalIsNotMistakenForAMissingBand(tc)
            [w, f] = usrptest.makeComb(10e6, 8e6, 0.5);
            x = repmat(w, ceil(262144/numel(w)), 1); x = x(1:262144);
            fade = 1 + 0.6*exp(2i*pi*5e3/10e6*(0:262143).');    % some tones drop just below the noise
            m = usrptest.measureComb(0.0011*x.*fade + tc.noise(262144, -48, 11), 10e6, f, 25e3);
            tc.verifyLessThan(m.strength, 20);
        end

        function dcSpikeIsNotATestTone(tc)
            [~, f] = usrptest.makeComb(5e6, 4e6, 0.5);
            m = usrptest.measureComb(tc.noise(262144, -60, 12) + 0.05, 5e6, f, 25e3);
            tc.verifyEqual(m.fraction, 0);
        end
        function noiseAloneHasNoBandwidth(tc)
            [~, f] = usrptest.makeComb(10e6, 8e6, 0.5);
            m = usrptest.measureComb(tc.noise(262144, -50, 8), 10e6, f, 25e3);
            tc.verifyLessThanOrEqual(m.fraction, 0.05);
            tc.verifyLessThan(m.strength, 20);
        end

        function ownNoiseShowsTheWholeBand(tc)
            x = tc.shaped(262144, 10e6, -4e6, 4e6);              % a normal filter: 80 % of the sampled band
            [width, share] = usrptest.noiseBandwidth(x, 10e6);
            tc.verifyEqual(width, 8e6, 'AbsTol', 0.3e6); tc.verifyEqual(share, 0.8, 'AbsTol', 0.03);
        end
        function ownNoiseShowsAMissingHalf(tc)
            [~, share] = usrptest.noiseBandwidth(tc.shaped(262144, 10e6, 0, 4e6), 10e6);
            tc.verifyEqual(share, 0.4, 'AbsTol', 0.03);
        end
        function oneStrongSignalDoesNotNarrowTheNoiseBand(tc)
            x = tc.shaped(262144, 10e6, -4e6, 4e6) + tc.tone(262144, 10e6, 1e6, -20);
            [~, share] = usrptest.noiseBandwidth(x, 10e6);
            tc.verifyEqual(share, 0.8, 'AbsTol', 0.04);
        end

        % ---- raw sample health ----
        function silentOrStuckReceiverIsDead(tc)
            tc.verifyFalse(usrptest.checkSamples(zeros(5000,1)).alive);
            tc.verifyFalse(usrptest.checkSamples(repmat(0.01+0.02i,5000,1)).alive);
        end

        function receiverWithOnlyOneOfIandQWorkingIsDead(tc)
            n = tc.noise(20000, -60, 9);
            tc.verifyFalse(usrptest.checkSamples(complex(real(n), 0)).alive);
        end

        function quietNoiseIsAlive(tc)
            x = tc.noise(20000, -80, 10); q = 2^-15;            % as a 16-bit radio delivers it
            s = usrptest.checkSamples(round(x/q)*q);
            tc.verifyTrue(s.alive);
            tc.verifyEqual(s.level, -80, 'AbsTol', 1);
        end

        function clippingIsReported(tc)
            x = tc.tone(20000, 1e6, 1e5, 6);                   % twice full scale
            x = complex(max(min(real(x),1),-1), max(min(imag(x),1),-1));
            tc.verifyGreaterThan(usrptest.checkSamples(x).clipped, 0.1);
            tc.verifyEqual(usrptest.checkSamples(tc.tone(20000,1e6,1e5,-10)).clipped, 0);
        end

        % ---- gain steps ----
        function gainThatWorksHasSlopeOne(tc)
            g = usrptest.fitGain([20 30 40 50], [-70 -60.4 -49.8 -40.1]);
            tc.verifyEqual(g.slope, 1, 'AbsTol', 0.03);
            tc.verifyLessThan(g.worst, 0.6);
        end

        function gainThatDoesNothingIsCaught(tc)
            tc.verifyEqual(usrptest.fitGain([20 30 40 50], [-60 -60 -60 -60]).slope, 0, 'AbsTol', 1e-9);
        end

        function oneBadGainStepIsCaught(tc)
            tc.verifyGreaterThan(usrptest.fitGain([20 30 40 50], [-70 -60 -58 -40]).worst, 5);
        end
    end
end
