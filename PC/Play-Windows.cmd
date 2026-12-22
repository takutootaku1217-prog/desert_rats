@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Hakobune - PC
pushd "%~dp0" || exit /b 1
if not exist "Hakobune\project.godot" goto missing_project
set "engine="
if not "%~1"=="" set "engine=%~f1"
if not defined engine if exist "Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" set "engine=%CD%\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not defined engine if exist "Godot_v4.7.2-stable_win64.exe" set "engine=%CD%\Godot_v4.7.2-stable_win64.exe"
if not defined engine if defined GODOT_4_7_2 set "engine=%GODOT_4_7_2%"
for %%G in (Godot_v4.7.2-stable_win64.exe godot4.exe godot.exe) do if not defined engine set "engine=%%~$PATH:G"
if not defined engine goto missing_engine
if not exist "%engine%" goto missing_engine
for %%G in ("%engine%") do set "engineName=%%~nxG"
if /i not "%engineName:~0,5%"=="godot" goto missing_engine
if /i not "%engineName:~-4%"==".exe" goto missing_engine
rem Keep the parent directory outside the nested shell. It may contain parentheses.
for %%G in ("%engine%") do set "engineFolder=%%~dpG"
pushd "%engineFolder%" || goto missing_engine
set "gv="
for /f "tokens=1" %%V in ('"".\%engineName%" --version"') do set "gv=%%V"
popd
if not "%gv:~0,6%"=="4.7.2." goto wrong_version
echo [1/2] Importing the PC artwork. First run may take a few minutes.
"%engine%" --headless --quiet --path "Hakobune" --import
if errorlevel 1 goto import_error
echo [2/2] Launching Hakobune. Press F1 in the game to return to the main menu.
"%engine%" --path "Hakobune"
if errorlevel 1 goto play_error
popd
exit /b 0

:missing_project
echo Extract the entire GitHub ZIP to a new folder and open PC\Play-Windows.cmd there.
goto fail

:missing_engine
echo Drag the extracted Godot_v4.7.2-stable_win64.exe onto Play-Windows.cmd
echo or put that official executable beside this file and double-click this file.
echo Manual start in Godot: open PC\Hakobune\project.godot and press F5.
goto fail

:wrong_version
echo Expected Godot 4.7.2. Detected version: %gv%
echo Drag the official Godot 4.7.2 executable onto Play-Windows.cmd.
goto fail

:import_error
echo Could not import the project. See the error above and check available disk space.
goto fail

:play_error
echo Could not start the game. Open PC\Hakobune\project.godot with Godot 4.7.2 to diagnose.
:fail
popd
pause
exit /b 1
