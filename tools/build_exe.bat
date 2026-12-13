@echo off
rem Exportiert Spirit Drive als eigenstaendige Windows-EXE nach builds\windows\SpiritDrive.exe
rem (Preset "Windows Desktop" aus export_presets.cfg, PCK in die EXE eingebettet).
rem Godot-Pfad wie bei start_game.bat aus godot_path.local. Exit-Code 0 = EXE gebaut.
setlocal
cd /d "%~dp0.."
set "ROOT=%CD%"
set "OUT=%ROOT%\builds\windows\SpiritDrive.exe"
rem Erst in eine neue Datei exportieren: schlaegt der Export fehl, bleibt die alte EXE spielbar.
set "NEW=%ROOT%\builds\windows\SpiritDrive_new.exe"

set "GODOT_EXE="
if exist "godot_path.local" set /p GODOT_EXE=<"godot_path.local"
if not defined GODOT_EXE (
    echo.
    echo Pfad zur Godot-EXE eingeben, z.B. C:\Tools\Godot\Godot_v4.7-stable_win64.exe
    set /p GODOT_EXE=Pfad: 
)
set "GODOT_EXE=%GODOT_EXE:"=%"
if not exist "%GODOT_EXE%" (
    echo [Spirit Drive] Godot nicht gefunden: "%GODOT_EXE%"
    if exist "godot_path.local" del "godot_path.local"
    exit /b 1
)
> "godot_path.local" echo %GODOT_EXE%

if not exist "%ROOT%\builds\windows" mkdir "%ROOT%\builds\windows"
if exist "%NEW%" del /q "%NEW%"

echo [Spirit Drive] Importiere Assets ...
"%GODOT_EXE%" --headless --path "%ROOT%" --import >nul 2>&1
echo [Spirit Drive] Exportiere EXE (das dauert einen Moment) ...
"%GODOT_EXE%" --headless --path "%ROOT%" --export-release "Windows Desktop" "%NEW%"

if not exist "%NEW%" (
    echo.
    echo [Spirit Drive] Export fehlgeschlagen - meist fehlen die Export-Vorlagen.
    echo   Einmalig im Godot-Editor: Editor ^> Export-Vorlagen verwalten ^> Herunterladen und installieren
    echo   ^(passend zur Godot-Version^). Danach start_game_exe.bat erneut starten.
    exit /b 1
)
move /y "%NEW%" "%OUT%" >nul
git rev-parse HEAD > "%ROOT%\builds\windows\build_commit.txt" 2>nul
echo [Spirit Drive] Fertig: %OUT%
exit /b 0
