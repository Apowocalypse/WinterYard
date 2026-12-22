@echo off
rem Starts the yard; the first start imports the models and textures. Needs Godot 4.7.1.
rem Keys: WASD, mouse, Shift, 1-8 places, N dusk, L lights, E use, F1 debug menu, F11 full screen
setlocal
if not defined GODOT set "GODOT=C:\Program Files\Godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%GODOT%" (
	echo Godot 4.7.1 not found. Set GODOT to the path of its .exe and start again.
	pause
	exit /b 1
)
if exist "%~dp0.godot\import_ok" goto play
echo First start: importing. This takes a minute or two.
start "" /wait "%GODOT%" --headless --path "%~dp0." --import
if not "%errorlevel%"=="0" (
	echo The import failed. Start again to repeat it.
	pause
	exit /b 1
)
echo ok> "%~dp0.godot\import_ok"
:play
start "" "%GODOT%" --path "%~dp0."
