@echo off
rem 1001 Nights Adventure - level editor (opens in your web browser)
cd /d "%~dp0"
rem release packages bring their own Python (..\python)
if not exist "..\python\python.exe" goto syspython
"..\python\python.exe" editor\server.py %*
goto done
:syspython
where python >nul 2>nul
if errorlevel 1 goto trypy
python editor\server.py %*
goto done
:trypy
where py >nul 2>nul
if errorlevel 1 goto nopython
py -3 editor\server.py %*
goto done
:nopython
echo Python 3 was not found. Install it from https://www.python.org/downloads/
echo and then run:  python -m pip install pillow
:done
if errorlevel 1 pause
