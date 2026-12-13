@echo off
rem Startet Spirit Drive direkt als Spiel (ohne Editor): builds\windows\SpiritDrive.exe.
rem Holt vorher den aktuellen Stand; die EXE wird nur neu gebaut, wenn sie fehlt oder
rem aelter als der aktuelle Commit ist. "start_game_exe.bat nobuild" startet ohne Pull/Build.
rem Editor oeffnen: start_game.bat
setlocal
cd /d "%~dp0"
set "EXE=%~dp0builds\windows\SpiritDrive.exe"
if /i "%~1"=="nobuild" goto run

echo [Spirit Drive] Hole aktuellen Stand von Robin-Branch ...
git checkout -- project.godot 2>nul
git pull --ff-only
if errorlevel 1 call "%~dp0tools\fix_uid_conflicts.bat"
if errorlevel 1 echo [Spirit Drive] git pull fehlgeschlagen - spiele mit dem lokalen Stand weiter.

set "HEAD="
set "BUILT="
for /f %%c in ('git rev-parse HEAD 2^>nul') do set "HEAD=%%c"
if exist "builds\windows\build_commit.txt" set /p BUILT=<"builds\windows\build_commit.txt"
if not exist "%EXE%" goto build
if not "%HEAD%"=="%BUILT%" goto build
goto run

:build
echo [Spirit Drive] Neuer Stand - baue die Spiel-EXE ...
call "%~dp0tools\build_exe.bat"
if not errorlevel 1 goto run
if exist "%EXE%" goto run
echo.
echo [Spirit Drive] Keine Spiel-EXE vorhanden. Alternativ ohne Export spielen: start_game.bat play
pause
exit /b 1

:run
if not exist "%EXE%" (
    echo [Spirit Drive] %EXE% fehlt - erst ohne "nobuild" starten.
    pause
    exit /b 1
)
start "" "%EXE%"
endlocal
