@echo off
rem Tests every USRP that is connected to this computer. Just double-click this file.
rem It only finds MATLAB and starts it; the test itself is in the "program" folder.
setlocal EnableExtensions DisableDelayedExpansion
set "USRP_MODE=real"
if /i "%~1"=="virtual" set "USRP_MODE=virtual"
title USRP test (%USRP_MODE% radios)

pushd "%~dp0program"
if errorlevel 1 goto nofolder
if not exist "run_usrp_test.m" goto nofolder
set "USRP_PROGRAM=%CD%"

rem Look for MATLAB, R2026a first (its number in the registry is 26.1).
rem It is the only release that opens a USRP-2955; the others test B210s only.
set "MATLAB_EXE="
set "MATLAB_NAME="
set "OTHER_EXE="
set "USRP_OTHER_MATLAB="
set "USRP_OTHER_KEY=Y"
set "PROGRAMS=%ProgramFiles%"
if defined ProgramW6432 set "PROGRAMS=%ProgramW6432%"
call :look R2026a 26.1
call :look R2026b 26.2
call :look R2027a 27.1
call :look R2027b 27.2
rem or any MATLAB on the search path
if not defined MATLAB_EXE for /f "delims=" %%M in ('where matlab.exe 2^>nul') do if not defined MATLAB_EXE set "MATLAB_EXE=%%M"
if not defined MATLAB_EXE goto nomatlab
if not defined OTHER_EXE goto start

echo This computer has MATLAB %MATLAB_NAME% and %USRP_OTHER_MATLAB%. The test uses %MATLAB_NAME%.
choice /c YN /n /t 10 /d N /m "To test only B210s with %USRP_OTHER_MATLAB% instead, press Y within 10 seconds. "
if errorlevel 2 goto start
if not errorlevel 1 goto start
set "MATLAB_EXE=%OTHER_EXE%"
set "OTHER_EXE=%MATLAB_NAME%"
set "MATLAB_NAME=%USRP_OTHER_MATLAB%"
set "USRP_OTHER_MATLAB=%OTHER_EXE%"
set "USRP_OTHER_KEY=N"

:start
echo.
echo Starting "%MATLAB_EXE%"
echo This takes a moment. Then a window opens and shows every radio with its
echo serial number and what the test is doing.
echo.
echo Keep this black window open until you are done. Closing it ends the test.
echo Do not click into it. If everything stands still, press Esc here.
echo Make sure that the computer does not go to sleep during the test.
"%MATLAB_EXE%" -batch "cd(getenv('USRP_PROGRAM')); exit(run_usrp_test(getenv('USRP_MODE')).exitCode)"
set "CODE=%ERRORLEVEL%"
goto done

:look
rem %1 is the release: in the usual folder, or installed somewhere else and known to the registry
set "FOUND="
if exist "%PROGRAMS%\MATLAB\%1\bin\matlab.exe" set "FOUND=%PROGRAMS%\MATLAB\%1\bin\matlab.exe"
if not defined FOUND for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\MathWorks\MATLAB\%2" /v MATLABROOT /reg:64 2^>nul ^| findstr MATLABROOT') do if exist "%%B\bin\matlab.exe" set "FOUND=%%B\bin\matlab.exe"
if not defined FOUND goto :eof
if defined MATLAB_EXE goto second
set "MATLAB_EXE=%FOUND%"
set "MATLAB_NAME=%1"
goto :eof
:second
if defined OTHER_EXE goto :eof
set "OTHER_EXE=%FOUND%"
set "USRP_OTHER_MATLAB=%1"
goto :eof

:nofolder
echo The "program" folder is missing. Copy the whole USRP_Test folder, not only this file.
echo If it is inside a ZIP file, extract the ZIP first.
set "CODE=3"
goto done

:nomatlab
echo Neither MATLAB R2026a nor R2026b was found on this computer.
echo A USRP-2955 needs R2026a. B210s can be tested with either.
echo If it is installed in an unusual place, add its "bin" folder to the PATH and try again.
set "CODE=3"
goto done

:done
echo.
echo You can close this window now.
pause >nul
popd
exit /b %CODE%
