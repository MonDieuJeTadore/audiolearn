@echo off
setlocal enabledelayedexpansion

echo ========================================
echo Screenshot Renamer - PREVIEW MODE
echo ========================================
echo.
echo This script SHOWS what would happen
echo WITHOUT renaming any file.
echo.

REM Check if there are any Screenshot files
dir /b Screenshot_*.jpg >nul 2>&1
if errorlevel 1 (
    echo ERROR: No Screenshot_*.jpg files found in current directory!
    pause
    exit /b
)

REM ---- Find the highest existing step_NN.jpg number ----
set /a maxStep=0
for %%s in (step_*.jpg) do (
    set "name=%%~ns"
    set "num=!name:~5!"
    REM Keep only purely numeric suffixes (ignore e.g. step_01_old.jpg)
    echo !num!| findstr /r "^[0-9][0-9]*$" >nul
    if not errorlevel 1 (
        REM Remove leading zeros (otherwise 08 and 09 are read as octal)
        set "clean="
        for /f "tokens=* delims=0" %%n in ("!num!") do set "clean=%%n"
        if not defined clean set "clean=0"
        if !clean! gtr !maxStep! set /a maxStep=!clean!
    )
)
set /a counter=maxStep+1

if !maxStep! gtr 0 (
    echo Existing step files found. Highest number: !maxStep!
) else (
    echo No existing step_NN.jpg files found.
)
echo New files would start at step number: !counter!
echo.
echo Old Name                              --^>  New Name
echo ----------------------------------------------------------------

set /a total=0
for /f "delims=" %%f in ('dir /b /o:n Screenshot_*.jpg') do (
    set "padded=0!counter!"
    if !counter! geq 10 set "padded=!counter!"
    echo %%f  --^>  step_!padded!.jpg
    set /a counter+=1
    set /a total+=1
)

echo.
echo ========================================
echo Total files that would be renamed: !total!
echo ========================================
echo.
echo To actually rename the files, run:
echo   rename_screenshots.bat
echo.
pause
exit /b