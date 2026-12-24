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

set "MATLAB_EXE="
rem 1. the usual place
for %%R in (R2026a R2026b R2027a R2027b) do if not defined MATLAB_EXE if exist "%ProgramFiles%\MATLAB\%%R\bin\matlab.exe" set "MATLAB_EXE=%ProgramFiles%\MATLAB\%%R\bin\matlab.exe"
rem 2. installed somewhere else: ask the registry (26.1 is R2026a)
for %%V in (26.1 26.2 27.1 27.2) do if not defined MATLAB_EXE call :registry %%V
rem 3. any MATLAB on the search path
if not defined MATLAB_EXE for /f "delims=" %%M in ('where matlab.exe 2^>nul') do if not defined MATLAB_EXE set "MATLAB_EXE=%%M"
if not defined MATLAB_EXE goto nomatlab

echo Starting "%MATLAB_EXE%"
echo This takes a moment. Then a window opens and shows every radio with its
echo serial number and what the test is doing.
echo.
echo Keep this black window open. Closing it ends the test; the report is kept.
"%MATLAB_EXE%" -batch "cd(getenv('USRP_PROGRAM')); exit(run_usrp_test(getenv('USRP_MODE')).exitCode)"
set "CODE=%ERRORLEVEL%"
goto done

:registry
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\MathWorks\MATLAB\%1" /v MATLABROOT 2^>nul ^| findstr MATLABROOT') do if exist "%%B\bin\matlab.exe" set "MATLAB_EXE=%%B\bin\matlab.exe"
goto :eof

:nofolder
echo The "program" folder is missing. Copy the whole USRP_Test folder, not only this file.
echo If it is inside a ZIP file, extract the ZIP first.
set "CODE=3"
goto done

:nomatlab
echo MATLAB R2026a was not found on this computer.
echo If it is installed in an unusual place, add its "bin" folder to the PATH and try again.
set "CODE=3"
goto done

:done
echo.
echo You can close this window now.
pause >nul
popd
exit /b %CODE%
