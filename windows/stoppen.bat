@echo off
rem multiviewer stoppen; die Kachel-Fenster (mpv) schließen automatisch mit
schtasks /End /TN multiviewer >nul 2>&1
taskkill /F /IM multiviewer.exe >nul 2>&1
echo Gestoppt.
