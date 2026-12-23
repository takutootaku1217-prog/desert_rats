@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Kemuriuro 31 - Godot benchmark
pushd "%~dp0" || exit /b 1
if not exist "Kemuriuro.exe" goto source
if not exist "Lab\Art\dot.zip" goto bad
echo Measuring the 24 cases in the separate Godot window.
echo Keep the window visible until the test finishes. Normal playback is not timed.
start "" /wait ".\Kemuriuro.exe" --audio-driver Dummy -- --bench
if errorlevel 1 goto bad
if not exist "%APPDATA%\hakobune-31-isolated-lab\Inspection\bench.csv" goto bad
echo Done. See bench.csv, timings.csv and machine.json in
echo "%APPDATA%\hakobune-31-isolated-lab\Inspection"
popd
pause
exit /b 0

:source
echo This folder has source files. Open a terminal here and run:
echo godot --headless --path Lab --import
echo godot --path Lab -- --bench
popd
pause
exit /b 2

:bad
echo Measurement not verified. Extract the whole archive and check Lab\Art.
popd
pause
exit /b 1
