classdef Recorder < handle
    % Stands in for the live window and keeps everything it would have shown.
    properties, shown = {}, end
    methods
        function show(obj, log), obj.shown{end+1} = usrptest.LiveView.describe(log); end
        function p = phases(obj), p = cellfun(@(d) d.phase, obj.shown, 'UniformOutput', false); end
        function d = first(obj, phase), d = obj.shown{find(strcmp(obj.phases, phase), 1)}; end
        function d = radio(~, d, serial), d = d.radios(strcmp({d.radios.serial}, serial)); end
    end
end
