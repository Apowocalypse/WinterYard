@echo off
rem Starts the game; the first start of a version imports the models and textures. Needs Godot 4.7.1.
rem Keys: WASD, mouse, Shift run, Caps Lock slow walk, C crouch, 1-9 places, N dusk, L lights, E use, Esc menu, F1 settings, F11 full screen
setlocal
set "VERSION=2fff59e494ce"
if not defined GODOT set "GODOT=%ProgramFiles%\Godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%GODOT%" (
	echo Godot 4.7.1 not found. Set GODOT to the path of its .exe and start again.
	pause
	exit /b 1
)
findstr /x /c:"%VERSION%" "%~dp0.godot\import_ok" >nul 2>&1 && goto play
echo First start of this version: importing. This takes a few minutes.
start "" /wait "%GODOT%" --headless --path "%~dp0." --import
if not "%errorlevel%"=="0" (
	echo The import failed. Start again to repeat it.
	pause
	exit /b 1
)
(echo %VERSION%)> "%~dp0.godot\import_ok"
:play
start "" "%GODOT%" --path "%~dp0."
