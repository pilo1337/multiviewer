@echo off
rem Log des Multiviewers live mitlesen (Strg+C beendet nur die Anzeige)
powershell -NoProfile -Command "Get-Content -Path '%~dp0logs\app.log' -Tail 50 -Wait"
