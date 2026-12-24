classdef (Abstract) BenchTest < matlab.unittest.TestCase
    % Shared helpers: run the whole tool on a virtual bench and look up results.
    properties (Constant)
        B1 = 'SIM30AD2D5', B2 = 'SIM30AD2F1'        % the two simulated B210s
        R1 = 'SIM31AB0C7', R2 = 'SIM31AB0D2'        % the two simulated 2955s
        N1 = 'SIM3140A01'                           % a USRP this test does not cover
    end
    methods (TestClassSetup)
        function onPath(tc)
            program = fileparts(fileparts(mfilename('fullpath')));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fileparts(program)));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(program));
            tc.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(program,'virtual_radios')));
        end
    end
    methods
        function r = bench(tc, scenario, wait)
            % wait: minutes to wait for a further radio (0: stop after the first test)
            if nargin < 3, wait = 0; end
            s = usrp_test_settings; s.waitForNext = wait; %#ok<NASGU>
            out = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            [text, r] = evalc('run_usrp_test("virtual", Scenario=scenario, Folder=out, Show=false, Settings=s)');
            tc.verifyEmpty(VirtualBench.current.OnAir, 'A transmitter was left running.');
            r.text = text;
        end
        function s = status(~, r, serial, test, channel)
            e = r.entries(strcmp({r.entries.radio}, serial) & strcmp({r.entries.test}, test));
            if nargin > 4, e = e([e.channel] == channel); end
            s = usrptest.worst({e.status});
        end
        function n = notes(~, r, serial, status)
            e = r.entries(strcmp({r.entries.radio}, serial) & strcmp({r.entries.status}, status));
            n = strjoin([{e.note} {e.value}], ' | ');
        end
        function passes(tc, r, serials)
            for s = serials
                v = r.radios(strcmp({r.radios.serial}, s{1})).verdict;
                tc.verifyEqual(v, 'PASS', sprintf('%s: %s', s{1}, tc.notes(r, s{1}, v)));
            end
        end
    end
end
