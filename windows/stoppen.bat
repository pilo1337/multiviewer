@echo off
rem rpi-multiviewer stoppen; die Kachel-Fenster (mpv) schließen automatisch mit
schtasks /End /TN rpi-multiviewer >nul 2>&1
taskkill /F /IM rpi-multiviewer.exe >nul 2>&1
echo Gestoppt.
