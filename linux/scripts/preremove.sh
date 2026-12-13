#!/bin/sh
# Vor dem Entfernen (deb: remove/purge, rpm: 0). Bei Updates nichts tun.
case "${1:-}" in
    remove|purge|0)
        systemctl disable x11-server.service video-player.timer >/dev/null 2>&1 || true
        rm -f /etc/systemd/system/*.wants/x11-server.service /etc/systemd/system/*.wants/video-player.timer
        if [ -d /run/systemd/system ]; then
            systemctl stop video-player.timer video-player.service x11-server.service >/dev/null 2>&1 || true
        fi
        ;;
esac
exit 0
