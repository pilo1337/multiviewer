# =============================================================================
# multiviewer - Windows einrichten oder aktualisieren
#
# Im entpackten Paket als Administrator ausführen:
#   powershell -ExecutionPolicy Bypass -File install.ps1
#
# Optionen:
#   -Ziel C:\multiviewer   Programmordner (Videos, Presets, Logs liegen darin)
#   -Port 5000                 Port der Web-UI und API (Wallcontrol erwartet 5000)
#   -Benutzer PC\anzeige       Konto, unter dem der Multiviewer bei der Anmeldung startet
#                              (Standard: wer das Skript aufruft)
#   -Entfernen                 Autostart und Firewall-Regel entfernen (Ordner bleibt)
#
# Ein erneuter Aufruf aus einem neueren Paket aktualisiert das Programm.
# config\ (Zustand, Presets), data\ (Videos) und logs\ bleiben dabei erhalten.
# =============================================================================
param(
    [string]$Ziel = "C:\multiviewer",
    [int]$Port = 5000,
    [string]$Benutzer = "",
    [switch]$Entfernen
)

$ErrorActionPreference = "Stop"
$Name = "multiviewer"
$Exe  = "multiviewer.exe"

function Schritt($t) { Write-Host "`n==> $t" -ForegroundColor Cyan }
function Ok($t)      { Write-Host "    $t" -ForegroundColor Green }
function Hinweis($t) { Write-Host "    $t" -ForegroundColor Yellow }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw "Bitte als Administrator ausführen (PowerShell 'Als Administrator ausführen')." }

if (-not $Benutzer) {
    # Bei "Als Administrator ausführen" ist das der angemeldete Benutzer, nicht zwingend ein anderes Admin-Konto
    $Benutzer = (Get-CimInstance Win32_ComputerSystem).UserName
    if (-not $Benutzer) { $Benutzer = "$env:USERDOMAIN\$env:USERNAME" }
}

function Stoppen {
    Stop-ScheduledTask -TaskName $Name -ErrorAction SilentlyContinue
    Get-Process -Name ($Exe -replace '\.exe$', '') -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 2   # Kachel-Fenster schließen mit (Job Object)
}

# -----------------------------------------------------------------------------
if ($Entfernen) {
    Schritt "Entfernen"
    Stoppen
    Unregister-ScheduledTask -TaskName $Name -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item (Join-Path ([Environment]::GetFolderPath("CommonPrograms")) "Multiviewer.lnk") -ErrorAction SilentlyContinue
    Get-NetFirewallRule -DisplayName $Name -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Ok "Autostart, Startmenü-Eintrag und Firewall-Regel entfernt. Der Ordner $Ziel bleibt bestehen (Videos, Presets)."
    exit 0
}

# -----------------------------------------------------------------------------
Schritt "Programm nach $Ziel kopieren"
$Quelle = $PSScriptRoot
if (-not (Test-Path (Join-Path $Quelle $Exe))) { throw "$Exe nicht neben install.ps1 gefunden. Bitte aus dem entpackten Paket starten." }
Stoppen
New-Item -ItemType Directory -Force $Ziel | Out-Null
if ((Resolve-Path $Quelle).Path.TrimEnd('\') -ne (Resolve-Path $Ziel).Path.TrimEnd('\')) {
    # /MIR entfernt alte Programmdateien; /XD schützt die Daten vor Kopieren und Löschen
    robocopy $Quelle $Ziel /MIR /XD config data logs /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Kopieren fehlgeschlagen (robocopy $LASTEXITCODE)." }
}
# Umstieg von früheren Versionen namens "rpi-multiviewer": alten Autostart und alte Firewall-Regel
# entfernen, Presets, Zustand und Videos übernehmen. Der alte Ordner bleibt stehen und kann danach gelöscht werden.
$Alt = "rpi-multiviewer"
if (Get-ScheduledTask -TaskName $Alt -ErrorAction SilentlyContinue) {
    Stop-ScheduledTask -TaskName $Alt -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $Alt -Confirm:$false
    Ok "Alten Autostart '$Alt' entfernt"
}
Get-Process -Name $Alt -ErrorAction SilentlyContinue | Stop-Process -Force
Get-NetFirewallRule -DisplayName $Alt -ErrorAction SilentlyContinue | Remove-NetFirewallRule
$AltOrdner = "C:\$Alt"
if ((Test-Path "$AltOrdner\config") -and -not (Test-Path "$Ziel\config\layouts.json") -and -not (Test-Path "$Ziel\config\state.json")) {
    foreach ($d in "config", "data") {
        if (Test-Path "$AltOrdner\$d") {
            robocopy "$AltOrdner\$d" "$Ziel\$d" /E /NFL /NDL /NJH /NJS /NP | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "Übernahme aus $AltOrdner\$d fehlgeschlagen (robocopy $LASTEXITCODE)." }
        }
    }
    Ok "Presets, Zustand und Videos aus $AltOrdner übernommen (Ordner kann gelöscht werden)"
}
Get-ChildItem $Ziel -Recurse -File | Unblock-File   # Markierung "aus dem Internet" entfernen
foreach ($d in "config", "data\videos", "logs") { New-Item -ItemType Directory -Force (Join-Path $Ziel $d) | Out-Null }
icacls $Ziel /grant "${Benutzer}:(OI)(CI)M" /T /Q | Out-Null   # Benutzer darf Presets, Videos, Logs schreiben
Ok "Programm: $Ziel\$Exe"
if (Test-Path "$Ziel\version.txt") { Ok ("Version: " + (Get-Content "$Ziel\version.txt" -Raw).Trim()) }

# -----------------------------------------------------------------------------
Schritt "Firewall"
Get-NetFirewallRule -DisplayName $Name -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName $Name -Direction Inbound -Protocol TCP -LocalPort $Port `
    -Action Allow -Profile Domain,Private | Out-Null
Ok "TCP $Port eingehend erlaubt (Domäne, privat)"

# -----------------------------------------------------------------------------
Schritt "Autostart bei Anmeldung von $Benutzer"
# Kein Windows-Dienst: Dienste laufen ohne Bildschirm (Session 0) und können keine Fenster zeigen.
$aktion   = New-ScheduledTaskAction -Execute (Join-Path $Ziel $Exe) -Argument "--port $Port" -WorkingDirectory $Ziel
$ausloeser = New-ScheduledTaskTrigger -AtLogOn -User $Benutzer
$einst    = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
                -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
                -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
$konto    = New-ScheduledTaskPrincipal -UserId $Benutzer -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $Name -Action $aktion -Trigger $ausloeser -Settings $einst -Principal $konto -Force | Out-Null
Ok "Aufgabe '$Name' angelegt"

# Startmenü-Eintrag für alle Benutzer: nach "Beenden" im Tray-Menü wieder starten
# (läuft er schon, öffnet ein Klick nur die Web-UI)
$lnk = Join-Path ([Environment]::GetFolderPath("CommonPrograms")) "Multiviewer.lnk"
$sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$sc.TargetPath = Join-Path $Ziel $Exe
$sc.Arguments = "--port $Port"
$sc.WorkingDirectory = $Ziel
$sc.Description = "Multiviewer starten bzw. Web-UI öffnen"
$sc.Save()
Ok "Startmenü-Eintrag 'Multiviewer'"

# -----------------------------------------------------------------------------
Schritt "Starten"
$angemeldet = (Get-CimInstance Win32_ComputerSystem).UserName
if ($angemeldet -and $angemeldet -ieq $Benutzer) {
    Start-ScheduledTask -TaskName $Name
    $okay = $false
    Write-Host "    warte auf den Start (der erste Start kann wegen des Virenscanners eine Minute dauern) ..."
    $uhr = [Diagnostics.Stopwatch]::StartNew()
    while (-not $okay -and $uhr.Elapsed.TotalSeconds -lt 120) {
        Start-Sleep -Seconds 2
        try { $okay = (Invoke-WebRequest "http://localhost:$Port/health" -UseBasicParsing -TimeoutSec 3).StatusCode -eq 200 } catch { }
    }
    if ($okay) { Ok ("läuft (nach {0:N0} s)" -f $uhr.Elapsed.TotalSeconds) } else { Hinweis "Antwortet noch nicht. Log: $Ziel\logs\app.log" }
} else {
    Hinweis "$Benutzer ist nicht angemeldet. Der Multiviewer startet bei dessen nächster Anmeldung."
}

$ip = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
       Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } |
       Select-Object -First 1).IPAddress
Write-Host ""
Write-Host "  Web-UI:  http://localhost:$Port" -ForegroundColor Green
if ($ip) { Write-Host "           http://${ip}:$Port" -ForegroundColor Green }
Write-Host "  Log:     $Ziel\logs\app.log  (log-anzeigen.bat)" -ForegroundColor Green
Write-Host "  Steuern: starten.bat / stoppen.bat in $Ziel" -ForegroundColor Green
