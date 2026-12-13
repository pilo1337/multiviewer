#!/bin/bash
# =============================================================================
# Multiviewer unter Linux installieren oder aktualisieren
# (Raspberry Pi, Netboot-Master, PCs mit Debian/Ubuntu/Raspberry Pi OS, Fedora, openSUSE)
#
#   curl -sSL https://raw.githubusercontent.com/pilo1337/multiviewer/main/install.sh | sudo bash
#       Paket vom neuesten Release installieren, Kiosk-Betrieb einrichten
#       (eigener X-Server, Start beim Booten, Benutzer videoplayer)
#   ... | sudo bash -s -- --user pi --output HDMI-2 --mode 1920x1080
#       Optionen werden an "multiviewer-setup kiosk" weitergegeben
#   ... | sudo bash -s -- --desktop
#       Start in der Desktop-Sitzung des aufrufenden Benutzers statt Kiosk
#   ... | sudo bash -s -- --no-setup
#       nur installieren bzw. aktualisieren, Betriebsart unverändert lassen
#
# Ein erneuter Aufruf aktualisiert. Presets, Videos und Logs bleiben erhalten.
# Eine frühere Installation durch das alte install.sh (venv) übernimmt das Paket.
# =============================================================================
set -Eeuo pipefail

REPO=pilo1337/multiviewer
BASE=https://github.com/$REPO/releases/latest/download
MODE=kiosk
ARGS=()
while (( $# )); do
    case $1 in
        --desktop)  MODE=desktop; shift ;;
        --no-setup) MODE=none; shift ;;
        *) ARGS+=("$1"); shift ;;
    esac
done

die() { printf '\033[31mFehler:\033[0m %s\n' "$*" >&2; exit 1; }
(( EUID == 0 )) || die "Bitte als root ausführen: curl -sSL https://raw.githubusercontent.com/$REPO/main/install.sh | sudo bash"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
chmod 755 "$TMP"   # apt liest lokale Pakete als Benutzer _apt

fetch() {
    local name=$1
    echo "==> Lade $name"
    if command -v curl >/dev/null; then
        curl -fsSL -o "$TMP/$name" "$BASE/$name" || die "Download fehlgeschlagen: $BASE/$name"
    else
        wget -q -O "$TMP/$name" "$BASE/$name" || die "Download fehlgeschlagen: $BASE/$name"
    fi
}

if command -v apt-get >/dev/null; then
    fetch multiviewer_all.deb
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y "$TMP/multiviewer_all.deb"
elif command -v dnf >/dev/null; then
    fetch multiviewer.noarch.rpm
    dnf install -y "$TMP/multiviewer.noarch.rpm" || \
        die "Installation fehlgeschlagen. Unter Fedora/RHEL kommt mpv aus RPM Fusion (bzw. EPEL), siehe README."
elif command -v zypper >/dev/null; then
    fetch multiviewer.noarch.rpm
    zypper --non-interactive install --allow-unsigned-rpm "$TMP/multiviewer.noarch.rpm"
else
    die "Kein apt, dnf oder zypper gefunden. Paket bitte von https://github.com/$REPO/releases installieren."
fi

echo "==> Installiert: $(cat /opt/rpi-video-player/version.txt 2>/dev/null || echo '?')"

case $MODE in
    kiosk)
        multiviewer-setup kiosk "${ARGS[@]}"
        ;;
    desktop)
        user=${SUDO_USER:-}
        [[ -n $user && $user != root ]] || die "--desktop bitte mit sudo als der Desktop-Benutzer aufrufen."
        sudo -u "$user" -H multiviewer-setup desktop
        ;;
    none)
        echo "Betriebsart unverändert (multiviewer-setup status)."
        ;;
esac
