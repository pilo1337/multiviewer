"""
Windows tray icon (notification area): open the web UI, open the log, quit.
Only used on Windows; needs pystray + Pillow (requirements-windows.txt).
"""

import os
import socket
import threading
import webbrowser


def icon_image(size=64):
    """2x2 tile grid on blue, drawn at runtime (no image file needed)."""
    from PIL import Image, ImageDraw
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    r = size // 8
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=r, fill=(37, 99, 235, 255))
    pad, gap = size * 0.16, size * 0.08
    cell = (size - 2 * pad - gap) / 2
    for i in range(2):
        for j in range(2):
            x, y = pad + i * (cell + gap), pad + j * (cell + gap)
            d.rounded_rectangle([x, y, x + cell, y + cell], radius=max(1, size // 32),
                                fill=(255, 255, 255, 255) if (i, j) != (1, 1) else (147, 197, 253, 255))
    return img


def save_ico(path):
    """Program icon for the .exe (used by the build)."""
    icon_image(256).save(path, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])


def _lan_ip():
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except OSError:
        return None


def start(port, log_file, on_quit, version=""):
    """Show the tray icon in a background thread. on_quit() is called from the menu."""
    import pystray

    url = f"http://localhost:{port}"
    ip = _lan_ip()
    title = "Multiviewer" + (f" {version}" if version else "")
    info = f"{title} – {ip}:{port}" if ip else f"{title} – Port {port}"

    def open_ui(icon, item):
        webbrowser.open(url)

    def open_log(icon, item):
        if os.path.exists(log_file):
            os.startfile(log_file)  # noqa: S606 - Windows only

    def quit_app(icon, item):
        icon.visible = False
        icon.stop()
        on_quit()

    menu = pystray.Menu(
        pystray.MenuItem(info, None, enabled=False),
        pystray.Menu.SEPARATOR,
        pystray.MenuItem("Web-UI öffnen", open_ui, default=True),
        pystray.MenuItem("Log öffnen", open_log),
        pystray.Menu.SEPARATOR,
        pystray.MenuItem("Beenden", quit_app),
    )
    icon = pystray.Icon("multiviewer", icon_image(), info, menu)
    threading.Thread(target=icon.run, name="tray", daemon=True).start()
    return icon
