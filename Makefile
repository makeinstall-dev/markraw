# ============================================================================
# Markraw — Makefile
# ============================================================================
#
# Run `make help` to see all available commands.
# Run `make` with no arguments to see the same help.
#
# GETTING STARTED (first time):
#   make setup          Install xcodegen and generate Xcode project
#   make open           Open in Xcode, then press Cmd+R to build & run
#
# DAILY DEVELOPMENT:
#   make open           Open project in Xcode (build & run with Cmd+R there)
#   make run            Build and launch the app from the terminal
#   make build          Build without launching
#   make clean          Wipe build cache (fixes stale icons, phantom errors)
#   make clean-build    Wipe cache + rebuild from scratch
#
# AFTER EDITING project.yml (targets, settings, build config):
#   make generate       Regenerate the Xcode project — required after any
#                       change to project.yml. Also run this after adding
#                       or removing .swift files.
#
# VERSIONING:
#   make version        Show current version and build number
#   make bump-patch     Bug fix release:      1.0.0 → 1.0.1 (build +1)
#   make bump-minor     New feature release:  1.0.0 → 1.1.0 (build +1)
#   make bump-major     Breaking change:      1.0.0 → 2.0.0 (build +1)
#                       Each bump also updates CHANGELOG.md and regenerates
#                       the Xcode project automatically.
#
# RELEASING (run in order):
#   make bump-patch     1. Bump version (pick patch/minor/major)
#   make prepare        2. Update CHANGELOG, commit, build release zip
#   make release        3. Tag, push, and create GitHub Release
#
# For the very first release (already at 1.0.0), skip the bump:
#   make prepare        1. Update CHANGELOG, commit, build release zip
#   make release        2. Tag, push, and create GitHub Release
#
# DISTRIBUTING (without GitHub Release):
#   make dist           Build release + create Markraw.zip for sharing
#   make install        Build release + copy to /Applications
#
# ICON:
#   make icon           Regenerate app icon from scripts/generate-icon.swift
#   make icon-cache-clear  Force macOS to refresh the cached icon (needs sudo)
#
# TROUBLESHOOTING:
#   make clean          Fix stale build artifacts, phantom errors, old icons
#   make ql-reset       Fix QuickLook spacebar preview not working
#   make ql-clean       Remove a ghost QuickLook preview that still works
#                       after you deleted the build (stale/renamed dev builds)
#   make icon-cache-clear  Fix Dock showing old icon after rebuild
#
# ============================================================================

PROJECT = Markraw.xcodeproj
SCHEME = Markraw
APP_NAME = Markraw
DERIVED_DATA = $(HOME)/Library/Developer/Xcode/DerivedData/Markraw-*
ICON_DEST = Markraw/Assets.xcassets/AppIcon.appiconset

# GitHub CLI invocation used by `make release`. Defaults to `gh p` (a `gh`
# alias the maintainer uses to select the right account). Contributors without
# that alias can override with the standard CLI: `make release GH=gh`.
GH ?= gh p

# --- Build ---

generate: ## Generate Xcode project from project.yml
	xcodegen generate

build: ## Build debug version
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Debug build

build-release: ## Build universal release (ARM + Intel)
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release ARCHS="arm64 x86_64" build

clean: ## Clean build cache (DerivedData) and kill running app
	@pkill -x $(APP_NAME) 2>/dev/null || true
	rm -rf $(DERIVED_DATA)

clean-build: clean build ## Clean and rebuild

test: ## Run unit tests
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination 'platform=macOS' test

# --- Run ---

open: ## Open project in Xcode
	open $(PROJECT)

run: build ## Build and launch the app (logs visible in terminal)
	@pkill -x $(APP_NAME) 2>/dev/null; sleep 0.3; \
	APP=$$(find $(HOME)/Library/Developer/Xcode/DerivedData/Markraw-*/Build/Products/Debug -name "$(APP_NAME).app" -maxdepth 1 2>/dev/null | head -1) && \
	"$$APP/Contents/MacOS/$(APP_NAME)"

run-bg: build ## Build and launch the app (non-blocking)
	@pkill -x $(APP_NAME) 2>/dev/null; sleep 0.3; \
	APP=$$(find $(HOME)/Library/Developer/Xcode/DerivedData/Markraw-*/Build/Products/Debug -name "$(APP_NAME).app" -maxdepth 1 2>/dev/null | head -1) && \
	open "$$APP"

# --- Icon ---

icon: ## Regenerate app icon
	swift scripts/generate-icon.swift
	cp AppIcon.iconset/icon_256x256.png $(ICON_DEST)/icon_256.png
	cp AppIcon.iconset/icon_512x512.png $(ICON_DEST)/icon_512.png
	cp AppIcon.iconset/icon_512x512@2x.png $(ICON_DEST)/icon_1024.png
	rm -rf AppIcon.iconset
	@echo "Icon updated. Rebuild to see changes."

icon-cache-clear: ## Clear macOS icon cache
	sudo rm -rf /Library/Caches/com.apple.iconservices.store
	sudo find /private/var/folders -name "com.apple.iconservices" -exec rm -rf {} + 2>/dev/null
	killall Dock 2>/dev/null || true
	@echo "Icon cache cleared."

# --- Distribution ---

dist: build-release ## Build release and create distributable zip
	@APP=$$(find $(HOME)/Library/Developer/Xcode/DerivedData/Markraw-*/Build/Products/Release -name "$(APP_NAME).app" -maxdepth 1 2>/dev/null | head -1) && \
	rm -f $(APP_NAME).zip && \
	cd "$$(dirname "$$APP")" && zip -r "$(CURDIR)/$(APP_NAME).zip" "$(APP_NAME).app" && \
	echo "Created $(APP_NAME).zip"

release-notes: ## Generate release notes from commits since last tag
	@LAST_TAG=$$(git describe --tags --abbrev=0 2>/dev/null || echo ""); \
	if [ -z "$$LAST_TAG" ]; then \
		echo "## What's New in v$(CUR_VERSION)"; \
		echo ""; \
		git log --pretty=format:"- %s" --no-merges; \
	else \
		echo "## What's New in v$(CUR_VERSION)"; \
		echo ""; \
		echo "**Full Changelog**: $$LAST_TAG...v$(CUR_VERSION)"; \
		echo ""; \
		git log $$LAST_TAG..HEAD --pretty=format:"- %s" --no-merges; \
	fi

prepare: ## Update changelog, commit, and build release zip
	@LAST_TAG=$$(git describe --tags --abbrev=0 2>/dev/null || echo "") && \
	if [ -z "$$LAST_TAG" ]; then \
		COMMITS=$$(git log --pretty=format:"- %s" --no-merges); \
	else \
		COMMITS=$$(git log $$LAST_TAG..HEAD --pretty=format:"- %s" --no-merges); \
	fi && \
	DATE=$$(date +%Y-%m-%d) && \
	{ echo "# Changelog"; echo ""; echo "All notable changes to this project will be documented in this file."; echo ""; \
	  echo "## [$(CUR_VERSION)] - $$DATE"; echo ""; echo "$$COMMITS"; echo ""; \
	  tail -n +4 CHANGELOG.md; } > CHANGELOG.tmp && \
	mv CHANGELOG.tmp CHANGELOG.md && \
	echo "CHANGELOG.md updated"
	$(MAKE) dist
	git add project.yml CHANGELOG.md Markraw.xcodeproj
	git commit -m "Release v$(CUR_VERSION)"
	@echo "Ready. Run 'make release' to tag and publish to GitHub."

release: ## Tag, push, and create GitHub release
	@LAST_TAG=$$(git describe --tags --abbrev=0 2>/dev/null || echo ""); \
	if [ -z "$$LAST_TAG" ]; then \
		NOTES=$$(git log --pretty=format:"- %s" --no-merges); \
	else \
		NOTES=$$(git log $$LAST_TAG..HEAD --pretty=format:"- %s" --no-merges); \
	fi; \
	git tag -a "v$(CUR_VERSION)" -m "Release v$(CUR_VERSION)" && \
	git push && git push origin "v$(CUR_VERSION)" && \
	$(GH) release create "v$(CUR_VERSION)" $(APP_NAME).zip \
		--title "v$(CUR_VERSION)" \
		--notes "$$NOTES" && \
	echo "Published v$(CUR_VERSION) to GitHub Releases"

install: build-release ## Build release and copy to /Applications
	@APP=$$(find $(HOME)/Library/Developer/Xcode/DerivedData/Markraw-*/Build/Products/Release -name "$(APP_NAME).app" -maxdepth 1 2>/dev/null | head -1) && \
	rm -rf "/Applications/$(APP_NAME).app" && \
	cp -R "$$APP" "/Applications/$(APP_NAME).app" && \
	echo "Installed to /Applications/$(APP_NAME).app"

# --- Version ---

CUR_VERSION = $(shell grep 'MARKETING_VERSION' project.yml | head -1 | sed 's/.*"\(.*\)"/\1/')
CUR_BUILD = $(shell grep 'CURRENT_PROJECT_VERSION' project.yml | head -1 | sed 's/.*"\(.*\)"/\1/')

bump-patch: ## Bump patch version (1.0.0 → 1.0.1)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.%d.%d", $$1, $$2, $$3+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate >/dev/null 2>&1

bump-minor: ## Bump minor version (1.0.x → 1.1.0)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.%d.0", $$1, $$2+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate >/dev/null 2>&1

bump-major: ## Bump major version (1.x.x → 2.0.0)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.0.0", $$1+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate >/dev/null 2>&1

# Shared bump logic: updates project.yml version and build number
define do-bump
	sed -i '' 's/MARKETING_VERSION: "$(CUR_VERSION)"/MARKETING_VERSION: "'$(1)'"/' project.yml && \
	sed -i '' 's/CURRENT_PROJECT_VERSION: "$(CUR_BUILD)"/CURRENT_PROJECT_VERSION: "'$(2)'"/' project.yml && \
	echo "$(1) (build $(2))"
endef

version: ## Show current version
	@echo "$(CUR_VERSION) (build $(CUR_BUILD))"


# --- Utilities ---

setup: ## Install dependencies (xcodegen) and generate project
	brew install xcodegen
	xcodegen generate
	@echo "Ready. Run 'make open' to open in Xcode."

ql-reset: ## Reset QuickLook daemon
	qlmanage -r
	@echo "QuickLook cache reset."

ql-clean: ## Unregister stale QuickLook extensions from old dev builds
	@echo "Looking for QuickLook extensions registered from DerivedData..."
	@pluginkit -mvA 2>/dev/null \
		| awk -F '\t' '/com\.carlosroberto\..*\.quicklook/ && /DerivedData/ {print $$NF}' \
		| sort -u \
		| while IFS= read -r appex; do \
			[ -z "$$appex" ] && continue; \
			echo "  unregistering $$appex"; \
			pluginkit -r "$$appex" 2>/dev/null || true; \
			dd=$$(echo "$$appex" | sed -E 's#(.*/DerivedData/[^/]+).*#\1#'); \
			case "$$dd" in */DerivedData/*) echo "  removing build  $$dd"; rm -rf "$$dd";; esac; \
		done
	@qlmanage -r >/dev/null 2>&1 || true
	@echo "Done. The current extension re-registers next time you 'make run'."

# --- Help ---

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

.PHONY: generate build build-release clean clean-build test open run icon icon-cache-clear dist install release-notes prepare release bump-patch bump-minor bump-major version setup ql-reset ql-clean help
.DEFAULT_GOAL := help
