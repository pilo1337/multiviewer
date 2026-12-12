@echo off
rem rpi-multiviewer starten (über die Aufgabe aus install.ps1, also im Hintergrund ohne Fenster)
schtasks /Run /TN rpi-multiviewer >nul 2>&1 && (echo Gestartet.) || (
    echo Aufgabe nicht gefunden, starte direkt.
    start "" "%~dp0rpi-multiviewer.exe"
)
