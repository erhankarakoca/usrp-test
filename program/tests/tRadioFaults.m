classdef tRadioFaults < BenchTest
    % Radios that answer but do not work properly. Each fault must be pinned on
    % the right radio and channel, and the healthy radios must still pass.
    methods (Test)
        function deadTransmitChannel(tc)
            r = tc.bench('dead_tx');
            tc.verifyEqual(tc.status(r,tc.B1,'Transmit',2), 'FAIL');
            tc.verifyEqual(tc.status(r,tc.B1,'Transmit',1), 'PASS');
            tc.passes(r, {tc.R1,tc.R2,tc.B2});
        end
        function deadTransmitterIsNotRescuedByWifi(tc)
            r = tc.bench('dead_tx_busy_wifi');
            tc.verifyEqual({tc.status(r,tc.B1,'Transmit',1) tc.status(r,tc.B1,'Transmit',2)}, {'FAIL','FAIL'});
            tc.passes(r, {tc.R1,tc.R2,tc.B2});
        end
        function deadReceiveChannel(tc)
            r = tc.bench('dead_rx');
            tc.verifyEqual(tc.status(r,tc.R1,'Receive',3), 'FAIL');
            tc.verifyEqual({tc.status(r,tc.R1,'Receive',1) tc.status(r,tc.R1,'Receive',2) tc.status(r,tc.R1,'Receive',4)}, {'PASS','PASS','PASS'});
            tc.passes(r, {tc.R2,tc.B1,tc.B2});
        end
        function missingAntennaIsPointedOut(tc)
            r = tc.bench('no_antenna');                       % 38 dB weaker than its neighbours
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength',2), 'FAIL');
            tc.verifySubstring(tc.notes(r,tc.R1,'FAIL'), 'antenna');
            tc.verifyFalse(contains(r.text, ' -4 dB above') || contains(r.text, ', -'), 'Negative "above the noise" is confusing.');
            tc.verifyFalse(contains(strjoin({r.entries.note}), 'band is missing'));     % the antenna is, not the band
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength',1), 'PASS');
        end
        function deadSenderDoesNotHideAMissingAntenna(tc)
            r = tc.bench('no_antenna_and_dead_sender');
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength',2), 'FAIL');
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength',1), 'PASS');
        end
        function poorAntennaIsAWarning(tc)
            r = tc.bench('poor_antenna');                     % 25 dB weaker: works, but look at it
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength',2), 'WARN');
            tc.verifySubstring(r.text, 'RESULT: PASS with');
        end
        function radioWithoutAnyAntennaDoesNotSimplyPass(tc)
            r = tc.bench('bare_2955');                        % all inputs equally weak, so no neighbour to compare with
            tc.verifyTrue(ismember(tc.status(r,tc.R1,'Signal strength'), {'WARN','FAIL'}));
            tc.verifySubstring(tc.notes(r,tc.R1,'WARN'), 'too weak to measure the bandwidth');
            tc.verifyFalse(contains(strjoin({r.entries.note}), 'band is missing'));
            tc.passes(r, {tc.R2,tc.B1,tc.B2});
        end
        function traceOfASignalIsNotAWorkingTransmitter(tc)
            r = tc.bench('weak_tx');
            tc.verifyEqual({tc.status(r,tc.B1,'Transmit',1) tc.status(r,tc.B1,'Transmit',2)}, {'PASS','FAIL'});
            tc.passes(r, {tc.R1,tc.R2,tc.B2});
        end
        function transmitterThatFailsInTheBackgroundIsStartedAgain(tc)
            % R2026a says that it transmits, although nothing goes on air
            for scenario = {'start_fails_silently','dies_while_sending_wide'}
                r = tc.bench(scenario{1}); tc.passes(r, {tc.B1,tc.R1}); tc.verifyEqual(r.overall, 'PASS', scenario{1});
                tc.verifySubstring(strjoin(r.results.details), 'started again');
            end
        end
        function radioThatHasToSendFirstIsTestedThatWay(tc)
            % the example of MathWorks starts the transmitter before the receiver of the same radio
            r = tc.bench('must_send_first'); tc.passes(r, {tc.B1,tc.R1}); tc.verifyEqual(r.overall, 'PASS', r.text);
            r = tc.bench('must_send_first_alone'); tc.passes(r, {tc.B1}); tc.verifyEqual(r.overall, 'PASS', r.text);
        end
        function reasonIsShownIfATransmitterNeverStarts(tc)
            r = tc.bench('never_starts');
            tc.verifyEqual(tc.status(r,tc.B1,'Transmit'), 'FAIL'); tc.verifySubstring(tc.notes(r,tc.B1,'FAIL'), 'the USB transfer failed');
            tc.verifyFalse(contains(tc.notes(r,tc.B1,'FAIL'), 'antenna'), 'The antenna has nothing to do with it.'); tc.passes(r, {tc.R1});
        end
        function movingPeopleDoNotMakeARadioFaulty(tc)
            r = tc.bench('restless_people');
            tc.verifyEqual(tc.status(r,tc.R1,'Signal strength'), 'WARN'); tc.verifySubstring(tc.notes(r,tc.R1,'WARN'), 'People'); tc.passes(r, {tc.B1});
        end
        function oneLostBurstIsForgiven(tc)
            r = tc.bench('lost_burst'); tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
        end
        function senderThatCannotSendFastIsNotBlamedOnTheListener(tc)
            r = tc.bench('wide_sender_fails');
            tc.verifyEqual(tc.status(r,tc.B1,'Transmit'), 'FAIL');
            tc.passes(r, {tc.R1,tc.R2,tc.B2});    % the other B210 takes over as sender
        end
        function transmitterThatDoesNotStopEndsTheTestWithAWarningToUnplugIt(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario="stuck_on", Folder=out, Show=false)');
            tc.verifyEqual(r.overall, 'FAIL');
            tc.verifySubstring(strjoin({r.entries.note},' '), 'nplug');
            tc.verifyFalse(any(strcmp({r.radios.verdict}, 'PASS')), 'Nothing was finished, so nothing may pass.');
        end
        function transmitterThatDoesNotStopLaterIsNoticedToo(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; %#ok<NASGU>
            [~, r] = evalc('run_usrp_test("virtual", Scenario="stuck_later", Folder=out, Show=false)');
            tc.verifyEqual(r.overall, 'FAIL');
            tc.verifySubstring(strjoin({r.entries.note},' '), 'nplug');
        end
        function radioThatDeliversNothing(tc)
            r = tc.bench('silent');
            tc.verifyEqual(tc.status(r,tc.B2,'Receive'), 'FAIL');
            tc.passes(r, {tc.R1,tc.R2,tc.B1});
        end
        function gainControlThatDoesNothing(tc)
            r = tc.bench('stuck_gain');
            tc.verifyEqual(tc.status(r,tc.B2,'Signal strength'), 'FAIL');
            tc.passes(r, {tc.R1,tc.R2,tc.B1});
        end
        function halfOfTheBandMissing(tc)
            r = tc.bench('half_band');
            tc.verifyEqual(tc.status(r,tc.R2,'Bandwidth'), 'FAIL');
            tc.passes(r, {tc.R1,tc.B1,tc.B2});
        end
        function clockFarOffIsReportedOnThatRadioOnly(tc)
            r = tc.bench('clock_off');
            tc.verifyEqual(tc.status(r,tc.B2,'Transmit'), 'WARN');
            tc.verifySubstring(tc.notes(r,tc.B2,'WARN'), 'ppm');
            tc.passes(r, {tc.R1,tc.R2,tc.B1});
        end
        function clockOfA2955IsNotJudgedByItself(tc)
            r = tc.bench('clock_2955');                      % two radios: only their difference is known
            for s = {tc.B1, tc.R1}
                tc.verifySubstring(tc.notes(r,s{1},'WARN'), '34 ppm');
                tc.verifySubstring(tc.notes(r,s{1},'WARN'), 'third radio');
            end
            tc.verifySubstring(tc.notes(r,tc.R1,'WARN'), tc.B1);
        end
        function clockOfA2955IsReportedOnTheRightRadio(tc)
            r = tc.bench('clock_2955_two_b210');
            tc.verifySubstring(tc.notes(r,tc.R1,'WARN'), 'ppm'); tc.passes(r, {tc.B1,tc.B2});
        end
        function twoB210sWithDifferentClocksShowTheFullDifference(tc)
            r = tc.bench('clock_two_b210');
            for s = {tc.B1, tc.B2}, tc.verifySubstring(tc.notes(r,s{1},'WARN'), '34 ppm'); end
        end
        function oneFailedStartIsForgivenButLogged(tc)
            r = tc.bench('start_fails_once'); tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
            tc.verifySubstring(strjoin(r.results.details), 'sendData_c');
        end
        function receiverIsNotOpenedWhileTheTransmitterIsBeingSetUp(tc)
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder; %#ok<NASGU>
            s = usrp_test_settings; s.waitForNext = 0; s.setupTime = 0.8; %#ok<STRNU>  the simulated radio needs 0.7 s
            [~, r] = evalc('run_usrp_test("virtual", Scenario="slow_setup", Folder=out, Show=false, Settings=s)');
            tc.passes(r, {tc.B1});
            tc.verifyFalse(contains(strjoin(r.results.details), 'being set up'));
        end
        function transmitGainThatNeedsAReleaseIsNoFault(tc)
            r = tc.bench('lazy_gain');                       % a driver habit, not a broken radio
            tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
        end
        function someoneWalkingPastDoesNotFailARadio(tc)
            r = tc.bench('passer_by');
            tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
        end
        function failingTransmitterIsNotBlamedOnTheListener(tc)
            r = tc.bench('tx_crash');
            tc.verifyEqual(tc.status(r,tc.B1,'Transmit'), 'FAIL');
            tc.passes(r, {tc.R1,tc.R2,tc.B2});
        end
        function signalNeverCheckedWithTheTransmitterOffDoesNotCount(tc)
            r = tc.bench('tx_crash'); L = r.results.links;
            tc.verifyFalse(any([L.heard] & isnan([L.drop])));
        end
        function brokenTransmitPathDoesNotFailTheOnly2955(tc)
            r = tc.bench('cut_tx');
            tc.verifyEqual({tc.status(r,tc.B1,'Transmit',1) tc.status(r,tc.B1,'Transmit',2)}, {'FAIL','FAIL'});
            tc.passes(r, {tc.R1});                            % public signals show that the 2955 is fine
        end
        function oneDriverHiccupIsForgivenButLogged(tc)
            r = tc.bench('hiccup'); tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
            tc.verifySubstring(strjoin(r.results.details), 'timeout while waiting for data');
        end
        function receiverSurvivesReleasingItsTransmitter(tc)
            r = tc.bench('release_breaks_rx'); tc.passes(r, {tc.R1,tc.R2,tc.B1,tc.B2});
        end
        function errorAboveTheRequiredSpeedOnlyLimitsTheSpeed(tc)
            r = tc.bench('crash_when_fast'); tc.passes(r, {tc.R2});
            tc.verifyEqual(r.radios(strcmp({r.radios.serial},tc.R2)).bestRate, 25e6);
        end
        function crashWhileTransmittingStopsTheTransmitterAndGoesOn(tc)
            r = tc.bench('crash_on_air');                    % bench() checks that nothing is left on air
            tc.verifyEqual(tc.status(r,tc.R1,'Receive'), 'FAIL');
            tc.passes(r, {tc.R2,tc.B1,tc.B2});
        end
    end
end
