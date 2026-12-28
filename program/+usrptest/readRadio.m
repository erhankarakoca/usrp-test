function text = readRadio(log, address)
%READRADIO What a 2955 says about itself, without opening it in MATLAB.
%   uhd_usrp_probe changes nothing on the radio. '' if nothing could be read.
if strcmp(log.mode, 'virtual'), text = probesdru(address);
else
    try text = usrptest.uhdTool('uhd_usrp_probe', ['type=x300,addr=' address]);
    catch e, text = ''; log.keep(['reading ' address], e); return; end
end
log.keep(['uhd_usrp_probe ' address], text);
end
