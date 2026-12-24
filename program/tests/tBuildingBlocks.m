classdef tBuildingBlocks < BenchTest
    % The two radio wrappers, above all the promise that a transmitter goes off.
    properties, b210 = struct('platform','B210','serial','SIM30AD2D5','isTwinRX',false), end
    methods (TestMethodSetup)
        function freshBench(~), VirtualBench.current(VirtualBench('only_b210')); end
    end
    methods
        function tx = transmitter(tc)
            s = usrp_test_settings; s.settle = 0.05; s.setupTime = 0; s.startWait = 1;
            tx = usrptest.Transmitter(tc.b210, 1e6, 2.45e9, [1 2], s);
        end
    end
    methods (Test)
        function driverMessagesGoToTheLogNotToTheBlackWindow(tc)
            VirtualBench.current(VirtualBench('no_radios')); log = usrptest.Results('virtual'); %#ok<NASGU>
            [text, found] = evalc('usrptest.search(log, ''192.168.10.2'')');
            tc.verifyEmpty(text); tc.verifyEqual(found.Status, 'Not responding');
            tc.verifySubstring(strjoin(log.details), 'is not responding');
        end
        function tooMuchGainIsRefusedBeforeAnythingIsSent(tc)
            tx = tc.transmitter(); w = usrptest.makeTone(1e6, 1e5, 0.5); top = usrp_test_settings().maxTransmitGain;
            tc.verifyError(@() tx.start(1, w, top + 1), 'usrptest:power');
            tc.verifyError(@() tx.start(1, 1.2*w, 10), 'usrptest:power');
            tc.verifyEmpty(VirtualBench.current.OnAir);
        end
        function losingTheTransmitterSwitchesItOff(tc)
            tx = tc.transmitter(); tx.start(1, usrptest.makeTone(1e6, 1e5, 0.5), 30);
            tc.verifyNotEmpty(VirtualBench.current.OnAir);
            delete(tx);
            tc.verifyEmpty(VirtualBench.current.OnAir);
        end
        function receiveGainComesBackForTheNextSender(tc)
            rx = usrptest.Receiver(tc.b210, 1e6, 1, 2.45e9); usual = rx.gain;
            rx.setGain(5); rx.resetGain();
            tc.verifyEqual(rx.gain, usual); rx.close();
        end
    end
end
