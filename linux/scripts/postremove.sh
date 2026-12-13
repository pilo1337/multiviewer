#!/bin/sh
# Nach dem Entfernen. Presets, Videos und Logs in /opt/rpi-video-player bleiben stehen.
if [ -d /run/systemd/system ]; then systemctl daemon-reload >/dev/null 2>&1 || true; fi
case "${1:-}" in
    remove|purge|0)
        echo "multiviewer entfernt. Daten liegen weiter in /opt/rpi-video-player (config, data, logs)."
        ;;
esac
exit 0
