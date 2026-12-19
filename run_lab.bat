@echo off
if exist "%~dp0godot_path.local.bat" call "%~dp0godot_path.local.bat"
if not defined GODOT set "GODOT=godot"
start "" "%GODOT%" --path "%~dp0." res://prototypes/life_generator/main.tscn
