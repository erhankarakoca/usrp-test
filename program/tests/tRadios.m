classdef tRadios < matlab.unittest.TestCase
    % Recognising radios and choosing clock settings that the hardware accepts.

    methods (TestClassSetup)
        function onPath(tc)
            program = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(program));
        end
    end

    methods (Static)
        function r = found(platform, ip, serial)
            r = struct('Platform',platform,'IPAddress',ip,'SerialNum',serial,'Status','Success');
        end
        function t = x310Probe(product, board)
            t = sprintf(['[INFO] [UHD] Win32; Microsoft Visual C++ version 14.2; Boost_108100; UHD_4.6.0.0-vendor\n' ...
                '[INFO] [X300] X300 initialization sequence...\n[INFO] [X300] Maximum frame size: 1472 bytes.\n' ...
                '|       Device: X-Series Device\n|   |       Mboard: X310\n|   |   revision: 11\n|   |   product: %d\n' ...
                '|   |   serial: 31AB001\n|   |   FW Version: 6.1\n|   |   FPGA Version: 39.2\n' ...
                '|   |   Time sources:  internal, external, gpsdo\n' ...
                '|   |     RX Dboard: 0/Radio#0\n|   |   |       ID: %s\n|   |   |   |       Antennas: RX1, RX2\n'], product, board);
        end
    end

    methods (Test)
        function ni2955IsNamedAndNeverAskedToTransmit(tc)
            r = usrptest.describeRadio(tc.found('X310','192.168.10.2','31AB001'), tc.x310Probe(30960,'TwinRX Rev C (0x0095)'));
            tc.verifySubstring(r.model, '2955');
            tc.verifyTrue(r.isTwinRX);
            tc.verifyEqual(r.txChannels, 0);
            tc.verifyEqual(r.rxChannels, 4);
            tc.verifyEqual(r.address, '192.168.10.2');
        end

        function otherX310WithTwinRxIsNotCalledA2955(tc)
            r = usrptest.describeRadio(tc.found('X310','192.168.10.2','31AB001'), tc.x310Probe(30818,'TwinRX Rev C (0x0095)'));
            tc.verifyFalse(contains(r.model, '2955'));
            tc.verifyEqual(r.txChannels, 0);
            tc.verifyEqual(r.rxChannels, 4);
        end

        function x310WithTransceiverCardIsNotTreatedAsTwinRx(tc)
            r = usrptest.describeRadio(tc.found('X310','192.168.10.2','31AB001'), tc.x310Probe(30818,'UBX-160 v2 (0x007e)'));
            tc.verifyFalse(r.isTwinRX);
            tc.verifyEqual(r.rxChannels, 2);
        end

        function b210ReportsItsUsbSpeed(tc)
            log = sprintf('[INFO] [B200] Detected Device: B210\n[INFO] [B200] Operating over USB %d.\n|   |       Mboard: B210\n', 3);
            r = usrptest.describeRadio(tc.found('B210','','30AD2D5'), log);
            tc.verifySubstring(r.model, 'B210');
            tc.verifyEqual([r.rxChannels r.txChannels r.usb], [2 2 3]);
            r = usrptest.describeRadio(tc.found('B210','','30AD2D5'), strrep(log,'USB 3','USB 2'));
            tc.verifyEqual(r.usb, 2);
        end

        function unreadableProbeStillGivesAUsableRadio(tc)
            r = usrptest.describeRadio(tc.found('B210','','30AD2D5'), '');
            tc.verifyEqual([r.rxChannels r.txChannels r.usb], [2 2 0]);   % 0 = unknown
        end

        function x310WithUnreadableProbeIsTreatedAsA2955(tc)
            r = usrptest.describeRadio(tc.found('X310','192.168.10.2','31AB001'), '');
            tc.verifyEqual([r.rxChannels r.txChannels], [4 0]);      % never told to transmit
        end

        function b210ClocksStayInsideTheHardwareLimits(tc)
            % rate, expected clock, expected divider (worked out by hand)
            want = [ 1e6  20e6 20;  5e6 20e6 4;  10e6 40e6 4;  20e6 40e6 2;  25e6 50e6 2;  40e6 40e6 1;  50e6 50e6 1];
            for k = 1:size(want,1)
                [mcr, d] = usrptest.b210Clock(want(k,1));
                tc.verifyEqual([mcr d], want(k,2:3));
            end
        end

        function b210RefusesARateItCannotDo(tc)
            tc.verifyError(@() usrptest.b210Clock(80e6), 'usrptest:rate');
        end

        function sameRadioOnTwoCablesIsListedOnce(tc)
            f = [tc.found('X310','192.168.10.2','31AB001') tc.found('X310','192.168.40.2','31AB001') tc.found('B210','','30AD2D5')];
            u = usrptest.uniqueRadios(f);
            tc.verifyEqual({u.SerialNum}, {'31AB001','30AD2D5'});
            tc.verifyEqual(u(1).OtherAddresses, {'192.168.40.2'});
        end

        function radioWithoutSerialNumberIsKnownByItsAddress(tc)
            u = usrptest.uniqueRadios(tc.found('X310','192.168.10.2',''));
            tc.verifyEqual(u.Key, '192.168.10.2');
            both = [tc.found('X310','192.168.10.2','') tc.found('X310','192.168.10.2','31AB001')];
            tc.verifyEqual({usrptest.uniqueRadios(both).Key}, {'31AB001'});
            tc.verifyEqual({usrptest.uniqueRadios(both([2 1])).Key}, {'31AB001'});
        end
        function newestRadioAtAnAddressCounts(tc)
            f = [tc.found('X310','192.168.10.2','31AB001') tc.found('X310','192.168.10.2','31AB002')];    % the cable was moved
            tc.verifyEqual({usrptest.uniqueRadios(f).Key}, {'31AB002'});
        end
        function nothingPluggedInGivesAnEmptyList(tc)
            none = struct('Platform','','IPAddress','','SerialNum','','Status','No devices found');
            tc.verifyEmpty(usrptest.uniqueRadios(none));
            tc.verifyEmpty(usrptest.uniqueRadios([]));
        end

        % ---- advice about the Windows network adapter ----
        function gigabitAdapterWithTheUsualMtuGetsAdvice(tc)
            a = usrptest.parseAdapters(sprintf('10.0.0.7|1500|866.7 Mbps|Wi-Fi\r\n192.168.10.1|1500|1 Gbps|Ethernet 2\r\n'));
            tc.verifyEqual({a.ip}, {'10.0.0.7','192.168.10.1'});
            t = usrptest.adapterAdvice(a, '192.168.10.2', 'R2026a');
            tc.verifySubstring(t, '1498'); tc.verifySubstring(t, 'Ethernet 2');
        end
        function theUsualMtuIsFineForR2026b(tc)
            % MathWorks advises 1498 for R2026a and 1500 for R2026b
            a = usrptest.parseAdapters('192.168.10.1|1500|1 Gbps|Ethernet 2');
            tc.verifyEmpty(usrptest.adapterAdvice(a, '192.168.10.2', 'R2026b'));
            a = usrptest.parseAdapters('192.168.10.1|9000|1 Gbps|Ethernet 2');
            tc.verifySubstring(usrptest.adapterAdvice(a, '192.168.10.2', 'R2026b'), 'advises 1500');
            tc.verifySubstring(usrptest.adapterAdvice(a, '192.168.10.2', 'R2026a'), 'advises 1498');
        end
        function correctAdaptersGetNoAdvice(tc)
            a = usrptest.parseAdapters(sprintf('192.168.10.1|1498|1 Gbps|Ethernet 2\n192.168.40.1|9000|10 Gbps|Ethernet 3\n'));
            for release = {'R2026a','R2026b'}
                tc.verifyEmpty(usrptest.adapterAdvice(a, '192.168.10.2', release{1}));
                tc.verifyEmpty(usrptest.adapterAdvice(a, '192.168.40.2', release{1}));
            end
        end
        function tenGigabitAdapterWithoutJumboFramesGetsAdvice(tc)
            a = usrptest.parseAdapters('192.168.40.1|1500|10 Gbps|Ethernet 3');
            for release = {'R2026a','R2026b'}, tc.verifySubstring(usrptest.adapterAdvice(a, '192.168.40.2', release{1}), '9000'); end
        end
        function unknownAdaptersGetNoAdvice(tc)
            tc.verifyEmpty(usrptest.adapterAdvice(usrptest.parseAdapters('some error text'), '192.168.10.2', 'R2026a'));
        end
        function missing2955IsExplainedByTheAdapterAddress(tc)
            a = usrptest.parseAdapters('10.0.0.7|1500|866.7 Mbps|Wi-Fi');
            tc.verifySubstring(usrptest.missing2955Advice(a), '192.168.10.1');
            a = usrptest.parseAdapters('192.168.10.1|1498|1 Gbps|Ethernet 2');
            tc.verifySubstring(usrptest.missing2955Advice(a), 'firewall');      % the address is fine, look elsewhere
        end

        % ---- the FPGA image on a 2955 is not ours to change ----
        function imageThatDoesNotFitIsExplainedWithoutFalseHope(tc)
            error39 = 'RuntimeError: Expected FPGA compatibility number 39.0, but got 38.1:\nThe FPGA image on your device is not compatible with this host code build.';
            t = usrptest.imageAdvice('X310', error39);
            for want = {'38.1','39.0','R2026a and R2026b','README.txt'}, tc.verifySubstring(t, want{1}); end
            tc.verifyFalse(contains(t, 'press'), 'Both releases need the same image, so the other one cannot help.');
            tc.verifySubstring(usrptest.imageAdvice('X310', 'no numbers in here'), 'README.txt');
        end
        function otherReleaseIsOfferedWithTheRightKey(tc)
            % the start file always takes R2026a by itself, and Y always means the other one
            tc.verifySubstring(usrptest.otherRelease('R2026b','Y'), 'press Y');
            t = usrptest.otherRelease('R2026a','N'); tc.verifySubstring(t, 'R2026a'); tc.verifySubstring(t, 'press N');
            tc.verifyEmpty(usrptest.otherRelease('',''));
        end
        function installingTheAddOnMustNotEndWithANewImage(tc)
            for2955 = 'Wireless Testbench Support Package for NI USRP Radios'; forB210 = 'Communications Toolbox Support Package for USRP Radio';
            tc.verifySubstring(usrptest.addOnAdvice({}, for2955), 'close that window');
            tc.verifyFalse(contains(usrptest.addOnAdvice({}, forB210), 'close that window'), 'The B210 needs its setup for the USB driver.');
        end
        function b210WithTheWrongFirmwareIsOnlyPluggedInAgain(tc)
            t = usrptest.imageAdvice('B210', '');
            tc.verifySubstring(t, 'Unplug it'); tc.verifyFalse(contains(t, 'image'));
        end
        function noAdviceEverAsksForANewImage(tc)
            % a cable or address fault must not end with a new image on a radio that worked
            near = usrptest.parseAdapters('192.168.10.1|1498|1 Gbps|Ethernet 2'); far = usrptest.parseAdapters('10.0.0.7|1500|866.7 Mbps|Wi-Fi');
            for t = {usrptest.missing2955Advice(near), usrptest.missing2955Advice(far), usrptest.missing2955Advice(near([])), ...
                    usrptest.imageAdvice('X310',''), usrptest.addOnAdvice({}, 'Wireless Testbench Support Package for NI USRP Radios')}
                tc.verifyFalse(contains(t{1}, {'radioSetup','Radio Setup','sdruload','load the image'}), t{1});
            end
        end
        function theProgramNeverLoadsAnImage(tc)
            program = fileparts(fileparts(which('usrptest.Bench')));
            files = [dir(fullfile(program,'*.m')); dir(fullfile(program,'+usrptest','*.m')); dir(fullfile(fileparts(program),'RUN_*'))];
            tc.assertGreaterThan(numel(files), 30);
            for f = files.'
                t = fileread(fullfile(f.folder, f.name));
                tc.verifyEmpty(regexpi(t, 'sdruload|radioSetup|image_loader|radioConfigurations', 'match'), f.name);
            end
        end
        function installedButUnusableAddOnIsNotCalledMissing(tc)
            name = 'Wireless Testbench Support Package for NI USRP Radios';
            tc.verifySubstring(usrptest.addOnAdvice({'Some Toolbox'}, name), 'Install the add-on');
            t = usrptest.addOnAdvice({'Some Toolbox', name}, name);
            tc.verifySubstring(t, 'is installed'); tc.verifySubstring(t, '_log.txt');
            tc.verifyFalse(contains(t, 'nstall the add-on'));
        end
        function unconverted2955IsMentionedWhenNoneIsFound(tc)
            a = usrptest.parseAdapters('192.168.10.1|1498|1 Gbps|Ethernet 2');
            tc.verifySubstring(usrptest.missing2955Advice(a), 'LabVIEW');
        end
        function usrpsOnTheUsbBusAreCountedOnce(tc)
            usb = sprintf(['USB\\\\VID_2500&PID_0020\\\\30AD2D5|OK|B210\r\nUSB\\\\VID_2500&PID_0020&MI_00\\\\6&1|OK|B210 part\r\n' ...
                'USB\\\\VID_3923&PID_7814\\\\312A3B|OK|NI 2901\r\nUSB\\\\VID_3923&PID_7166\\\\01|OK|NI DAQ\r\n']);
            tc.verifyEqual(usrptest.usrpsOnUsb(usb), 2);        % one B210, one NI-2901; not the DAQ card
            tc.verifyEqual(usrptest.usrpsOnUsb(''), 0);
        end
        function b210SeenByWindowsButNotByMatlabMeansDriver(tc)
            usb = sprintf('USB\\VID_2500&PID_0020\\30AD2D5|Error|WestBridge\r\n');
            tc.verifySubstring(usrptest.missingB210Advice(usb), 'driver');
            tc.verifyFalse(contains(usrptest.missingB210Advice(usb), 'another program'));
            fine = strrep(usb, '|Error|', '|OK|');               % the driver works, so somebody else is using the radio
            tc.verifySubstring(usrptest.missingB210Advice(fine), 'another program');
            tc.verifySubstring(usrptest.missingB210Advice(''), 'USB');
            tc.verifyFalse(contains(usrptest.missingB210Advice(''), 'driver'));
        end

        function clockDistributorIsNotARadio(tc)
            tc.verifyEmpty(usrptest.uniqueRadios(tc.found('Octoclock/CDA-2990','192.168.10.3','33AED63')));
        end
    end
end
