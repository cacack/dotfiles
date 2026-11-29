################################################################################
# rbw: Bitwarden CLI with a key-caching agent
#
# rbw is installed by mise (configs/.config/mise/config.desktop.toml). Its
# agent keeps the vault keys in memory until lock_timeout passes with no use,
# so a busy agent can stay unlocked for days.
#
#   macOS:  launchd (com.user.rbw-lock) stops the agent for each profile in
#           RBW_PROFILES daily at 04:00 (or at the next wake), so the keys never
#           outlive a day. The next rbw command starts a fresh, locked agent.
#
# "" is rbw's default profile. Override the list with
# `make rbw-daily-lock RBW_PROFILES='"" work'`.
################################################################################

RBW_PROFILES ?= "" automation

ifeq ($(UNAME), Darwin)
RBW_LOCK_PLIST          := $(HOME)/Library/LaunchAgents/com.user.rbw-lock.plist
RBW_LOCK_PLIST_TEMPLATE := $(HOME)/.dotfiles/templates/com.user.rbw-lock.plist.template
RBW_LOCK_LABEL          := com.user.rbw-lock
endif

.PHONY: rbw-daily-lock
rbw-daily-lock: ## Stop the rbw agents daily so vault keys never stay in memory past a day (macOS)
ifeq ($(UNAME), Darwin)
	@echo
	@echo "==> rbw daily lock"
	@if [ ! -f $(RBW_LOCK_PLIST_TEMPLATE) ]; then \
		echo "ERROR: template $(RBW_LOCK_PLIST_TEMPLATE) not found"; \
		exit 1; \
	fi
	@mkdir -p $(dir $(RBW_LOCK_PLIST))
	@RENDERED=$$(mktemp); \
	sed -e 's|{{MISE}}|$(MISE)|g' -e 's|{{RBW_PROFILES}}|$(RBW_PROFILES)|g' \
		$(RBW_LOCK_PLIST_TEMPLATE) > $$RENDERED; \
	if [ -f $(RBW_LOCK_PLIST) ] && cmp -s $$RENDERED $(RBW_LOCK_PLIST); then \
		echo "[OK] plist $(RBW_LOCK_PLIST) up to date"; \
		rm -f $$RENDERED; \
	else \
		mv $$RENDERED $(RBW_LOCK_PLIST); \
		echo "Wrote $(RBW_LOCK_PLIST) from template"; \
		launchctl bootout gui/$$(id -u)/$(RBW_LOCK_LABEL) 2>/dev/null || true; \
	fi
	@if launchctl list 2>/dev/null | grep -q $(RBW_LOCK_LABEL); then \
		echo "[OK] launchd $(RBW_LOCK_LABEL) loaded"; \
	else \
		launchctl bootstrap gui/$$(id -u) $(RBW_LOCK_PLIST); \
		echo "Loaded launchd $(RBW_LOCK_LABEL)"; \
	fi
else
	@echo "rbw-daily-lock is macOS only. On Linux, rely on rbw's lock_timeout."
endif

.PHONY: rbw-daily-lock-remove
rbw-daily-lock-remove: ## Remove the daily rbw agent stop (macOS)
ifeq ($(UNAME), Darwin)
	@launchctl bootout gui/$$(id -u)/$(RBW_LOCK_LABEL) 2>/dev/null || true
	@rm -f $(RBW_LOCK_PLIST)
	@echo "Removed $(RBW_LOCK_LABEL)."
endif
