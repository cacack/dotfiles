################################################################################
# Vulnerability scans of the pinned tools. One layer of several: mise.lock
# checksums and signed provenance (mise.mk), Renovate's minimumReleaseAge, and
# these scans. The scanners are pinned in config.desktop.toml; accepted
# findings, each with a reason and an expiry, live in .osv-scanner.toml and
# .trivyignore.yaml. CI runs both (.github/workflows/supply-chain.yml).
################################################################################

# Run a scanner through mise with the repo's desktop config, so this works
# without shell activation (CI) and always uses the pinned scanner version.
# Naming the tool keeps mise from installing the rest of the desktop set first.
MISE_SCAN = MISE_ENV=desktop MISE_CONFIG_DIR=$(MISE_CONFIG_DIR) $(MISE) exec $(1) --
MISE_INSTALLS ?= $(or $(MISE_DATA_DIR),${HOME}/.local/share/mise)/installs
LOCKS_DIR ?= $(MISE_CONFIG_DIR)/locks

# SCAN_REPORT=<file>: write the findings there as JSON and pass, for
# scripts/new-findings.sh to compare two scans (CI's pull request gate). LOCKS_DIR
# and MISE_INSTALLS point a scan at another checkout's locks or tools; the scanner
# and ignore files always come from this checkout.
OSV_REPORT = $(if $(SCAN_REPORT),--format json --output-file $(SCAN_REPORT))
OSV_PASS = $(if $(SCAN_REPORT),|| [ $$? -eq 1 ])
TRIVY_REPORT = $(if $(SCAN_REPORT),--format json --output $(SCAN_REPORT) --exit-code 0,--exit-code 1)

.PHONY: security security-deps security-tools
security: security-deps security-tools

# Locked dependency trees of the pypi and npm tools; no install needed. The
# npm locks are pnpm-format files named aube-lock.yaml, so name their format.
NPM_LOCKS = $(wildcard $(LOCKS_DIR)/*/*/*/aube-lock.yaml)
security-deps:
	@echo
	# Scanning locked tool dependencies (osv-scanner)
	$(call MISE_SCAN,aqua:google/osv-scanner) osv-scanner scan source --config $(REPO_DIR)/.osv-scanner.toml $(OSV_REPORT) \
		-r $(LOCKS_DIR) $(foreach lock,$(NPM_LOCKS),-L pnpm-lock.yaml:$(lock)) $(OSV_PASS)

# Everything mise installed: Go modules compiled into binaries and the npm,
# Python and Ruby packages bundled with tools. Fails on HIGH/CRITICAL findings
# that have a fixed version upstream.
security-tools:
	@echo
	# Scanning installed tools (trivy)
	@[ -d "$(MISE_INSTALLS)" ] || { echo "ERROR: $(MISE_INSTALLS) not found; run make tools or set MISE_INSTALLS"; exit 1; }
	$(call MISE_SCAN,aqua:aquasecurity/trivy) trivy rootfs --quiet --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed \
		--timeout 20m --ignorefile $(REPO_DIR)/.trivyignore.yaml $(TRIVY_REPORT) $(MISE_INSTALLS)
