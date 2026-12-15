@echo off
rem Startet Spirit Drive direkt als Spiel (ohne Editor): builds\windows\SpiritDrive.exe.
rem Holt vorher den aktuellen Stand; die EXE wird nur neu gebaut, wenn sie fehlt oder
rem aelter als der aktuelle Commit ist.
rem   start_game_exe.bat          Pull + ggf. Build + Spiel starten
rem   start_game_exe.bat nobuild  sofort starten (kein Pull/Build)
rem   start_game_exe.bat debug    Spiel mit Konsolenfenster: zeigt Fehlermeldungen beim Start
rem Editor oeffnen: start_game.bat
setlocal
cd /d "%~dp0"
set "DIR=%~dp0builds\windows"
set "EXE=%DIR%\SpiritDrive.exe"
if /i "%~1"=="nobuild" goto run
if /i "%~1"=="debug" goto debug

echo [Spirit Drive] Hole aktuellen Stand von Robin-Branch ...
git checkout -- project.godot 2>nul
git pull --ff-only
if errorlevel 1 call "%~dp0tools\fix_uid_conflicts.bat"
if errorlevel 1 echo [Spirit Drive] git pull fehlgeschlagen - spiele mit dem lokalen Stand weiter.

set "HEAD="
set "BUILT="
for /f %%c in ('git rev-parse HEAD 2^>nul') do set "HEAD=%%c"
if exist "%DIR%\build_commit.txt" set /p BUILT=<"%DIR%\build_commit.txt"
if not exist "%EXE%" goto build
if not "%HEAD%"=="%BUILT%" goto build
goto run

:build
echo [Spirit Drive] Neuer Stand - baue die Spiel-EXE ...
call "%~dp0tools\build_exe.bat"
if not errorlevel 1 goto run
if exist "%EXE%" goto run
rem Ohne EXE (z.B. Vorlagen fehlen nach Godot-Update) trotzdem spielen: direkt aus dem Projekt.
set "GODOT_EXE="
if exist "godot_path.local" set /p GODOT_EXE=<"godot_path.local"
if defined GODOT_EXE if exist "%GODOT_EXE%" (
    echo.
    echo [Spirit Drive] Keine Spiel-EXE - starte das Spiel direkt aus dem Projekt ^(ohne Export^) ...
    start "" "%GODOT_EXE%" --path "%~dp0."
    timeout /t 15
    exit /b 0
)
echo.
echo [Spirit Drive] Keine Spiel-EXE vorhanden. Ohne Export spielen: start_game.bat play
pause
exit /b 1

:run
if not exist "%EXE%" goto missing
start "" /d "%DIR%" "%EXE%"
rem Kurz pruefen, ob das Spiel laeuft - stuerzt es beim Start ab, gleich die Ursache zeigen.
timeout /t 6 /nobreak >nul
tasklist /fi "IMAGENAME eq SpiritDrive.exe" | find /i "SpiritDrive.exe" >nul
if not errorlevel 1 exit /b 0
echo.
echo [Spirit Drive] Das Spiel hat sich direkt wieder beendet. Starte es mit Fehlerausgabe ...
goto debug_run

:debug
if not exist "%EXE%" goto missing
:debug_run
if exist "%DIR%\SpiritDrive.console.exe" (
    "%DIR%\SpiritDrive.console.exe"
) else (
    "%EXE%" --verbose
)
echo.
echo [Spirit Drive] Log: %APPDATA%\Godot\app_userdata\Spirit Drive\logs\godot.log
pause
exit /b 0

:missing
echo [Spirit Drive] Spiel-EXE fehlt - start_game_exe.bat ohne Zusatz starten, um sie zu bauen.
pause
exit /b 1
