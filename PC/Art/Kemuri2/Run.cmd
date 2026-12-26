@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Kemuriuro 31 - Current study
rem Unzip the package completely. Optional: drag the Godot 4.7.2 EXE onto Run.cmd.
pushd "%~dp0" || exit /b 1
set "bench=0"
if /I "%~1"=="--bench" goto perf
set "given=%~1"
goto locate
:perf
set "bench=1"
set "given=%~2"
:locate
if not exist "Lab\project.godot" goto absent
if not exist "Lab\Art\dot.zip" goto absent
if not exist "Lab\Current\Pages.json" goto absent
if not exist "Lab\Current\F7.ink" goto absent
if defined given goto godot
if exist "KemuriuroFlow.exe" goto shipped
if defined GODOT4 set "given=%GODOT4%"
if defined given goto godot
if exist "Godot_v4.7.2-stable_win64.exe" set "given=%CD%\Godot_v4.7.2-stable_win64.exe"
if defined given goto godot
for %%G in (Godot_v4.7.2-stable_win64.exe godot4.exe godot.exe) do if not defined given if not "%%~$PATH:G"=="" set "given=%%~$PATH:G"
if not defined given goto missing
:godot
if not exist "%given%" goto missing
echo Importing the separate Godot observation project. Use Godot 4.7.2.
echo Engine: "%given%"
start "" /wait "%given%" --headless --path "%CD%\Lab" --import
if errorlevel 1 goto bad
if "%bench%"=="1" goto measure
start "" "%given%" --path "%CD%\Lab"
goto launched
:shipped
if "%bench%"=="1" goto measure
start "" "%CD%\KemuriuroFlow.exe"
goto launched
:measure
echo Timing 98 cases. Keep the game visible until this command finishes.
echo The window may remain busy on some computers.
set "capture=%APPDATA%\hakobune-31-current-lab\Bench\Run-%RANDOM%-%RANDOM%"
if exist "%capture%" goto bad
if defined given goto editorbench
start "" /wait "%CD%\KemuriuroFlow.exe" --audio-driver Dummy --disable-vsync -- --bench --dest "%capture%" --frames 120 --warmup 24 --methods Floor,OldC,OldDirect,A,B,C,Light
goto check
:editorbench
start "" /wait "%given%" --path "%CD%\Lab" --audio-driver Dummy --disable-vsync -- --bench --dest "%capture%" --frames 120 --warmup 24 --methods Floor,OldC,OldDirect,A,B,C,Light
:check
if errorlevel 1 goto bad
if not exist "%capture%\Runs.csv" goto bad
if not exist "%capture%\Samples.csv" goto bad
if not exist "%capture%\Machine.json" goto bad
"%SystemRoot%\System32\findstr.exe" /c:"completed" "%capture%\Machine.json" >nul
if errorlevel 1 goto bad
echo See Runs.csv, Samples.csv and Machine.json in
echo "%capture%"
pause
:launched
popd
exit /b 0
:missing
echo Drag the Godot 4.7.2 EXE onto this CMD, or import Lab\project.godot and press F5.
goto quit
:absent
echo Extract the complete project first. Do not extract the four ZIPs inside Lab\Art.
goto quit
:bad
echo The run was not verified. Check that all files were extracted.
:quit
popd
pause
exit /b 1
