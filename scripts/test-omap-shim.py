#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Exercise the POSIX boot shim with isolated substitutes for Bookeen hardware."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SHIM = ROOT / "omap3611/shim/boordr"


class BootShimTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.ko = self.root / "koreader"
        self.ko.mkdir()
        self.log = self.root / "shim.log"
        self.sens = self.root / "sensitivity"
        self.light = self.root / "brightness"
        self.sens.write_bytes(b"C31")
        self.light.write_text("0\n")
        (self.root / "mounts").write_text("fat /mnt/fat vfat rw 0 0\n")
        (self.root / "interrupts").write_text("181: 7 GPIO etk2136\n")
        self.stub("power", '''[ "$*" = '1 etk2136' ] || exit 98
printf 'ioctl return %s\\n' "$MOCK_IOCTL"
exit "$MOCK_EXIT"''')
        self.stub("cat", f'''if [ "$1" = "$MOCK_SENS" ]; then
    if [ "$MOCK_READBACK" != normal ]; then
        printf '%s' "$MOCK_READBACK"
    else
        case "$("{shutil.which('cat')}" "$1")" in
            ('CE1 ') printf CE1;;
            (*) printf C31;;
        esac
    fi
else exec "{shutil.which('cat')}" "$@"; fi''')
        # Avoid claiming cyevd exists indefinitely during the kill loop.
        self.stub("killall", 'if [ "$2" = cyevd ]; then : > "$MOCK_CYEVD_STOPPED"; fi')
        self.stub("pidof", '[ "$1" = cyevd ] && [ ! -e "$MOCK_CYEVD_STOPPED" ]')
        self.stub("cyevd.sh", 'exit 0')
        self.stub("sleep", f'''if [ "$1" = 5 ]; then
    count=0
    until [ -e "$MOCK_STOCK_STARTED" ] || [ "$count" -ge 30 ]; do
        "{shutil.which('sleep')}" 0.02
        count=$((count+1))
    done
fi''')
        self.stub("boordr.stock", ': > "$MOCK_STOCK_STARTED"')
        self.stub("koreader/koreader.sh", '''[ "$KO_DONT_GRAB_INPUT $KO_VIA_BOORDR_SHIM" = '1 1' ] || exit 99
: > "$MOCK_KO_STARTED"''')
        self.env = os.environ | {
            "PATH": f"{self.root}:{os.environ['PATH']}",
            "MOCK_IOCTL": "0", "MOCK_EXIT": "0", "MOCK_READBACK": "normal",
            "MOCK_SENS": str(self.sens),
            "MOCK_CYEVD_STOPPED": str(self.root / "cyevd-stopped"),
            "MOCK_STOCK_STARTED": str(self.root / "stock-started"),
            "MOCK_KO_STARTED": str(self.root / "ko-started"),
        }
        script = SHIM.read_text()
        paths = {
            "/mnt/fat/koreader": "koreader", "/mnt/fat/shim.log": "shim.log",
            "/proc/mounts": "mounts", "/proc/interrupts": "interrupts",
            "/mnt/app/boordr.stock": "boordr.stock", "/mnt/fat/wifi_up.sh": "wifi_up.sh",
            "/etc/init.d/cyevd.sh": "cyevd.sh", "/sbin/power": "power",
            "/proc/ts_sensibility": "sensitivity",
            "/sys/class/leds/frontlight/brightness": "brightness",
        }
        for path, replacement in paths.items():
            script = script.replace(path, str(self.root / replacement))
        self.sandbox = self.root / "boordr"
        self.sandbox.write_text(script)

    def stub(self, name, body):
        target = self.root / name
        target.write_text(f"#!/bin/sh\n{body}\n")
        target.chmod(0o755)

    def boot(self, *, status=101, stock=False, reader=True):
        result = subprocess.run(
            ["sh", str(self.sandbox)], env=self.env, capture_output=True, timeout=5
        )
        self.assertEqual(result.returncode, status, result.stderr.decode())
        self.assertEqual((self.root / "stock-started").exists(), stock, self.log.read_text() if self.log.exists() else "")
        self.assertEqual((self.root / "ko-started").exists(), reader)

    def test_wakes_directly_with_stock_ce1_framing(self):
        self.boot()
        self.assertEqual(self.sens.read_bytes(), b"CE1 ")
        self.assertEqual(self.light.read_text(), "132\n")
        self.assertIn("CE1", self.log.read_text())

    def test_keeps_nonzero_frontlight(self):
        self.light.write_text("47\n")
        self.boot()
        self.assertEqual(self.light.read_text(), "47\n")

    def test_uses_stock_warmup_after_ioctl_error(self):
        self.env["MOCK_IOCTL"] = "-1"
        self.boot(stock=True)
        self.assertEqual(self.sens.read_bytes(), b"C31")
        self.assertEqual(self.light.read_text(), "0\n")

    def test_uses_stock_warmup_after_helper_error(self):
        self.env["MOCK_EXIT"] = "1"
        self.boot(stock=True)
        self.assertEqual(self.sens.read_bytes(), b"C31")

    def test_uses_stock_warmup_after_sensitivity_write_error(self):
        self.sens.unlink()
        self.sens.mkdir()  # Root can write mode-restricted files, but not a directory.
        self.boot(stock=True)
        self.assertIn("sensitivity write failed", self.log.read_text())

    def test_uses_stock_warmup_after_sensitivity_readback_mismatch(self):
        self.env["MOCK_READBACK"] = "C31"
        self.boot(stock=True)
        self.assertIn("readback mismatch", self.log.read_text())

    def test_disabled_starts_only_stock(self):
        (self.ko / ".disabled").touch()
        self.boot(status=0, stock=True, reader=False)
        self.assertEqual(self.sens.read_bytes(), b"C31")

    def test_public_installer_embeds_the_same_shim(self):
        installer = (ROOT / "installer/cybook_upgrade").read_bytes()
        embedded = installer.split(b"<<'SHIM_OMAP_EOF'\n", 1)[1].split(b"\nSHIM_OMAP_EOF\n", 1)[0] + b"\n"
        self.assertEqual(embedded, SHIM.read_bytes())


if __name__ == "__main__":
    unittest.main()
