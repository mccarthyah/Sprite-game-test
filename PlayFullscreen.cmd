@echo off
setlocal
if not defined GODOT_EXE set "GODOT_EXE=%~dp0..\godot-3d-character-creator\build\soldier-tests\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT_EXE%" set "GODOT_EXE=godot.exe"
"%GODOT_EXE%" --path "%~dp0." --fullscreen %*
exit /b %errorlevel%
