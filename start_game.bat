@echo off
setlocal
cd /d "%~dp0"
python tools\launch.py %*
set "launch_result=%errorlevel%"
if not "%launch_result%"=="0" pause
exit /b %launch_result%
