@echo off
rem Launcher for DriverBackupRestore.ps1 (Windows 10).
rem Usage: DriverBackupRestore.bat [-Action Backup|Restore|DeviceManager] [-Path "D:\Folder"] [-NoPause]
setlocal DisableDelayedExpansion

set "PS_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
rem A 32-bit caller on 64-bit Windows must use the 64-bit PowerShell, otherwise DISM fails.
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "PS_EXE=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"

if not exist "%~dp0DriverBackupRestore.ps1" (
    echo ERROR: DriverBackupRestore.ps1 was not found next to this file.
    pause
    exit /b 1
)

"%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0DriverBackupRestore.ps1" %*
exit /b %ERRORLEVEL%
