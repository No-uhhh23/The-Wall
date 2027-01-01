@echo off
setlocal
title Starting...
rem Plays the newest version of The Wall. Its own copy of the game lives in "game" beside this file, so the project
rem in Documents is never touched. Saves are where they always were (AppData\Roaming\Godot\app_userdata\The Wall).
cd /d "%~dp0"
set "HERE=%cd%"
set "GIT=C:\Program Files\Git\cmd\git.exe"
set "ENGINE=%HERE%\engine\TheWall.exe"
set "GAME=%HERE%\game"
rem ENGINE gets a new version ready. The game itself runs on Godot's engine for finished games, which is faster but
rem can't do that, and has to stand beside project.godot. A file named "old engine.txt" here goes back to ENGINE.
set "FAST=TheWallFast.exe"
set "GIT_TERMINAL_PROMPT=0"
set "NET=-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=20"

rem Never change the files of a game that is being played, and never play twice on the same saves.
tasklist /FI "IMAGENAME eq TheWall.exe" 2>nul | find /I "TheWall.exe" >nul
if not errorlevel 1 goto running
tasklist /FI "IMAGENAME eq %FAST%" 2>nul | find /I "%FAST%" >nul
if not errorlevel 1 goto running
tasklist /FI "IMAGENAME eq Godot*" /FI "WINDOWTITLE eq The Wall*" 2>nul | find /I "Godot" >nul
if not errorlevel 1 goto running

if not exist "%GIT%" goto offline
if not exist "%GAME%\.git" goto broken
set "DONE="
if exist prepared.txt set /p DONE=<prepared.txt
echo Looking for a newer version of The Wall...
"%GIT%" -C "%GAME%" %NET% fetch --depth 1 --progress origin main
if errorlevel 1 goto offline
"%GIT%" -C "%GAME%" reset -q --hard FETCH_HEAD
if errorlevel 1 goto broken
:ready
if not exist "%GAME%\project.godot" goto broken
set "NOW="
for /f "delims=" %%A in ('call "%GIT%" -C "%GAME%" rev-parse HEAD') do set "NOW=%%A"
if "%NOW%"=="%DONE%" goto play
echo Getting the new version ready. This takes a minute or two...
call :prepare
if not errorlevel 1 goto prepared
rem A second try carries on where the first stopped.
call :prepare
if not errorlevel 1 goto prepared
if "%DONE%"=="" goto not_ready
echo The new version couldn't be made ready, so this starts the one from last time.
"%GIT%" -C "%GAME%" reset -q --hard %DONE%
if errorlevel 1 goto not_ready
call :prepare
if errorlevel 1 goto not_ready
goto play
:prepared
>prepared.txt echo %NOW%
:play
echo.
if exist "%GIT%" "%GIT%" -C "%GAME%" --no-pager log -1 --date=format:"%%b %%d, %%H:%%M" --format="Starting The Wall, version of %%cd (%%h)"
if exist "%HERE%\old engine.txt" goto play_old
if not exist "%HERE%\engine\%FAST%" goto play_old
rem Copied again when it is missing or was cut short (compares the sizes).
set "WANT="
set "HAVE="
for %%A in ("%HERE%\engine\%FAST%") do set "WANT=%%~zA"
if exist "%GAME%\%FAST%" for %%A in ("%GAME%\%FAST%") do set "HAVE=%%~zA"
if not "%WANT%"=="%HAVE%" copy /y "%HERE%\engine\%FAST%" "%GAME%\%FAST%" >nul
if exist "%GAME%\%FAST%" for %%A in ("%GAME%\%FAST%") do set "HAVE=%%~zA"
if not "%WANT%"=="%HAVE%" goto play_old
start "" /D "%GAME%" "%GAME%\%FAST%"
exit /b 0
:play_old
start "" "%ENGINE%" --path "%GAME%"
exit /b 0

:prepare
start "" /wait /b "%ENGINE%" --headless --path "%GAME%" --import >prepare-log.txt 2>&1
rem A crash gives a negative number, so compare with 0.
if "%errorlevel%"=="0" exit /b 0
exit /b 1

:offline
echo.
echo Couldn't check for updates. Starting the version that is already here.
if not exist "%GAME%\project.godot" goto broken
if not exist "%GIT%" goto play
goto ready
:running
echo The Wall is already open. Close it first, then click this again.
goto stop
:not_ready
echo.
echo The game couldn't be made ready. Click this again to retry. If it keeps
echo happening, tell Claude; the details are in prepare-log.txt.
goto stop
:broken
echo.
echo The game files couldn't be updated. Check that there is 8 GB of free space, then
echo click this again. If it keeps happening, tell Claude.
:stop
echo.
pause
exit /b 1
