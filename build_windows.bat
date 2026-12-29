@echo off
setlocal EnableExtensions
cd /d "%~dp0"

rem Builds the Windows x86-64 game with Godot 4.8 beta 3 and the "Windows Desktop" export preset.
rem Output: dist\windows\RubyCocoon.exe and dist\windows\RubyCocoon-windows.zip

set "PRESET=Windows Desktop"
set "OUTDIR=dist\windows"
set "EXE=%OUTDIR%\RubyCocoon.exe"
set "ZIP=%OUTDIR%\RubyCocoon-windows.zip"

rem Allow repeat builds, but never mix the release with unrelated files or folders.
for /f "eol=| delims=" %%F in ('dir /b /a "%OUTDIR%" 2^>nul') do (
    if /i not "%OUTDIR%\%%F"=="%EXE%" if /i not "%OUTDIR%\%%F"=="%ZIP%" (
        echo ERROR: Move "%OUTDIR%\%%F" out of the Windows build folder and try again.
        exit /b 1
    )
)

if not defined GODOT (
    for /f "usebackq delims=" %%G in (`python tools\godot_toolchain.py 2^>nul`) do set "GODOT=%%G"
)
if not defined GODOT (
    for /f "usebackq delims=" %%G in (`py -3 tools\godot_toolchain.py 2^>nul`) do set "GODOT=%%G"
)
if not defined GODOT if exist "C:\Program Files\Godot\Godot_v4.8-beta3_win64.exe" set "GODOT=C:\Program Files\Godot\Godot_v4.8-beta3_win64.exe"
if not defined GODOT (
    echo ERROR: Godot 4.8 beta 3 was not found. Set GODOT to the full path of the editor executable.
    exit /b 1
)
if not exist "%GODOT%" (
    echo ERROR: Godot executable not found: %GODOT%
    exit /b 1
)

rem Prefer the console launcher beside the editor so cmd waits for the export and gets its exit code.
set "RUNNER=%GODOT%"
set "CONSOLE=%GODOT:_win64.exe=_win64_console.exe%"
if not "%CONSOLE%"=="%GODOT%" if exist "%CONSOLE%" set "RUNNER=%CONSOLE%"

rem Export templates must match the pinned editor (4.8.beta3).
set "TEMPLATE_OK="
if exist "%APPDATA%\Godot\export_templates\4.8.beta3\windows_release_x86_64.exe" set "TEMPLATE_OK=1"
if exist "build\tools\godot-windows-templates\4.8.beta3\windows_release_x86_64.exe" set "TEMPLATE_OK=1"
if not defined TEMPLATE_OK (
    echo ERROR: The 4.8.beta3 Windows export templates were not found.
    echo Install them in Godot: Editor ^> Manage Export Templates, or place them in
    echo %%APPDATA%%\Godot\export_templates\4.8.beta3\
    exit /b 1
)

if not exist "dist" mkdir "dist" || exit /b 1
if not exist "dist\.gdignore" type nul > "dist\.gdignore" || exit /b 1

echo Using Godot: %GODOT%
echo Importing assets...
"%RUNNER%" --headless --path . --import
if errorlevel 1 (
    echo ERROR: Asset import failed.
    exit /b 1
)

if not exist "%OUTDIR%" mkdir "%OUTDIR%"
echo Exporting "%PRESET%"...
"%RUNNER%" --headless --path . --export-release "%PRESET%" "%EXE%"
if errorlevel 1 (
    echo ERROR: Godot export failed.
    exit /b 1
)
if not exist "%EXE%" (
    echo ERROR: Export finished but %EXE% was not created.
    exit /b 1
)

rem Reject an unchanged engine template. A scanner may briefly lock a new EXE.
powershell -NoProfile -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "$info = (Get-Item -LiteralPath $env:EXE).VersionInfo;" ^
    "if ($info.ProductName -ne 'Ruby Cocoon' -or $info.FileDescription -ne 'Ruby Cocoon') { throw 'Missing Ruby Cocoon Windows resources.' }" ^
    "for ($attempt = 1; $attempt -le 3; $attempt++) {" ^
    "    try { Compress-Archive -LiteralPath $env:EXE -DestinationPath $env:ZIP -Force; break }" ^
    "    catch { if ($attempt -eq 3) { throw }; Start-Sleep -Seconds 1 }" ^
    "}"
if errorlevel 1 (
    echo ERROR: Windows packaging failed.
    exit /b 1
)
echo Zip: %ZIP%

echo Windows build ready: %EXE%
exit /b 0
