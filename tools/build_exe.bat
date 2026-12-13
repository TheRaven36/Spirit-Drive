@echo off
rem Exportiert Spirit Drive als eigenstaendige Windows-EXE nach builds\windows\SpiritDrive.exe
rem (Preset "Windows Desktop" aus export_presets.cfg, Spiel in die EXE eingebettet) plus
rem SpiritDrive.console.exe (gleiches Spiel mit Konsolenfenster fuer Fehlermeldungen).
rem Godot-Pfad wie bei start_game.bat aus godot_path.local. Exit-Code 0 = EXE gebaut.
rem Export-Ausgabe: builds\windows\export.log
setlocal
cd /d "%~dp0.."
set "ROOT=%CD%"
set "DIR=%ROOT%\builds\windows"
set "LOG=%DIR%\export.log"

set "GODOT_EXE="
if exist "godot_path.local" set /p GODOT_EXE=<"godot_path.local"
if not defined GODOT_EXE (
    echo.
    echo Pfad zur Godot-EXE eingeben, z.B. C:\Tools\Godot\Godot_v4.7.1-stable_win64.exe
    set /p GODOT_EXE=Pfad: 
)
set "GODOT_EXE=%GODOT_EXE:"=%"
if not exist "%GODOT_EXE%" (
    echo [Spirit Drive] Godot nicht gefunden: "%GODOT_EXE%"
    if exist "godot_path.local" del "godot_path.local"
    exit /b 1
)
> "godot_path.local" echo %GODOT_EXE%
if not exist "%DIR%" mkdir "%DIR%"

rem Export-Vorlagen muessen exakt zur Godot-Version passen (z.B. 4.7.1.stable).
set "GVER="
for /f "tokens=1-4 delims=." %%a in ('call "%GODOT_EXE%" --version 2^>nul') do (
    if "%%d"=="" (set "GVER=%%a.%%b.%%c") else (
        if "%%c"=="stable" (set "GVER=%%a.%%b.%%c") else (set "GVER=%%a.%%b.%%c.%%d")
    )
)
set "TPL=%APPDATA%\Godot\export_templates\%GVER%\windows_release_x86_64.exe"
set "TPL_OK=1"
if defined GVER if not exist "%TPL%" set "TPL_OK=0"
if "%TPL_OK%"=="0" echo [Spirit Drive] Hinweis: keine Export-Vorlagen fuer Godot %GVER% unter %APPDATA%\Godot\export_templates gefunden.

rem Erst unter neuem Namen exportieren: schlaegt der Export fehl, bleibt die alte EXE spielbar.
if exist "%DIR%\SpiritDrive_new.exe" del /q "%DIR%\SpiritDrive_new.exe"
if exist "%DIR%\SpiritDrive_new.console.exe" del /q "%DIR%\SpiritDrive_new.console.exe"
echo [Spirit Drive] Importiere Assets ...
"%GODOT_EXE%" --headless --path "%ROOT%" --import > "%LOG%" 2>&1
echo [Spirit Drive] Exportiere EXE mit Godot %GVER% (dauert einen Moment) ...
"%GODOT_EXE%" --headless --path "%ROOT%" --export-release "Windows Desktop" "%DIR%\SpiritDrive_new.exe" >> "%LOG%" 2>&1

if not exist "%DIR%\SpiritDrive_new.exe" (
    echo.
    echo [Spirit Drive] Export fehlgeschlagen. Fehler aus %LOG%:
    findstr /i "error" "%LOG%"
    findstr /i "template" "%LOG%" >nul && (
        echo.
        echo   Ursache: Export-Vorlagen fehlen bzw. passen nicht zur Godot-Version %GVER%.
        echo   Einmalig im Godot-Editor: Editor ^> Export-Vorlagen verwalten ^> Herunterladen und installieren.
    )
    exit /b 1
)
move /y "%DIR%\SpiritDrive_new.exe" "%DIR%\SpiritDrive.exe" >nul
if exist "%DIR%\SpiritDrive_new.console.exe" move /y "%DIR%\SpiritDrive_new.console.exe" "%DIR%\SpiritDrive.console.exe" >nul
git rev-parse HEAD > "%DIR%\build_commit.txt" 2>nul
echo [Spirit Drive] Fertig: %DIR%\SpiritDrive.exe
exit /b 0
