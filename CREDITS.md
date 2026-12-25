# Credits

This project is a thin integration layer around other people's work.

## KOReader

- [KOReader](https://github.com/koreader/koreader) — the reader itself.
- The `bookeen` target and the `bookeen` device profile were added by
  **Wesley Guedes (banzai200)** with **rstar000**, **lenaing**, **benoit-pierre**,
  and **Frenzie**.
- The original Bookeen port work was done by **rstar000** and **lenaing**.
- `installer/cybook_upgrade` is derived from
  [`platform/bookeen/cybook_upgrade`](https://github.com/koreader/koreader/blob/master/platform/bookeen/cybook_upgrade)
  in the KOReader repository, licensed AGPL-3.0.

## Bookeen / Cybook research

- **Grégory Soutadé (soutade)** — [GAME OVER](https://blog.soutade.fr/post/2015/03/game_over.html),
  the Cybook Odyssey jailbreak (`jailbreak_13_37_65000_cyboy.bin`) that gives root and
  SSH on the OMAP3611 `CYBOY3F-BK` unit used for the OMAP3611 port.
- **squ3dy** — [cybook-koreader](https://github.com/squ3dy/cybook-koreader), the
  upstream repository this fork is derived from (the `CYBOY5F` port and installer).
- **br-lemes** — [lev-jailbreak](https://github.com/br-lemes/lev-jailbreak), SSH/root
  research and the `CybUpdate.bin` packaging details.
- **bruthethe** — [saraiva-lev-koreader](https://github.com/bruthethe/saraiva-lev-koreader):
  the mode-switching `boordr` shim, KOReader plugin, crash safety switch, preflight
  structure, and USB/ADB mode design. The CYBOY5F port adapts those ideas and adds the
  `cyevd` handling.
- **Oitalao** — [Jailbreak-Saraiva-Lev](https://github.com/Oitalao/Jailbreak-Saraiva-Lev),
  practical recovery and install documentation.
- The MobileRead wiki and forum threads documenting the Cybook Odyssey hardware.
- Bookeen, for the device and firmware. This project is not affiliated with or
  endorsed by Bookeen.

## OMAP3611 (CYBOY3F-BK) device facts

- The TWL4030 MADC channel map, divider ratios and the 10-bit/1.5 V conversion
  come from the TI TWL4030 documentation and the Linux kernel's `twl4030-madc`
  support (`drivers/iio/adc/twl4030-madc.c` and the hwmon
  [twl4030-madc docs](https://docs.kernel.org/hwmon/twl4030-madc-hwmon.html)).
- The `omap3epfb` ioctl numbers, the `etk2136` touch-controller behaviour and the
  `twl4030-madc` ioctl layout were determined from the device's own kernel
  (GPL sources of TI/Bookeen) via `/dev/mem` and `/proc/kallsyms` inspection.
- `omap3611/overlay/` is derived from the KOReader `bookeen` target (AGPL-3.0)
  at the commit pinned in `SOURCE.md`.

## This repository

- Installer/shim modifications for `CYBOY5F` and the `cyevd` input fix:
  the repository contributors.

If you are one of the upstream authors and want a different attribution or link,
please open an issue.
