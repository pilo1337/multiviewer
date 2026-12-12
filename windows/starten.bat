@echo off
rem multiviewer starten (über die Aufgabe aus install.ps1, also im Hintergrund ohne Fenster)
schtasks /Run /TN multiviewer >nul 2>&1 && (echo Gestartet.) || (
    echo Aufgabe nicht gefunden, starte direkt.
    start "" "%~dp0multiviewer.exe"
)
