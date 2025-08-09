@echo off
color 0C
echo ==========================================
echo iPhone Backup with AUTO-DELETE
echo ==========================================
echo.
echo WARNING: This will MOVE files (copy then delete from iPhone)
echo.
echo Reading settings from: backup-config.txt
echo.
pause

PowerShell -ExecutionPolicy Bypass -File "iPhone-Backup-Move-Delete.ps1"

pause