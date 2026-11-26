@echo off
rem Double-click to play the current version of the game (no build or server needed).
rem Runs the project straight from source with the Godot 4.7.2 editor binary.
set "GODOT=K:\Godot\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at %GODOT%
  echo Edit the GODOT line in this file to point at Godot_v4.7.2-stable_win64.exe.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
