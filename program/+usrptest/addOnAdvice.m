function t = addOnAdvice(installed, addOn)
%ADDONADVICE What to do when MATLAB cannot open a type of radio.
%   Both USRP add-ons use the same function names. If the right one is
%   installed and still does not work, MATLAB may be using the other one's.
if any(contains(installed, addOn))
    t = ['The add-on "' addOn '" is installed, but this MATLAB cannot open the radio with it. It may be using the version ' ...
        'of the other USRP add-on. The _log.txt file next to the report shows which one is used.'];
else
    t = ['Install the add-on "' addOn '" (Home > Add-Ons).'];
    if contains(addOn, 'NI USRP'), t = [t usrptest.keepImage]; end
end
end
