#!/bin/sh
# Nach Installation/Update des Pakets (deb: configure [alte Version], rpm: 1 = neu, 2 = Update)
set -e
APP=/opt/rpi-video-player
UPGRADE=0
case "${1:-}" in
    configure) [ -n "${2:-}" ] && UPGRADE=1 ;;
    2) UPGRADE=1 ;;
esac
systemd_running() { [ -d /run/systemd/system ]; }

# Aktivieren/Deaktivieren auch ohne laufendes systemd (Container, chroot beim Image-Bau):
# Status über die Links in *.wants/, bei Bedarf Links selbst setzen
unit_enabled() { ls /etc/systemd/system/*.wants/"$1" >/dev/null 2>&1; }
unit_enable() {   # unit target
    systemctl enable "$1" >/dev/null 2>&1 || true
    if ! unit_enabled "$1"; then
        mkdir -p "/etc/systemd/system/$2.wants"
        ln -sf "/usr/lib/systemd/system/$1" "/etc/systemd/system/$2.wants/$1"
    fi
}
unit_disable() {
    systemctl disable "$1" >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/*.wants/"$1"
}

mkdir -p "$APP/config" "$APP/data/videos" "$APP/logs"

# --- Übernahme einer Installation durch das frühere install.sh ----------------
# Erkennbar an Units in /etc/systemd/system, die das venv starten. Diese würden die Units
# des Pakets verdecken. Benutzer und Aktivierung werden übernommen, die alten Dateien gesichert.
OLD=/etc/systemd/system/video-player.service
if [ -f "$OLD" ] && grep -q "$APP/venv" "$OLD"; then
    BACKUP=/var/backups/multiviewer/$(date +%Y%m%d-%H%M%S)
    olduser=$(sed -n 's/^User=//p' "$OLD" | head -n 1)
    en_x=0; en_t=0
    if unit_enabled x11-server.service; then en_x=1; fi
    if unit_enabled video-player.timer; then en_t=1; fi
    unit_disable x11-server.service
    unit_disable video-player.timer
    mkdir -p "$BACKUP"
    for f in x11-server.service video-player.service video-player.timer; do
        if [ -f "/etc/systemd/system/$f" ]; then mv "/etc/systemd/system/$f" "$BACKUP/"; fi
    done
    if [ -d "$APP/venv" ]; then mv "$APP/venv" "$BACKUP/venv"; fi
    if [ -n "$olduser" ] && [ "$olduser" != videoplayer ]; then
        for u in x11-server.service video-player.service; do
            mkdir -p "/etc/systemd/system/$u.d"
            printf '[Service]\nUser=%s\n' "$olduser" > "/etc/systemd/system/$u.d/20-user.conf"
        done
    fi
    if systemd_running; then systemctl daemon-reload || true; fi
    if [ "$en_x" = 1 ]; then unit_enable x11-server.service multi-user.target; fi
    if [ "$en_t" = 1 ]; then unit_enable video-player.timer timers.target; fi
    echo "multiviewer: bisherige Installation (install.sh) übernommen, Benutzer ${olduser:-videoplayer}."
    echo "multiviewer: alte Unit-Dateien und venv gesichert in $BACKUP"
fi

# Alter Single-Zone-Watchdog beendet bei jedem Neustart ALLE mpv-Prozesse und würde den Multiviewer abschießen
if [ -f /etc/systemd/system/stream-watchdog.service ]; then
    unit_disable stream-watchdog.service
    if systemd_running; then systemctl stop stream-watchdog.service >/dev/null 2>&1 || true; fi
    mkdir -p /var/backups/multiviewer
    mv /etc/systemd/system/stream-watchdog.service /var/backups/multiviewer/
    echo "multiviewer: alten stream-watchdog.service deaktiviert und nach /var/backups/multiviewer verschoben"
fi

# Datenordner gehören dem Kiosk-Benutzer, falls es ihn gibt
kuser=$(sed -n 's/^User=//p' /etc/systemd/system/video-player.service.d/20-user.conf 2>/dev/null | tail -n 1)
kuser=${kuser:-videoplayer}
if id "$kuser" >/dev/null 2>&1; then
    chown -R "$kuser:" "$APP/config" "$APP/data" "$APP/logs" || true
fi

# Menü und Symbol bekannt machen (falls die Werkzeuge vorhanden sind)
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t /usr/share/icons/hicolor || true

if systemd_running; then
    systemctl daemon-reload || true
    # Update: laufenden Kiosk-Dienst mit der neuen Version neu starten
    systemctl try-restart video-player.service >/dev/null 2>&1 || true
fi

if [ "$UPGRADE" = 0 ] && ! unit_enabled x11-server.service; then
    echo
    echo "Multiviewer installiert. Betriebsart festlegen:"
    echo "  sudo multiviewer-setup kiosk     eigener X-Server, Start beim Booten (Pi, Netboot, ohne Desktop)"
    echo "  multiviewer-setup desktop        Start in der Desktop-Sitzung des Benutzers"
    echo "  oder direkt über das Anwendungsmenü: Multiviewer"
fi
exit 0
