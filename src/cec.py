"""
HDMI-CEC: switch the connected screen on/off, select its input, read its power state.

Linux only, through the kernel CEC framework (/dev/cecN) and `cec-ctl` from v4l-utils.
Raspberry Pi 4/5 have CEC on both HDMI ports (cec0 = HDMI-1, cec1 = HDMI-2). PCs usually have
no CEC on their graphics card; a Pulse-Eight USB-CEC adapter also shows up as /dev/cecN.
Windows: not supported (available() is False).
"""

import glob
import os
import re
import shutil
import subprocess
import threading
import time

import platform_support as plat

TV = "0"            # logical address of the TV
BROADCAST = "15"
OSD_NAME = "Multiviewer"
INPUTS = ("self", "1", "2", "3")

_PA_RE = re.compile(r"Physical Address\s*:\s*([0-9a-fA-F]\.[0-9a-fA-F]\.[0-9a-fA-F]\.[0-9a-fA-F])")
_LA_RE = re.compile(r"Logical Address(?:es)?\s*:\s*(\d+)")
_PWR_RE = re.compile(r"pwr-state:\s*([a-z][a-z -]*?)\s*\(0x0?([0-3])\)", re.I)
_POWER = {"0": "on", "1": "standby", "2": "turning-on", "3": "turning-off"}


class CecError(RuntimeError):
    pass


def parse_physical_address(text):
    m = _PA_RE.search(text or "")
    return m.group(1).lower() if m else None


def parse_power(text):
    """Power state from `cec-ctl --give-device-power-status` output."""
    text = text or ""
    m = _PWR_RE.search(text)
    if m:
        return _POWER.get(m.group(2), "unknown")
    if re.search(r"Not Acknowledged|NACK", text, re.I):
        return "no-reply"       # nothing answers at the TV address (CEC off on the screen, cable)
    return "unknown"


class Cec:
    def __init__(self, get_settings):
        self._settings = get_settings
        self._lock = threading.Lock()
        self._configured = set()
        self._last_device = None    # device that last had a screen with a valid address
        self._pending = None        # background "switch to this player" after power on
        self.last_message = None    # result of the last background action (shown in status)

    # -- discovery --------------------------------------------------------------
    @staticmethod
    def tool():
        return shutil.which("cec-ctl")

    @staticmethod
    def devices():
        return sorted(glob.glob("/dev/cec[0-9]*"))

    def _info(self, dev):
        return self._run(dev, [], check=False, configure=False)

    def device(self):
        """Configured device, or the first one with a screen attached (valid physical address)."""
        want = (self._settings().get("cec_device") or "").strip()
        if want:
            return want
        devs = self.devices()
        for d in devs:
            pa = parse_physical_address(self._info(d))
            if pa and pa != "f.f.f.f":
                self._last_device = d
                return d
        # Screen in standby often drops hotplug, then no device has a valid address:
        # stay with the one that last had a screen (Pi 4 with the monitor on HDMI 2 = cec1)
        if self._last_device in devs:
            return self._last_device
        return devs[0] if devs else None

    def unavailable_reason(self):
        if plat.IS_WINDOWS:
            return "HDMI-CEC is not supported on Windows"
        if not self.tool():
            return "cec-ctl not found (package v4l-utils)"
        dev = (self._settings().get("cec_device") or "").strip()
        if dev and not os.path.exists(dev):
            return f"{dev} does not exist"
        if not dev and not self.devices():
            return "no CEC device (/dev/cec*)"
        return None

    def available(self):
        return self.unavailable_reason() is None

    # -- low level --------------------------------------------------------------
    def _run(self, dev, args, check=True, configure=True, timeout=10):
        if configure:
            self._configure(dev)
        cmd = [self.tool() or "cec-ctl", "-d", dev, *args]
        try:
            p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        except subprocess.TimeoutExpired as e:
            raise CecError(f"cec-ctl timed out: {' '.join(args)}") from e
        out = (p.stdout or "") + (p.stderr or "")
        if check and p.returncode != 0:
            raise CecError(out.strip().splitlines()[-1] if out.strip() else f"cec-ctl exit {p.returncode}")
        return out

    def _configure(self, dev):
        """Register as playback device once per device (claims a logical address, sets the OSD name)."""
        if dev in self._configured:
            return
        self._run(dev, ["--playback", "--osd-name", OSD_NAME], configure=False)
        self._configured.add(dev)

    def _dev(self):
        reason = self.unavailable_reason()
        if reason:
            raise CecError(reason)
        dev = self.device()
        if not dev:
            raise CecError("no CEC device")
        return dev

    # -- public API -------------------------------------------------------------
    def status(self, quick=False):
        """quick: only whether CEC is usable and which device (no traffic on the CEC bus)."""
        reason = self.unavailable_reason()
        res = {"available": reason is None, "reason": reason, "devices": [] if reason else self.devices(),
               "device": None, "physical_address": None, "power": None,
               "switch_input_on_power": bool(self._settings().get("cec_switch_input", True))}
        if reason:
            return res
        with self._lock:
            dev = self.device()
            res["device"] = dev
            if not dev or quick:
                return res
            try:
                res["physical_address"] = parse_physical_address(self._run(dev, [], configure=True))
                res["power"] = parse_power(self._run(dev, ["--to", TV, "--give-device-power-status"], check=False))
            except CecError as e:
                res["error"] = str(e)
        if self.last_message:
            res["message"] = self.last_message
        return res

    def power(self, on):
        self.last_message = None
        with self._lock:
            dev = self._dev()
            if not on:
                self._run(dev, ["--to", TV, "--standby"])
                return {"ok": True, "power": "standby"}
            # Image View On works without a valid own address (sent as unregistered device)
            self._run(dev, ["--to", TV, "--image-view-on"])
        switching = bool(self._settings().get("cec_switch_input", True))
        if switching:
            # The screen raises hotplug only a few seconds after waking up; until then this player
            # has no valid address and cannot announce itself. Wait for it in the background.
            self._pending = threading.Thread(target=self._switch_when_ready, args=(dev,), daemon=True)
            self._pending.start()
        return {"ok": True, "power": "on", "switching_to_self": switching}

    def _switch_when_ready(self, dev, timeout=20.0):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            time.sleep(1.5)
            with self._lock:
                pa = parse_physical_address(self._run(dev, [], check=False, configure=False))
                if pa and pa != "f.f.f.f":
                    try:
                        self._configured.discard(dev)      # address changed: register again
                        self._active_source(dev)
                        self.last_message = None
                    except CecError as e:
                        self.last_message = f"switch to this player failed: {e}"
                    return
        self.last_message = ("screen is on, but this player got no valid HDMI address within "
                             f"{int(timeout)} s (hotplug), so it could not switch the input")

    def select_input(self, inp):
        """inp: "self" (this player) or 1..3 (HDMI input of the screen, as physical address N.0.0.0)."""
        inp = str(inp).strip().lower()
        if inp not in INPUTS:
            raise ValueError('input must be "self" or 1..3')
        with self._lock:
            dev = self._dev()
            if inp == "self":
                self._active_source(dev)
            else:
                pa = f"{inp}.0.0.0"
                # Most screens follow an Active Source announcement for that input; some only
                # react to Set Stream Path. Send both.
                self._run(dev, ["--to", BROADCAST, "--active-source", f"phys-addr={pa}"])
                self._run(dev, ["--to", BROADCAST, "--set-stream-path", f"phys-addr={pa}"], check=False)
        self.last_message = None
        return {"ok": True, "input": inp}

    def _active_source(self, dev):
        pa = parse_physical_address(self._run(dev, []))
        if not pa or pa == "f.f.f.f":
            raise CecError("this player has no valid HDMI address (f.f.f.f): the screen sends no hotplug "
                           "signal, e.g. in standby or CEC/HDMI link switched off")
        self._run(dev, ["--to", BROADCAST, "--active-source", f"phys-addr={pa}"])
