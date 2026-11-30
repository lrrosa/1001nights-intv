@echo off
rem 1001 Nights Adventure - play the game in jzIntv (F1 quits)
cd /d "%~dp0"
set EXEC=jzintv\rom\miniexec.bin
set GROM=jzintv\rom\minigrom.bin
if exist exec.bin set EXEC=exec.bin
if exist grom.bin set GROM=grom.bin
start "1001 Nights" jzintv\bin\jzintv.exe -e %EXEC% -g %GROM% -z3 1001nights.rom
