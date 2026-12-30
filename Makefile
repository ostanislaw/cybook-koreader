.PHONY: all dist release lint test test-wifi check

LUAJIT ?= luajit

all: dist

dist:
	./scripts/make-dist.sh

release:
	./scripts/make-release.sh

lint:
	sh -n installer/cybook_upgrade
	sh -n scripts/*.sh
	sh -n recovery/disable-koreader
	sh -n recovery/restore-stock
	sh -n omap3611/shim/boordr
	sh -n omap3611/shim/wifi_up.sh
	sh -n omap3611/shim/wifiauto.sh
	sh -n omap3611/shim/sd_cybook_upgrade.sh
	@echo "shell syntax OK"

test:
	python3 scripts/test-omap-shim.py

test-wifi:
	$(LUAJIT) scripts/test-omap-wifi-restore.lua

check:
	git diff --check
