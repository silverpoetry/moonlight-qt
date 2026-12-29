@echo off
setlocal
if not exist "%~dp0Moonlight.msi" (
    echo Moonlight.msi is missing from this folder.
    pause
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-windows-msi.ps1" -PackagePath "%~dp0Moonlight.msi"
set "install_exit=%errorlevel%"
echo.
pause
exit /b %install_exit%
