# KOReader for the Cybook Odyssey HD FrontLight

A reversible boot shim that runs [KOReader](https://koreader.rocks/) on the Bookeen
Cybook Odyssey HD FrontLight family — the original `CYBOY3F-BK` (OMAP3611) and the
`CYBOY5F` FrontLight 2 — and keeps the stock Bookeen reader as a fallback.

This is not a firmware image. The bootloader, kernel and NAND are untouched. The only
change outside the user partition is the launcher at `/mnt/app/boordr`; the original
40 MB stock reader stays on the device as `/mnt/app/boordr.stock`.

Two models are known to work, with different levels of support:

- `CYBOY5F` — Odyssey HD FrontLight 2, firmware build 11 (Feb 2015), Linux 3.0.8+,
  AllWinner A13, 758×1024 screen, glibc 2.11.1. This is the unit the installer,
  plugin, shim and scripts in this repository were built and tested on by the
  upstream author.
- `CYBOY3F-BK` — the original Odyssey HD FrontLight (TI OMAP3611, Linux 2.6.32,
  glibc 2.8). A different machine, tested separately by this fork's maintainer:
  the KOReader side runs with the runtime patches in
  [`omap3611/`](omap3611/README.md); the device facts and pitfalls are in
  [docs/OMAP3611.md](docs/OMAP3611.md). **The CYBOY5F installer and plugin do not
  apply to it.** Jailbroken with soutade's GAME OVER — see
  [omap3611/README.md](omap3611/README.md#getting-root-first-jailbreak).

Other Bookeen models may work, but are untested.
Back up your books before starting; recovery is possible but not guaranteed.

## What it does

For the **`CYBOY5F`** unit (the installer, plugin and shim on this page):

- Runs KOReader from `/mnt/fat/koreader` instead of the stock reader.
- Stops `cyevd` while KOReader runs. The stock daemon grabs `event0/1/2` exclusively;
  without this, KOReader opens the input devices but receives no touch or button events.
- Restarts `cyevd` when falling back to the stock reader.
- Adds a KOReader menu for USB mass storage, ADB, returning to stock, and performance
  tuning.
- Adds a reader Home-button Quick Menu with a 10-step frontlight slider, TOC, night
  mode, rotation, full refresh, dictionary and file browser.
- Uses Home as a Back button, one level at a time, in menus and dialogs.
- Falls back to stock automatically after two quick KOReader crashes.
- Keeps the original reader at `/mnt/app/boordr.stock`.

For the **`CYBOY3F-BK`** (OMAP3611) unit — files in [`omap3611/`](omap3611/README.md):

- Runs KOReader from `/mnt/fat/koreader` through the `omap3611/shim/boordr` shim;
  the original reader is kept as `/mnt/app/boordr.stock`.
- Wakes the `etk2136` touchscreen directly and applies Bookeen's `CE1` sensitivity.
  The stock reader no longer has to load first. If direct setup fails, the shim
  uses the previous five-second stock warm-up. KOReader still starts with
  `KO_DONT_GRAB_INPUT=1` (EVIOCGRAB stops touch events on this kernel).
- Brings Wi‑Fi up from the stock `aplists.xml` (highest-priority saved network) so
  SSH is available in KOReader boots.
- Frontlight via `/sys/class/leds/frontlight/brightness`, battery/charging from the
  TWL4030 MADC, power off/reboot through sysvinit `halt`.
- The `CYBOY5F` plugin (USB/ADB modes, Home Quick Menu, performance menu) is **not**
  part of the OMAP3611 patch set and has not been tested there.

## Before installing

1. Copy the whole `Cybook` volume to your computer.
2. Free at least 100 MB on the reader.
3. Prepare a microSD recovery card if you can; see [docs/RECOVERY.md](docs/RECOVERY.md).

## Install

These steps are for the `CYBOY5F` unit (for `CYBOY3F-BK` see
[omap3611/README.md](omap3611/README.md)).

1. Download `cybook-koreader-full-*.zip`. It contains KOReader, the installer and the
   Cybook plugin.
2. Extract it into the **root** of the `Cybook` volume. You should end up with:
   ```
   Cybook/cybook_upgrade
   Cybook/koreader/koreader.sh
   ```
3. Eject the volume, unplug USB, and reboot.
4. Bookeen's supervisor runs `cybook_upgrade` once and removes it. KOReader starts.
5. On first start, set the home folder to your books, for example `Книжки`.

The installer writes `/mnt/fat/koreader-install.log`. If KOReader does not start, boot
the stock reader and read that log over USB.

## Daily use

The features below come from the `CYBOY5F` plugin; they are not available on
`CYBOY3F-BK` (see [omap3611/README.md](omap3611/README.md)).

**Home Quick Menu** — while reading, the Home button opens:

```
Frontlight        Night mode
Table of contents Rotate
Full refresh      Dictionary
File browser      (full-width row)
```

The frontlight dialog has a slider snapped to levels 1–10, **Min** (native hardware
minimum), **Off/On**, **Max**, and `−`/`+`. The side page-turn buttons also lower and
raise brightness while it is open. The setting is under
**Tools → Cybook: Home button**.

**Home as Back** — when a menu or dialog is open, Home backs out one level at a time.
This works for settings, TOC, dictionary/input dialogs, confirmations and file-manager
menus. The Quick Menu does not open while backing out. With no menu open, Home still
opens the Quick Menu in the reader and goes to the home folder in the file manager.

**USB mode** — copy books without rebooting:

**Tools → Cybook: USB, ADB, stock reader → USB mode**

KOReader closes, unmounts `/mnt/fat` and exposes it as a USB drive. Copy books, eject
from the computer, then unplug. KOReader returns automatically. Do not unplug before
ejecting; the FAT partition is exported as a block device.

**Back to stock** — use the same menu. It creates `koreader/.disabled`, restarts
`cyevd` and starts the stock reader. Delete `.disabled` to return to KOReader.

**Performance** — see [docs/PERFORMANCE.md](docs/PERFORMANCE.md). The short version:
disable Cover Browser, disable unused plugins, apply the fast UI profile, set full
refresh to every 6 pages, keep Wi-Fi off, and test suspend before relying on it.

## Updating

These steps are for the `CYBOY5F` unit. On `CYBOY3F-BK` the OTA update check is
disabled in `koreader.sh` (an update would overwrite the OMAP3611 patch files) — the
overlay has to be re-applied by hand after replacing KOReader, see
[omap3611/README.md](omap3611/README.md).

Boot the stock reader (plugin → Back to stock, or create `koreader/.disabled` and
reboot). Extract the latest full zip over the volume, reboot once, then remove
`koreader/.disabled`. The root `cybook_upgrade` refreshes the shim; the plugin is
replaced too.

For a normal KOReader-only update, replace the `koreader` folder while in stock. The
full zip includes the plugin; if you use the separate KOReader zip, keep
`koreader/plugins/cybook.koplugin` in place.

## Uninstall

With ADB root, while the stock reader is running:

```sh
./scripts/uninstall-via-adb.sh --purge --reboot
```

Or manually:

```sh
mount -o remount,rw /
mv -f /mnt/app/boordr.stock /mnt/app/boordr
sync
mount -o remount,ro /
reboot
```

Then delete the `koreader` folder from the user partition if desired.

## Recovery

Read [docs/RECOVERY.md](docs/RECOVERY.md) before you need it. It covers the `.disabled`
marker, the microSD `cybook_upgrade` recovery hooks, and restoring the stock reader via
ADB.

## Build

```sh
./scripts/build-koreader.sh
```

This uses the official `koreader/kobookeen` Docker image and the KOReader `bookeen`
target. The build directory is kept in `/tmp/cybook-koreader-build` so compiled paths do
not contain your home directory. See [docs/BUILDING.md](docs/BUILDING.md) for the
`download.gnome.org` workaround and release packaging.

## Documentation

- [Install](docs/INSTALL.md)
- [Cybook plugin](docs/PLUGIN.md)
- [Performance](docs/PERFORMANCE.md)
- [How it works](docs/HOW-IT-WORKS.md)
- [Recovery](docs/RECOVERY.md)
- [Troubleshooting](docs/TROUBLESHOOTING.md)
- [Building](docs/BUILDING.md)
- [Device notes](docs/DEVICE-NOTES.md)
- [OMAP3611 (CYBOY3F-BK) notes](docs/OMAP3611.md)
- [KOReader settings](docs/SETTINGS.md)

## Credits and license

KOReader and its Bookeen target are maintained by the KOReader project. The
mode-switching shim, plugin and preflight ideas are adapted from
[bruthethe/saraiva-lev-koreader](https://github.com/bruthethe/saraiva-lev-koreader);
see [CREDITS.md](CREDITS.md).

Code and documentation are AGPL-3.0-or-later; see [LICENSE](LICENSE). The exact
KOReader source revision is recorded in [SOURCE.md](SOURCE.md).
