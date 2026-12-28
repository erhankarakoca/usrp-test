function text = readRadio(log, address)
%READRADIO What a 2955 says about itself, without opening it in MATLAB.
%   uhd_usrp_probe changes nothing on the radio. '' if nothing could be read.
%   A 2955 sometimes does not answer in time while it is being set up: ask again.
for attempt = 1:3
    if strcmp(log.mode, 'virtual'), text = probesdru(address);
    else
        if attempt > 1, pause(3); end
        try text = usrptest.uhdTool('uhd_usrp_probe', ['type=x300,addr=' address]);
        catch e, text = ''; log.keep(['reading ' address], e); return; end
    end
    log.keep(['uhd_usrp_probe ' address], text);
    if contains(text, {'FPGA Version','compatibility number','No devices found','claimed'}), return; end
end
end
