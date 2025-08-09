@echo off
color 0A
echo ==========================================
echo iPhone Configurable Backup
echo ==========================================
echo.
echo Reading settings from: backup-config.txt
echo.
echo Edit backup-config.txt to change:
echo - Backup destination path
echo - iPhone name pattern  
echo - Log file location
echo - Duplicate checking on/off
echo.
pause

PowerShell -ExecutionPolicy Bypass -File "C:\Users\rajes\project\iphoneBU\iPhone-Backup-Configurable.ps1"

pause