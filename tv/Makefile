# ADB relays for the TVs (see LEARNINGS.md, "No route to host"). Run in your own terminal, not the
# agent's, and leave it open; Ctrl-C stops it. Each TV gets its own local port, so both can run.
# The IPs live in hosts.local, which git ignores: this repo is public.

-include hosts.local

.PHONY: tv-living tv-dormitorio relay

tv-living:
	@$(MAKE) --no-print-directory relay HOST="$(TV_LIVING)" PORT=6555

tv-dormitorio:
	@$(MAKE) --no-print-directory relay HOST="$(TV_DORMITORIO)" PORT=6556

relay:
	@test -n "$(HOST)" || { echo "No IP for this TV: add it to tv/hosts.local (see hosts.local.example)"; exit 1; }
	@fifo=/tmp/adbf-$(PORT); rm -f $$fifo; mkfifo $$fifo; \
	echo "Relay 127.0.0.1:$(PORT) -> $(HOST):5555. Then: adb connect 127.0.0.1:$(PORT)"; \
	while true; do nc -l 127.0.0.1 $(PORT) <$$fifo | nc $(HOST) 5555 >$$fifo; done
