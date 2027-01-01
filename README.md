# Multiviewer

Schlanke Variante von [Felix2180/rpi-web-multiviewer](https://github.com/Felix2180/rpi-web-multiviewer) (MIT) für den Einsatz mit Wallcontrol,
auf den Pis im Netboot sowie auf Windows- und Linux-PCs.
Entfernt gegenüber dem Original: Tally-Rahmen, Label-Einblendung und die alten Single-Zone-Endpunkte (`/api/play`, `/api/stop`, `/api/pause`, `/api/geometry`, `/api/volume`).

Web-gesteuerter Multiviewer für Raspberry Pi 5, Pi 4, Linux-PCs (Debian/Ubuntu, Fedora, openSUSE) und Windows 10/11 auf Basis von
[raspberry-pi-single-zone-video-player](https://github.com/keep-on-walking/raspberry-pi-single-zone-video-player).
Statt einer Videozone gibt es beliebig viele **Kacheln**. Jede Kachel ist ein eigener mpv-Prozess
mit eigener Quelle und eigenem Watchdog.

## Features

- **Mehrere Kacheln** frei positionier- und skalierbar (Drag & Drop im Browser, Änderung live per `xdotool`, ohne den Feed neu zu starten)
- **Vorlagen**: `1`, `2x1`, `1x2`, `2x2`, `3x2`, `3x3`, `4x4`, `1+3`, `1+5`, `1+7`, `2+8` sowie ein frei wählbares Raster (bis 8×8) mit Abstand (Gap)
- **Quellen pro Kachel**: lokale Dateien, `rtsp://`, `srt://`, `udp://`, `rtmp://`, `http(s)://` (HLS), Testbilder (`testpattern`, `testpattern-motion`, `black`)
- **Audio-Follow**: immer nur eine Kachel ist hörbar, umschaltbar
- **Watchdog pro Kachel**: erkennt abgestürzte oder eingefrorene Streams, reconnectet mit Backoff und blendet „RECONNECTING / NO SIGNAL“ ein. Die anderen Kacheln laufen unbeeinflusst weiter.
- **Layout-Presets** speichern Geometrie, Quellen, Namen und Audio. Beim Umschalten werden laufende Feeds mit derselben Quelle **weiterverwendet** (kein Schwarzbild beim Layoutwechsel).
- **Boot-Verhalten**: Das als ⭐ markierte Preset wird beim Start geladen; ohne Default-Preset wird der letzte Zustand wiederhergestellt.
- **Low latency** (für Live-Streams) und **Low CPU** (Loopfilter überspringen, Frames droppen) pro Kachel
- **Bildschirm per HDMI-CEC** (Linux, z. B. Raspberry Pi): ein, Standby, Eingang wählen, Status – in der Web-UI und per API
- **Pakete** für Linux (`.deb`, `.rpm`, Kiosk- oder Desktop-Betrieb) und Windows (ZIP mit `multiviewer.exe`, ohne Python-Installation), gebaut von GitHub Actions
- **Nur eine Instanz**: Ein weiterer Start öffnet die Web-UI. Beenden unter Windows über das Tray-Symbol, unter Linux über das Anwendungsmenü bzw. `multiviewer --quit`

## Installation

### Linux (Raspberry Pi, Netboot, PCs)

Es gibt ein Paket für alle gängigen Distributionen: `.deb` (Raspberry Pi OS, Debian, Ubuntu, Mint) und `.rpm`
(Fedora, RHEL-Familie, openSUSE). Es ist architekturunabhängig (Pi und PC), Flask, mpv usw. kommen als Abhängigkeiten
aus der Distribution. Kein venv, kein pip. GitHub Actions baut und testet die Pakete (Debian 13, Ubuntu 24.04, Fedora),
bei einem Tag `v*` hängen sie am Release.

**Einzeiler** (Pi oder PC ohne Desktop, Kiosk-Betrieb):

```bash
curl -sSL https://raw.githubusercontent.com/pilo1337/multiviewer/main/install.sh | sudo bash
```

`install.sh` lädt das Paket vom neuesten Release, installiert es und richtet den Kiosk-Betrieb ein. Optionen:
`... | sudo bash -s -- --user pi --output HDMI-2` (an `multiviewer-setup kiosk` weitergereicht),
`--desktop` (Desktop-Betrieb für den aufrufenden Benutzer), `--no-setup` (nur installieren bzw. aktualisieren).

**Oder das Paket von der Release-Seite direkt:**

```bash
sudo apt install ./multiviewer_1.2.0_all.deb        # Debian/Ubuntu/Raspberry Pi OS
sudo dnf install ./multiviewer-1.2.0-1.noarch.rpm   # Fedora/RHEL (mpv aus RPM Fusion bzw. EPEL)
```

Danach die Betriebsart festlegen:

| Betriebsart | Befehl | Wofür |
|---|---|---|
| **Kiosk** | `sudo multiviewer-setup kiosk [--user NAME] [--port N] [--output HDMI-1] [--mode 1920x1080] [--start]` | Pi, Netboot, Rechner ohne Desktop. Eigener X-Server als Dienst (`x11-server.service`, `video-player.timer`), Start beim Booten, Benutzer `videoplayer` (wird bei Bedarf angelegt) |
| **Desktop** | `multiviewer-setup desktop` (als Benutzer, ohne sudo) | Linux-PC mit Desktop. Start bei der Anmeldung, Daten unter `~/.local/share/multiviewer` |

- Kiosk ausschalten: `sudo multiviewer-setup kiosk --off`, Desktop-Autostart aus: `multiviewer-setup desktop --off`.
  Stand anzeigen: `multiviewer-setup status`.
- Kiosk-Einstellungen (Port, Ausgang, Auflösung) stehen in `/etc/default/multiviewer` und bleiben bei Updates erhalten.
- Desktop: Im Anwendungsmenü gibt es **Multiviewer** (starten bzw., wenn er schon läuft, Web-UI öffnen) und
  **Multiviewer beenden**. Im Terminal: `multiviewer`, `multiviewer --quit`.
- Wayland-Sitzungen: Die Kacheln laufen als XWayland-Fenster (`--gpu-context=x11egl`). Ob der Compositor sie an
  die gewünschte Stelle lässt, hängt vom Desktop ab; im Zweifel bei der Anmeldung eine X11-Sitzung wählen.
- Kiosk unter Fedora/openSUSE: Ohne den Debian-Wrapper `Xorg.wrap` läuft der X-Server als root (Drop-in
  `10-root.conf`), der Multiviewer selbst weiter als normaler Benutzer.

Danach `http://<ip>:5000` öffnen. Der Bildschirm bleibt schwarz, bis eine Kachel läuft.

**Übernahme einer älteren Installation** (altes `install.sh` mit venv): Das Paket erkennt sie, übernimmt Benutzer
und Aktivierung der Dienste und verschiebt die alten Unit-Dateien und das venv nach `/var/backups/multiviewer/`.
Pfade und Dienstnamen sind gleich geblieben (`/opt/rpi-video-player`, `x11-server`, `video-player`), Presets,
Zustand und Videos bleiben.

**Netboot-Master:** Einzeiler auf dem Master ausführen (aktiviert die Dienste, startet sie aber nicht), dann
einfrieren und ausrollen.

### Windows

Läuft unter Windows 10/11, z. B. auf einem All-in-One-PC. Jede Kachel ist ein randloses mpv-Fenster. Der Multiviewer
belegt den gewählten Monitor komplett und liegt über allen anderen Fenstern.

Es wird **kein Python** installiert: Das Paket enthält `multiviewer.exe` (Python eingebaut, mit PyInstaller gepackt),
mpv und die Web-UI. GitHub Actions baut es bei jeder Änderung an `src/`, `web/` oder `windows/`
(Actions → „Windows-Paket“ → Artefakt). Bei einem Tag `v*` entsteht zusätzlich ein Release mit der ZIP-Datei.

**Einrichten oder aktualisieren** (Paket entpacken, PowerShell als Administrator):

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```

Das Skript
- kopiert das Programm nach `C:\multiviewer` (`-Ziel`). Beim Aktualisieren bleiben `config\` (Zustand, Presets),
  `data\` (Videos) und `logs\` erhalten,
- gibt Port 5000 in der Firewall frei (`-Port`, Domäne und privat),
- legt eine geplante Aufgabe an, die den Multiviewer bei der Anmeldung des Benutzers startet und nach einem Absturz
  neu startet (`-Benutzer`, Standard: der angemeldete Benutzer),
- legt den Startmenü-Eintrag „Multiviewer“ an,
- startet ihn sofort, wenn dieser Benutzer angemeldet ist.

Im Infobereich neben der Uhr erscheint ein Symbol (vier Kacheln). Ein Klick öffnet die Web-UI, Rechtsklick zeigt
Adresse und Version sowie **Web-UI öffnen**, **Log öffnen** und **Beenden** (schließt alle Kachel-Fenster, kein
automatischer Neustart). Wieder starten über den Startmenü-Eintrag oder `starten.bat`. Läuft der Multiviewer schon,
öffnet ein Start nur die Web-UI.

Bewusst kein Windows-Dienst: Dienste laufen ohne Bildschirm und können keine Fenster anzeigen. Der PC braucht also
eine angemeldete Sitzung. Für Anzeige-PCs die automatische Anmeldung einrichten (z. B. Sysinternals *Autologon*).
`install.ps1 -Entfernen` nimmt Autostart, Startmenü-Eintrag und Firewall-Regel wieder heraus, der Ordner bleibt.

| | |
|---|---|
| Monitor wählen | Dropdown **Monitor** oben im Dashboard. Die Auflösung wird automatisch übernommen |
| Starten / Beenden | Startmenü „Multiviewer“ bzw. Tray-Symbol → **Beenden**; alternativ `starten.bat` / `stoppen.bat` im Programmordner |
| Log | `logs\app.log`, live mit `log-anzeigen.bat` |
| Version | `version.txt` |
| anderes mpv | `POST /api/settings {"mpv_path": "D:\\Tools\\mpv\\mpv.exe"}`, sonst wird `mpv\mpv.exe` im Programmordner genutzt |

Unterschiede zum Pi:
- Video-Ausgabe ist `vo=gpu`, Hardware-Dekodierung `auto-safe` (D3D11). Unter **Performance** lassen sich `d3d11va` und `nvdec` wählen.
- Kachel-Fenster werden über die Win32-API positioniert, die Windows-Anzeigeskalierung (125 %/150 %) wird berücksichtigt.
- Beendet sich der Server (auch per Absturz), schließen alle mpv-Fenster automatisch mit (Job Object). Übrig gebliebene Kachel-Fenster
  eines alten Laufs werden beim Start aufgeräumt.
- Systemanzeige: CPU und RAM, keine Temperatur bzw. Drosselungsanzeige.
- Windows-Benachrichtigungen, Updates oder die Taskleiste können sich über die Kacheln legen. Für Dauerbetrieb Fokus-Assistent bzw.
  „Nicht stören“ aktivieren und die Taskleiste auf dem Multiviewer-Monitor ausblenden.
- Unsignierte EXE: Virenscanner oder SmartScreen können anschlagen. `install.ps1` entfernt die Markierung „aus dem Internet“;
  bei Bedarf eine Ausnahme für `C:\multiviewer` eintragen.

**Aus dem Quellcode starten** (Entwicklung, braucht Python 3.9+): `pip install -r requirements-windows.txt`,
dann `python src\video_controller.py`.

### Update

- **Linux:** Einzeiler erneut ausführen (oder `apt install ./multiviewer_<neu>_all.deb` bzw. `dnf install ...`).
  Ein laufender Kiosk-Dienst startet mit der neuen Version neu.
- **Windows:** `install.ps1` aus dem neuen Paket ausführen.

Zustand (`config/state.json`), Presets (`config/layouts.json`) und hochgeladene Videos bleiben beim Update erhalten.

Neu gegenüber dem Original:
- `xdotool` ist Abhängigkeit (Kacheln ohne Neustart verschieben)
- der X-Server startet mit `-s 0 -dpms`, damit der Bildschirm nicht nach 10 Minuten schwarz wird

### Releases

Ein Release entsteht über ein Tag `v*` (GitHub → Releases → *Draft a new release* → Tag z. B. `v1.2.0` → *Publish*).
Die Workflows hängen dann an:

| Datei | Für |
|---|---|
| `multiviewer-windows-v1.2.0.zip` | Windows |
| `multiviewer_1.2.0_all.deb`, `multiviewer_all.deb` | Debian/Ubuntu/Raspberry Pi OS |
| `multiviewer-1.2.0-1.noarch.rpm`, `multiviewer.noarch.rpm` | Fedora/RHEL/openSUSE |

Die Namen ohne Versionsnummer nutzt `install.sh` (immer das neueste Release). Ohne Tag gibt es die Pakete jedes Builds als
Artefakt unter Actions („Windows-Paket“, „Linux-Pakete“).

## Bedienung

1. Vorlage wählen (z. B. `2x2`), oder per **＋ Add tile** einzeln Kacheln anlegen
2. Kachel anklicken → rechts Name und Quelle eintragen → **▶ Play**
3. Kacheln ziehen oder Ecken greifen. Die Änderung wird beim Loslassen übernommen. Snap 4/8/20 px.
4. Audio-Follow und Low-Latency/Low-CPU pro Kachel einstellen
5. **Layout preset** speichern, mit ☆ als Boot-Layout markieren

**Kachel-IDs** (über sie spricht die API die Kacheln an) bleiben stabil: Neue Kacheln bekommen immer die kleinste freie ID,
und Presets speichern die IDs mit. Ein Wechsel Quad → Fullscreen → Quad ergibt also wieder 1–4. IDs lassen sich im Editor
oder per API ändern (eine belegte ID wird getauscht). „1→n Renumber“ nummeriert alle Kacheln in Leserichtung neu.

Beim Anwenden einer Vorlage behalten die vorhandenen Kacheln ihre Quellen (in Leserichtung oben-links → unten-rechts).
Fehlende Kacheln werden leer angelegt, überzählige gestoppt und entfernt.

## Performance – realistisch planen

Jede Kachel dekodiert ihren Stream komplett, egal wie klein sie dargestellt wird. Auf dem **Pi 5** gilt:

| Codec | Dekodierung | Grobe Richtwerte |
|---|---|---|
| HEVC/H.265 | Hardware | mehrere 1080p-Streams möglich (das HW-Dekoder-Budget teilen sich alle Kacheln, ca. 4K60 gesamt) |
| H.264 | **nur Software** (der Pi 5 hat keinen H.264-HW-Dekoder) | ca. 2× 1080p30 **oder** 4–6× 720p/D1-Substreams |

Empfehlungen:
- Bei IP-Kameras für den Multiviewer den **Substream** nehmen (z. B. 640×360 oder 720p), nicht den 4K-Mainstream
- Kameras möglichst auf **H.265** stellen
- Bei vielen H.264-Kacheln **Low CPU** aktivieren und in den Settings `decoder_threads` auf `1` setzen
- Mit `htop` prüfen, wie die CPU-Last ist; eine Kachel ruckelt erst, wenn alle Kerne am Anschlag sind

Diese Zahlen sind Schätzwerte. Es lohnt sich, die eigenen Kamera-Streams einmal mit `testpattern`-Kacheln als Referenz durchzumessen.

### Raspberry Pi 4

Der Multiviewer läuft auch auf dem Pi 4. Unterschiede zum Pi 5:

- Der Pi 4 hat einen **H.264-Hardware-Decoder** (ca. 1080p60 gesamt, geteilt über alle Kacheln), also grob 2× 1080p30 oder ca. 4× 720p30 in Hardware. Der Rest läuft in Software auf der deutlich schwächeren CPU.
- Ob `hwdec=auto` den H.264-Decoder nutzt, kann je nach mpv-Version variieren. Im Zweifel explizit setzen und mit `htop` prüfen:
  ```bash
  curl -X POST http://<pi>:5000/api/settings -H 'Content-Type: application/json' -d '{"hwdec":"v4l2m2m-copy"}'
  ```
- Startet X nicht („no screens found“): `/etc/X11/xorg.conf.d/20-modesetting.conf` darf kein `kmsdev` enthalten. Die Nummer der Anzeige unter `/dev/dri/` (`card0` oder `card1`) wechselt je nach Start. Seit 1.2.1 entfernt `multiviewer-setup kiosk` ein altes `kmsdev "/dev/dri/card1"`. Den HDMI-Ausgangsnamen für `xrandr` im `x11-server.service` mit `DISPLAY=:1 xrandr` prüfen.
- RAM: ca. 100–150 MB pro Kachel.

Die Pi-4-Angaben sind Schätzwerte und nicht auf echter Hardware gemessen.

### Dateien für den Pi vorbereiten

Die Spalte **Decoder** im Dashboard zeigt pro Kachel `HW` oder `SW`, dazu Codec, Auflösung, fps und verworfene Frames.
Steht dort `SW` oder steigen die ⚠-Zähler, ist die Datei zu schwer für den Pi. Die Datei sollte so groß sein wie die Kachel,
nicht wie das Original. Am besten **auf dem PC** umwandeln (auf dem Pi selbst dauert das sehr lange):

```bash
# Pi 4: H.264, 4:2:0, passend zur Kachelgröße (hier 960x540), 25/30 fps, ohne Ton
ffmpeg -i input.mp4 -vf "scale=960:-2,fps=30,format=yuv420p" -c:v libx264 -profile:v high -level 4.0 \
       -preset slow -crf 22 -an output.mp4

# Pi 5: HEVC (H.265), hier hat nur HEVC einen Hardware-Decoder
ffmpeg -i input.mp4 -vf "scale=960:-2,fps=30,format=yuv420p" -c:v libx265 -preset medium -crf 24 -an output.mp4
```

Typische Fallen: 4:4:4- oder 10-bit-H.264 (der Pi-4-Decoder kann nur 8-bit 4:2:0), 1080p60 in einer kleinen Kachel,
und 4K-Dateien. Dasselbe gilt für RTSP-Quellen: Encoder auf die Kachelgröße und `yuv420p` stellen.

Neu unter **Performance** im Dashboard: globale und kachelweise Hardware-Decoder-Wahl, Decoder-Threads und `nice`.
Die Decoder laufen mit niedrigerer Priorität, damit Web-UI, X und SSH bedienbar bleiben. Der Kopf des Dashboards
zeigt CPU-Last, Temperatur, freien RAM sowie Unterspannung/Drosselung (`vcgencmd get_throttled`).

## Einstellungen (`POST /api/settings`)

| Key | Default | Bedeutung |
|---|---|---|
| `vo` | `xv` | Video-Output. `gpu` liefert eine schärfere Einblendung „NO SIGNAL“ (das OSD wird bei `xv` mit dem Video skaliert), ausprobieren |
| `hwdec` | `auto` | Hardware-Dekodierung |
| `decoder_threads` | `2` | Software-Decoder-Threads **pro Kachel** |
| `stretch` | `true` | `true` = Bild füllt die Kachel, `false` = Letterbox innerhalb der Kachel |
| `gap` | `4` | Standard-Abstand für Vorlagen (px) |
| `watchdog` | `true` | Auto-Reconnect an/aus |
| `freeze_timeout` | `12` | Sekunden ohne Fortschritt → Stream gilt als eingefroren |
| `nice` | `5` | Priorität der Decoder (0 = normal, 19 = niedrigste) |
| `overload_guard` | `true` | Watchdog verschiebt Reconnects, solange die CPU überlastet ist |
| `extra_mpv_args` | `[]` | zusätzliche mpv-Argumente für alle Kacheln |

Settings, die den mpv-Start betreffen, wirken beim nächsten Play bzw. Reconnect der jeweiligen Kachel.

## HTTP-API (Kurzfassung)

Siehe [API.md](API.md) für alle Endpunkte.

```bash
# 2x2-Raster
curl -X POST http://pi:5000/api/layout/template -H 'Content-Type: application/json' -d '{"template":"2x2"}'

# Kachel 1 mit Kamera starten
curl -X POST http://pi:5000/api/zones/1/play -H 'Content-Type: application/json' \
     -d '{"source":"rtsp://admin:pw@10.0.0.11:554/stream2","name":"CAM 1"}'

# Audio auf Kachel 2
curl -X POST http://pi:5000/api/audio -H 'Content-Type: application/json' -d '{"zone":2}'

# Preset laden
curl -X POST http://pi:5000/api/presets/Show%20A/load
```

## Troubleshooting

```bash
multiviewer-setup status                           # Version, Betriebsart, Dienste
sudo systemctl status x11-server video-player
tail -f /opt/rpi-video-player/logs/app.log        # inkl. "Watchdog: zone X ... restart"
DISPLAY=:1 xdotool search --name '^mvzone-'        # laufende Kachel-Fenster
cat /opt/rpi-video-player/config/state.json        # aktueller Zustand
```

- **Kachel bleibt schwarz:** Quelle prüfen mit `DISPLAY=:1 mpv <url>`. Bei RTSP Benutzer/Passwort in der URL kontrollieren.
- **HDMI-CEC reagiert nicht:** Am Bildschirm muss CEC eingeschaltet sein (heißt je nach Hersteller z. B. *Anynet+*,
  *VIERA Link*, *Bravia Sync*, *SimpLink*). Status „no reply“ heißt: Niemand antwortet an der Adresse des Bildschirms.
  Prüfen mit `cec-ctl -d /dev/cec0 --playback` und `cec-ctl -d /dev/cec0 --to 0 --give-device-power-status`
  (Pi 4: `cec0` = HDMI 1, `cec1` = HDMI 2). Der Benutzer braucht die Gruppe `video` (Kiosk: eingerichtet).
  Lässt sich der Bildschirm nach Standby nicht mehr einschalten, nimmt er vermutlich das Hotplug-Signal weg; dann hilft
  auf dem Pi ein fest gesetzter Ausgang in der Kernel-Befehlszeile, z. B. `video=HDMI-A-1:1920x1080@60D`.
- **Verschieben startet den Feed neu:** `xdotool` fehlt (`sudo apt install xdotool`).
- **Desktop: Start ohne Reaktion:** Läuft schon eine Instanz, öffnet ein weiterer Start nur die Web-UI. Log: `~/.local/share/multiviewer/logs/app.log`.
- **Kacheln überlagern sich falsch:** Mit „⬆ Front“ / „⬇ Back“ die Stapelreihenfolge ändern (wichtig für Bild-in-Bild).

## Dateistruktur

Installiert (Linux):

```
/opt/rpi-video-player/            # Pfad wie im Original (pi-netboot baut darauf auf)
├── src/
│   ├── video_controller.py       # Flask-API + Startlogik, nur eine Instanz
│   ├── multiviewer.py            # Kachel-Verwaltung, Vorlagen, Watchdog, Persistenz
│   ├── zone_player.py            # ein mpv-Prozess pro Kachel (IPC, Overlay, xdotool)
│   ├── layout_manager.py         # Layout-Presets
│   ├── platform_support.py       # Unterschiede Linux/Windows (IPC, Fenster, Monitore, Einzelinstanz)
│   ├── cec.py                    # Bildschirm per HDMI-CEC (cec-ctl)
│   └── tray.py                   # Tray-Symbol (nur Windows)
├── web/                          # Dashboard
├── version.txt
├── config/                       # Desktop-Betrieb: ~/.local/share/multiviewer/config
│   ├── state.json                # letzter Zustand (Resume nach Reboot)
│   └── layouts.json              # Presets
├── data/videos/                  # Uploads
└── logs/                         # app.log, error.log, multiviewer.pid
/usr/bin/multiviewer              # Start im Desktop-Betrieb, --quit
/usr/bin/multiviewer-setup        # Betriebsart: kiosk | desktop | status
/usr/lib/systemd/system/          # x11-server.service, video-player.service, video-player.timer
/etc/default/multiviewer          # Kiosk: Port, Ausgang, Auflösung
/usr/share/applications/          # Menüeinträge „Multiviewer“, „Multiviewer beenden“
```

Windows: alles in `C:\multiviewer` (`multiviewer.exe`, `_internal\`, `mpv\`, `config\`, `data\`, `logs\`).

Im Repo:

```
src/, web/                        # Programm (für alle Plattformen gleich)
linux/                            # Paketbeschreibung (nfpm.yaml), multiviewer-setup, systemd-Units, Paketskripte
windows/                          # install.ps1, starten.bat, stoppen.bat, log-anzeigen.bat
install.sh                        # Einzeiler für Linux: Paket vom neuesten Release installieren
.github/workflows/                # linux.yml (Pakete + Installationstests), windows.yml (EXE + Selbsttest)
```

## Issues & Beiträge

Fehler und Wünsche bitte als Issue: https://github.com/pilo1337/multiviewer/issues

## Lizenz

MIT (wie das Original), siehe LICENSE. Basiert auf
[keep-on-walking/raspberry-pi-single-zone-video-player](https://github.com/keep-on-walking/raspberry-pi-single-zone-video-player).
