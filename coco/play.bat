@echo off
rem Run the CoCo version in XRoar.  Optional argument: machine (cocous, coco, coco2bus, cp400, mx1600)
set MACHINE=%1
if "%MACHINE%"=="" set MACHINE=cocous
set XROAR=%~dp0..\..\..\..\Tandy\TRS Color\xroar-1.13.1-w64
if not exist "%XROAR%\xroar.exe" (
    echo XRoar not found in "%XROAR%"
    pause
    exit /b 1
)
cd /d "%XROAR%"
start "" xroar.exe -machine %MACHINE% -ram 64 -rompath roms -run "%~dp0build\nights.bin"
