@echo off
setlocal
cd /d "%~dp0"
title Setting up The Wall
if exist "The Wall.pck" goto check
set "P1=wall-part-1.bin"
set "P2="
set "P3="
for %%D in ("." ".." "..\The Wall part 2" "..\The Wall part 3" "The Wall part 2" "The Wall part 3") do (
  if exist "%%~D\wall-part-2.bin" set "P2=%%~D\wall-part-2.bin"
  if exist "%%~D\wall-part-3.bin" set "P3=%%~D\wall-part-3.bin"
)
if not exist "%P1%" goto missing
if not defined P2 goto missing
if not defined P3 goto missing
echo Putting the game together. This takes about a minute...
copy /b "%P1%"+"%P2%"+"%P3%" "The Wall.pck" >nul
if errorlevel 1 goto bad
:check
for %%F in ("The Wall.pck") do if not "%%~zF"=="@SIZE@" goto bad
del "wall-part-1.bin" 2>nul
if defined P2 del "%P2%" 2>nul
if defined P3 del "%P3%" 2>nul
echo.
echo Done. From now on, just double-click "The Wall.exe".
echo.
pause
exit /b 0
:missing
echo.
echo A part is missing. Unzip "The Wall.zip", "The Wall part 2.zip" and "The Wall part 3.zip"
echo in the same place (right-click each one, "Extract All"), then run this again.
echo.
pause
exit /b 1
:bad
del "The Wall.pck" 2>nul
echo.
echo The game file didn't come out whole. Check that there is 3 GB of free space, download
echo and unzip the three parts again, then run this again.
echo.
pause
exit /b 1
