# OMAP3611 (CYBOY3F-BK) support files

Files for the **Cybook Odyssey HD FrontLight (CYBOY3F-BK, TI OMAP3611, Linux
2.6.32, glibc 2.8)**, tested on one such unit (2026-12-25). This is a different
machine than the `CYBOY5F` unit the main tooling targets — see
[`docs/OMAP3611.md`](../docs/OMAP3611.md) for the full set of device facts and
the reasoning behind each patch.

> **OMAP3611 only.** Do not copy `overlay/` onto a `CYBOY5F` install; the
> installer, plugin and scripts elsewhere in this repository are `CYBOY5F`-only
> and are not used here.

These are applied **on the device** to an installed KOReader tree
(`/mnt/fat/koreader`, the same `bookeen` build as pinned in `SOURCE.md`).
Nothing in this folder is wired into `scripts/build-koreader.sh` or the `CYBOY5F`
installer.

## Getting root first (jailbreak)

The patches are applied over SSH / onto the root filesystem, so the reader has to
be jailbroken first. On this model that is **GAME OVER** by Grégory Soutadé —
<https://blog.soutade.fr/post/2015/03/game_over.html>.

- Image: `jailbreak_13_37_65000_cyboy.bin`, listed on that blog next to
  `SHA256SUMS` and its signature.
  SHA-256: `c43348657609e38a0bc835f208cebca27e3721db53f9ab442da7576e4b102cc7`.
- Flash: copy the file to the **root of the `Cybook` FAT volume as
  `CybUpdate.bin`**, unmount/eject, confirm the update prompt on the reader's
  touchscreen and let it reboot.
- Result: an SSH daemon (dropbear, port 22) with root login and a busybox shell —
  enough to run `installer/cybook_upgrade` and the commands in
  [`docs/OMAP3611.md`](../docs/OMAP3611.md).
- Verified on the unit described in `docs/OMAP3611.md` (`/etc/version` =
  `1.7.0 RC2`). Other firmware builds may need a different image — check the
  blog first; do not flash an image for another model.

After jailbreaking, set your own SSH key and root password right away, and do
**not** accept Bookeen firmware updates: they overwrite the root filesystem and
take root away.

Related research: [br-lemes/lev-jailbreak](https://github.com/br-lemes/lev-jailbreak)
and [Oitalao/Jailbreak-Saraiva-Lev](https://github.com/Oitalao/Jailbreak-Saraiva-Lev).

## Layout

```
overlay/ffi/framebuffer_omap3epfb.lua           display backend (ioctl 0xc0184f83)
overlay/ffi/framebuffer.lua                     selects the backend on OMAP
overlay/frontend/device/bookeen/device.lua      BookeenOmap subclass: screen, inputs, touch, powerOff/reboot
overlay/frontend/device/bookeen/powerd.lua      BookeenOmap_PowerD subclass: frontlight sysfs, battery (TWL4030 MADC)
overlay/frontend/device/generic/powerd.lua      BasePowerD:extend() helper
overlay/koreader.sh                             LD_PRELOAD shim, OTA update disabled
scripts/patch_elf_glibc28.py                    GLIBC_2.9→2.8 + GNU_UNIQUE→GLOBAL ELF patch
scripts/libc29shim.c                            unversioned pipe2/epoll_create1 shim
shim/boordr                                     boot shim (installed as /mnt/app/boordr)
shim/wifi_up.sh                                 Wi-Fi bring-up used by the shim
shim/wifiauto.sh                                assist-only Wi-Fi watchdog (optional)
shim/sd_cybook_upgrade.sh                       SD rescue hook (writes koreader/.disabled)
```

## How it is applied

`scripts/build-koreader.sh` applies this folder into the produced KOReader zip:
`overlay/`, the ELF patches (`scripts/patch_elf_glibc28.py`) and `libc29shim.so`
(built from `scripts/libc29shim.c`). The result is
`koreader-bookeen-…-omap3611.zip` (the stock zip is kept unchanged).
`scripts/make-full.sh` recognises the `-omap3611` suffix and does **not** add the
CYBOY5F plugin. The build host needs `unzip`, `zip` and `python3`.

`installer/cybook_upgrade` detects the unit via `/proc/device` (`CYBOOK_ODYV*`):
on OMAP3611 it writes the OMAP shim (`shim/boordr`) to `/mnt/app/boordr`,
writes `/mnt/fat/wifi_up.sh`, keeps the stock reader as `/mnt/app/boordr.stock`
and remounts the rootfs read-only — the same drop-in flow as on the CYBOY5F:
extract the full zip to the FAT root, reboot.

### Manual application (reference)

These are the steps the build/installer do automatically; kept for manual
recovery (e.g. after replacing KOReader by hand).

1. **Overlay files** — copy `overlay/**` over `/mnt/fat/koreader/` (same relative
   paths). `ffi/framebuffer_omap3epfb.lua` is new; the rest replace the stock
   versions.
2. **ELF patches** — on a host with python3:
   ```sh
   python3 scripts/patch_elf_glibc28.py \
       koreader/libs/libkoreader-input.so koreader/libs/libzmq.so.5 \
       koreader/libs/libstdc++.so.6 koreader/common/rapidjson.so
   ```
   copy the `.patched` outputs over the originals.
3. **Shim library** — build `libc29shim.so` in the `koreader/kobookeen` docker
   image (see the header of `scripts/libc29shim.c`) and put it at
   `koreader/libs/libc29shim.so`. (`koreader.sh` LD_PRELOADs it.)
4. **Shim** — copy `shim/boordr` to `/mnt/app/boordr`:
   ```sh
   mount -o remount,rw /
   cp shim/boordr /mnt/app/boordr && chmod 755 /mnt/app/boordr
   sync; mount -o remount,ro /     # may report EBUSY — harmless, a reboot fixes it
   ```
   It expects `/mnt/app/boordr.stock` (the original stock reader) and
   `/mnt/fat/wifi_up.sh` (chmod 755). The stock `ebrmain` startup and SD rescue
   path are unchanged. The shim stops the stock processes, powers on the
   touchscreen, and applies Bookeen's `CE1` sensitivity. It uses the old 5 s
   stock warm-up only if direct touch setup fails, then starts `wifi_up.sh`
   and KOReader with `KO_DONT_GRAB_INPUT=1`.
5. Optional: `shim/wifiauto.sh` → `/etc/init.d/wifiauto.sh` (+
   `/etc/rc5.d/S96wifiauto`) for stock-boot Wi-Fi assistance — **skip it on a
   KOReader-booting setup**: it kills `-Dtiwlan` supplicants at start and can
   fight the KOReader NetworkMgr (KOReader's own Wi‑Fi manager covers this unit).
   Note `/etc/rc5.d` runs every `S*` file, so removing the link is the way to
   disable it — renaming to `S96wifiauto.disabled` does not.
6. Optional rescue: put `shim/sd_cybook_upgrade.sh` on the root of a FAT32
   microSD as `cybook_upgrade` — at boot ebrmain runs it (it deletes it after)
   and it writes `koreader/.disabled`, so the next boot is the stock reader.

To go back to the stock reader for one boot:
`touch /mnt/fat/koreader/.disabled` (remove it to return to KOReader).

## Notes

- KOReader's own Wi‑Fi controls work (Wi‑Fi panel in KOReader / ZenOS): the OMAP
  subclass replaces the CYBOY5F NetworkMgr (`tiwlan0`, `wpa_supplicant -Dtiwlan`,
  `/etc/init.d/wlan`, busybox-safe `udhcpc`). With LuaJIT available, run
  `make test-wifi` from the repository root to test restore against a simulated
  supplicant without changing the host network.
- Do not let KOReader update itself — `koreader.sh`'s `ko_update_check` is
  neutralised because an update would overwrite all of the above.
- A Bookeen firmware update (`CybUpdate.bin`) would wipe the rootfs changes;
  don't accept one.
- A pre-applied snapshot of a working device (KOReader tree + shim + config) was
  kept outside this repo (`cybook_backup_2026-12-25/`).
