function found = search(log, address)
%SEARCH The radios that answer now: all of them, or the one at an address.
%   The driver's own search program is used and not findsdru, because MATLAB
%   must not touch a 2955 before its FPGA image is known. A 2955 is asked at its
%   address, since a firewall often blocks the answers to a call to everybody.
%   Radios that another program is using are left out.
if strcmp(log.mode, 'virtual')
    if nargin < 2, address = ''; end
    [said, found] = evalc('findsdru(address)');
    said = strtrim(strrep(said, 'Checking radio connections...', ''));
    if ~isempty(said), log.keep('messages while searching', said); end
    return
end
if nargin > 1, ask = {['type=x300,addr=' address]}; else, ask = {'type=b200', ['type=x300,addr=' char(log.address2955)]}; end
found = usrptest.parseFound('');
for a = ask
    text = usrptest.uhdTool('uhd_find_devices', a{1});
    if ~contains(text, {'UHD Device','No UHD Devices Found'}), error('usrptest:search', 'The driver could not search: %s', usrptest.oneLine(text)); end
    log.keepNew(['uhd_find_devices ' a{1}], text);
    found = [found usrptest.parseFound(text)]; %#ok<AGROW>
end
if isempty(found) && nargin > 1, found = struct('Platform','','IPAddress',address,'SerialNum','','Status','Not responding'); end
end
