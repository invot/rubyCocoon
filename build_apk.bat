@echo off
setlocal EnableExtensions
cd /d "%~dp0" || exit /b 1
rem Build and verify dist\android\RubyCocoon-android.apk without touching a phone.
where python >nul 2>&1
if errorlevel 1 (
    py -3 tools\make_apk.py
) else (
    python tools\make_apk.py
)
exit /b %errorlevel%
