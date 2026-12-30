# Changelog

## Unreleased

- OMAP3611: on Wi-Fi restore, start DHCP only when the live supplicant has an
  enabled boot-managed network or accepts at least one saved KOReader network.
  Remove incomplete entries after errors and continue trying the remaining
  saved networks.

## v0.7.2 — 2026-12-29

- OMAP3611 (`CYBOY3F-BK`): wake the `etk2136` directly and apply Bookeen's `CE1`
  touchscreen sensitivity before launching KOReader. The stock reader no longer
  loads on normal boots; direct wake without the sensitivity setting could make
  taps sluggish or leave the top menu unresponsive.
- If direct touchscreen setup fails, use the same five-second stock warm-up as
  before. Keep the original `ebrmain` boot and SD rescue path, preserve nonzero
  frontlight levels, and initialize the frontlight to 132 if it starts at zero.
- Include the reviewed OMAP framebuffer ABI, input handling, battery, and saved
  Wi-Fi restore fixes already in the overlay. The CYBOY5F code path is unchanged.

## v0.7.1 — 2026-12-25

- OMAP3611: KOReader's Wi‑Fi manager works on the CYBOY3F-BK
  (`BookeenOmap:initNetworkManager()`): interface `tiwlan0`,
  `wpa_supplicant -Dtiwlan` control socket, `/etc/init.d/wlan` for the driver
  and busybox-safe `udhcpc`; `turnOnWifi` also runs DHCP when the supplicant
  auto-associates. The KOReader / ZenOS Wi‑Fi panel shows the connection, scans
  and joins networks, and KindleFetch searches/downloads work. The `wifiauto`
  boot watchdog link is dropped (it kills `-Dtiwlan` supplicants).
- Docs: the **GAME OVER** jailbreak is linked in `omap3611/README.md`
  ("Getting root first": image, SHA-256, steps) and from `README.md` /
  `docs/OMAP3611.md`.

## v0.7.0 — 2026-12-25

- New **`omap3611/`** support files for the original Odyssey HD FrontLight
  (`CYBOY3F-BK`, TI OMAP3611, Linux 2.6.32, glibc 2.8), running the same stock
  `bookeen` KOReader build:
  - `overlay/` — OMAP branch of `device.lua` (input mapping, single-touch
    `etk2136` handling, power off/reboot via `/sbin/poweroff -f`), `powerd.lua`
    (frontlight sysfs, battery via the TWL4030 MADC), `ffi/framebuffer_omap3epfb.lua`,
    `koreader.sh` (`LD_PRELOAD` shim, OTA update path disabled).
  - `scripts/` — `patch_elf_glibc28.py` (GLIBC_2.9 → 2.8, GNU_UNIQUE → GLOBAL)
    and the unversioned `libc29shim.c`.
  - `shim/` — boot shim v9 (kills ebrmain/boordr.stock/cyevd, 5 s stock-reader
    warm-up for the touch controller, `KO_DONT_GRAB_INPUT=1`, `wifi_up.sh`), plus
    the SD rescue hook.
- New **docs/OMAP3611.md** — device facts: `omap3epfb` update ioctl, `etk2136`
    sleep quirk, `EVIOCGRAB`, `cyevd`/`boordr.stock` interplay, TWL4030 MADC
    battery ioctl/channels, Wi-Fi, suspend/resume.
- `CYBOY5F` tooling and installer unchanged.

## v0.6.0 — 2026-11-08

- New reader **Home-button Quick Menu** with seven actions: Frontlight, Night mode,
  Table of contents, Rotate, Full refresh, Dictionary, and File browser.
- New frontlight dialog with a slider snapped to 10 levels:
  - **Min** sets the native hardware minimum (`1/255`), below level 1.
  - **Off/On** turns the light off and restores the last level.
  - **Max** sets level 10; `−`/`+` move one level.
  - The side page-turn buttons lower/raise brightness while the dialog is open.
- **Home acts as Back** in menus and dialogs, one level at a time, in both the reader
  and the file manager. While backing out, the Quick Menu no longer opens.
- Setting: **Tools → Cybook: Home button** with a Quick Menu toggle and preview.
- Plugin-only release: no KOReader rebuild, shim change, kernel, bootloader or NAND
  modification.
- Consolidates internal 0.4.0–0.6.0 builds into the first published Home-menu release.

## v0.3.0 — 2026-11-04

- New **Cybook: performance** menu:
  - performance status (CPU, NAND scheduler, read-ahead, RAM, swap/zram, load)
  - CPU governor selection (including `performance`)
  - NAND I/O scheduler selection
  - NAND read-ahead selection
  - Cover Browser disable/enable
  - fast UI profile
- Settings persist and are re-applied when KOReader starts.
- New `docs/PERFORMANCE.md` with device-specific research, trade-offs, measurement
  method, and build notes.
- No kernel, bootloader or NAND changes.

## v0.2.0 — 2026-11-04

- Shim v2: on-demand **USB mass storage**, **ADB**, and **back to stock** modes.
- New KOReader plugin `cybook.koplugin` for those modes.
- Automatic crash safety: two quick KOReader failures create `.disabled` and fall back
  to the stock reader.
- Added read-only `scripts/preflight.sh`; the ADB installer runs it automatically.
- ADB installer copies the plugin.
- Full release zip includes the plugin ready to use.
- Adapted from the mode-switching design and plugin in
  [bruthethe/saraiva-lev-koreader](https://github.com/bruthethe/saraiva-lev-koreader).
- The Lev PWM minimum-frontlight tweak is intentionally **not** ported: it writes a
  hardware register and is specific to that panel/frontlight revision.

## v0.1.0 — 2026-11-01

- Initial public release.
- Tested on Cybook Odyssey HD FrontLight 2 (`CYBOY5F`), firmware build 11.
- KOReader boot shim at `/mnt/app/boordr`; stock reader preserved as
  `/mnt/app/boordr.stock`.
- Stops `cyevd` before KOReader and restarts it for the stock fallback.
- No-ADB install via the `cybook_upgrade` hook.
- ADB install/update/uninstall scripts.
- `.disabled` marker for booting the stock reader.
- microSD recovery scripts for disabling KOReader or restoring stock.
