#!/bin/zsh
# Runs the test on simulated radios on a Mac. No USRP and no add-on needed.
cd "${0:a:h}/program" || { echo 'The "program" folder is missing. Copy the whole USRP_Test folder.'; exit 3 }
apps=(/Applications/MATLAB_R20*.app(N))
if (( ! $#apps )); then echo "MATLAB was not found in /Applications."; exit 3; fi
echo "Starting ${apps[-1]:t:r}. A window with the results opens in a moment."
export USRP_PROGRAM="$PWD" USRP_MODE=virtual
"${apps[-1]}/bin/matlab" -batch "cd(getenv('USRP_PROGRAM')); exit(run_usrp_test(getenv('USRP_MODE')).exitCode)"
