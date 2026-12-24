function found = search(log, varargin)
%SEARCH findsdru, with its messages in the log file instead of the black window.
%   The driver warns at length when nobody answers at an address.
[said, found] = evalc('findsdru(varargin{:})');
said = strtrim(strrep(said, 'Checking radio connections...', ''));
if ~isempty(said), log.keep('messages while searching', said); end
end
