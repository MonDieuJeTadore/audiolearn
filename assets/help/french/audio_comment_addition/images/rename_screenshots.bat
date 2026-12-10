@echo off
setlocal enabledelayedexpansion

echo ========================================
echo Screenshot Renamer
echo ========================================
echo.

REM Check if there are any Screenshot files
dir /b Screenshot_*.jpg >nul 2>&1
if errorlevel 1 (
    echo ERROR: No Screenshot_*.jpg files found in current directory!
    echo Please run this script in the folder containing the screenshots.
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
echo New files will start at step number: !counter!
echo.

echo Planned renaming:
echo.
set /a preview=counter
for /f "delims=" %%f in ('dir /b /o:n Screenshot_*.jpg') do (
    set "padded=0!preview!"
    if !preview! geq 10 set "padded=!preview!"
    echo   %%f  --^>  step_!padded!.jpg
    set /a preview+=1
)
echo.

set /p confirm="Do you want to proceed with renaming? (Y/N): "
if /i not "%confirm%"=="Y" (
    echo Operation cancelled.
    pause
    exit /b
)

echo.
echo Renaming files...
echo.

set /a renamed=0
for /f "delims=" %%f in ('dir /b /o:n Screenshot_*.jpg') do (
    set "padded=0!counter!"
    if !counter! geq 10 set "padded=!counter!"
    if exist "step_!padded!.jpg" (
        echo SKIPPED: step_!padded!.jpg already exists, %%f not renamed
    ) else (
        echo Renaming: %%f  --^>  step_!padded!.jpg
        ren "%%f" "step_!padded!.jpg"
        set /a renamed+=1
    )
    set /a counter+=1
)

echo.
echo ========================================
echo Renaming complete!
echo Total files renamed: !renamed!
echo ========================================
echo.
pause
exit /b