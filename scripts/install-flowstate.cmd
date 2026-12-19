@echo off
setlocal
echo.
echo FlowState local installer
echo [1] Install the latest staged plain IPA
echo [2] Check signing expiry
echo [3] Verify local signing without installing
choice /c 123 /n /m "Select an action: "
if errorlevel 3 goto verify
if errorlevel 2 goto status
if errorlevel 1 goto install
goto done
:verify
python -I "%~dp0install-flowstate.py" --sign-only
goto done
:status
python -I "%~dp0install-flowstate.py" --status
goto done
:install
python -I "%~dp0install-flowstate.py"
:done
set "flowstateExit=%errorlevel%"
echo.
pause
exit /b %flowstateExit%
