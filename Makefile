.PHONY: build run app sign stable-sign install stable-install pkg dmg package clean

BUILD_DIR = .build
INSTALL_BACKUP_ROOT ?=
PRODUCT = AIQuotaBar.app
APP_NAME = AIQuotaBar
APP_DISPLAY_NAME = AI Quota Bar
APP_BUNDLE_ID = com.techfanseric.aiquotabar
SLEEP_HELPER_BUNDLE_ID = com.techfanseric.aiquotabar.sleep-helper
APP_VERSION ?= 1.39.10
APP_BUILD ?= 93
CODESIGN_IDENTITY ?= -
EXPECTED_TEAM_ID ?=
STABLE_CODESIGN_IDENTITY ?=
STABLE_TEAM_ID ?=
PKG_CODESIGN_IDENTITY ?=
PKG_SCRIPTS = scripts/pkg/scripts
PKG_DISTRIBUTION = scripts/pkg/Distribution.xml

build:
	swift build -c release --product $(APP_NAME)
	swift build -c release --product AIQuotaBarHook
	swift build -c release --product AIQuotaBarSleepHelper

app: build
	@mkdir -p dist/$(PRODUCT)/Contents/{MacOS,Resources,Helpers,Library/LaunchDaemons}
	@cp .build/release/$(APP_NAME) dist/$(PRODUCT)/Contents/MacOS/
	@cp .build/release/AIQuotaBarHook dist/$(PRODUCT)/Contents/Helpers/
	@cp .build/release/AIQuotaBarSleepHelper dist/$(PRODUCT)/Contents/MacOS/
	@if [ -d .build/release/$(APP_NAME)_$(APP_NAME).bundle ]; then \
		cp -R .build/release/$(APP_NAME)_$(APP_NAME).bundle dist/$(PRODUCT)/Contents/Resources/; \
	fi
	@rm -rf dist/AppIcon.iconset
	@mkdir -p dist/AppIcon.iconset
	@for f in AIQuotaBar/Resources/Assets.xcassets/AppIcon.appiconset/*.png; do \
		sips -s format png "$$f" --out "dist/AppIcon.iconset/$$(basename "$$f")" >/dev/null; \
	done
	@iconutil -c icns dist/AppIcon.iconset -o dist/$(PRODUCT)/Contents/Resources/AppIcon.icns
	@rm -rf dist/AppIcon.iconset
	@echo '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleExecutable</key><string>$(APP_NAME)</string><key>CFBundleIdentifier</key><string>$(APP_BUNDLE_ID)</string><key>CFBundleInfoDictionaryVersion</key><string>6.0</string><key>CFBundleName</key><string>$(APP_NAME)</string><key>CFBundleDisplayName</key><string>$(APP_DISPLAY_NAME)</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>$(APP_VERSION)</string><key>CFBundleVersion</key><string>$(APP_BUILD)</string><key>CFBundleIconFile</key><string>AppIcon</string><key>LSMinimumSystemVersion</key><string>14.0</string><key>LSUIElement</key><true/><key>NSHighResolutionCapable</key><true/><key>NSLocalNetworkUsageDescription</key><string>AI Quota Bar uses your local network only while Mobile Dashboard is enabled, so nearby devices can view read-only quota and status information.</string></dict></plist>' > dist/$(PRODUCT)/Contents/Info.plist
	@echo '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>Label</key><string>$(SLEEP_HELPER_BUNDLE_ID)</string><key>BundleProgram</key><string>Contents/MacOS/AIQuotaBarSleepHelper</string><key>AssociatedBundleIdentifiers</key><array><string>$(APP_BUNDLE_ID)</string></array><key>MachServices</key><dict><key>$(SLEEP_HELPER_BUNDLE_ID)</key><true/></dict><key>ProcessType</key><string>Background</string></dict></plist>' > dist/$(PRODUCT)/Contents/Library/LaunchDaemons/$(SLEEP_HELPER_BUNDLE_ID).plist
	@echo '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>Label</key><string>$(SLEEP_HELPER_BUNDLE_ID)</string><key>ProgramArguments</key><array><string>/Library/PrivilegedHelperTools/$(SLEEP_HELPER_BUNDLE_ID)</string></array><key>MachServices</key><dict><key>$(SLEEP_HELPER_BUNDLE_ID)</key><true/></dict><key>ProcessType</key><string>Background</string></dict></plist>' > dist/$(PRODUCT)/Contents/Resources/$(SLEEP_HELPER_BUNDLE_ID).legacy.plist
	@chmod +x dist/$(PRODUCT)/Contents/MacOS/$(APP_NAME)
	@chmod +x dist/$(PRODUCT)/Contents/MacOS/AIQuotaBarSleepHelper
	@chmod +x dist/$(PRODUCT)/Contents/Helpers/AIQuotaBarHook

sign: app
	@echo "Signing app with identity: $(CODESIGN_IDENTITY)"
	@if [ "$(CODESIGN_IDENTITY)" = "-" ]; then \
		echo "Using the one-time administrator-installed helper flow for ad-hoc builds."; \
		codesign --force --options runtime --identifier "$(SLEEP_HELPER_BUNDLE_ID)" --sign - dist/$(PRODUCT)/Contents/MacOS/AIQuotaBarSleepHelper; \
		codesign --force --options runtime --sign - dist/$(PRODUCT)/Contents/Helpers/AIQuotaBarHook; \
		codesign --force --options runtime --sign - dist/$(PRODUCT); \
	else \
		codesign --force --options runtime --timestamp --identifier "$(SLEEP_HELPER_BUNDLE_ID)" --sign "$(CODESIGN_IDENTITY)" dist/$(PRODUCT)/Contents/MacOS/AIQuotaBarSleepHelper; \
		codesign --force --options runtime --timestamp --sign "$(CODESIGN_IDENTITY)" dist/$(PRODUCT)/Contents/Helpers/AIQuotaBarHook; \
		codesign --force --options runtime --timestamp --sign "$(CODESIGN_IDENTITY)" dist/$(PRODUCT); \
	fi
	@codesign --verify --deep --strict --verbose=2 dist/$(PRODUCT)
	@if [ "$(CODESIGN_IDENTITY)" != "-" ]; then \
		if [ -z "$(EXPECTED_TEAM_ID)" ]; then \
			echo "EXPECTED_TEAM_ID is required for non-ad-hoc signing." >&2; \
			exit 1; \
		fi; \
		for component in \
			dist/$(PRODUCT) \
			dist/$(PRODUCT)/Contents/MacOS/AIQuotaBarSleepHelper \
			dist/$(PRODUCT)/Contents/Helpers/AIQuotaBarHook; do \
			team=$$(codesign -dv --verbose=4 "$$component" 2>&1 \
				| sed -n 's/^TeamIdentifier=//p'); \
			if [ "$$team" != "$(EXPECTED_TEAM_ID)" ]; then \
				echo "Unexpected TeamIdentifier for $$component: $$team" >&2; \
				exit 1; \
			fi; \
		done; \
	fi

stable-sign:
	@if [ -z "$(STABLE_CODESIGN_IDENTITY)" ] \
		|| [ -z "$(STABLE_TEAM_ID)" ]; then \
		echo "Pass STABLE_CODESIGN_IDENTITY and STABLE_TEAM_ID explicitly." >&2; \
		exit 1; \
	fi
	@$(MAKE) sign \
		CODESIGN_IDENTITY="$(STABLE_CODESIGN_IDENTITY)" \
		EXPECTED_TEAM_ID="$(STABLE_TEAM_ID)"

run: build
	open $(BUILD_DIR)/release/$(APP_NAME)

install: sign
	@pkill -x $(APP_NAME) 2>/dev/null || true
	@while pgrep -x $(APP_NAME) >/dev/null 2>&1; do sleep 0.1; done
	@set -e; backup_root="$(INSTALL_BACKUP_ROOT)"; \
		if [ -n "$$backup_root" ]; then mkdir -p "$$backup_root"; fi; \
		install_dir=$$(mktemp -d "$${backup_root:-/tmp}/aiquotabar-install.XXXXXX"); \
		if [ -d /Applications/$(PRODUCT) ]; then \
			mv /Applications/$(PRODUCT) "$$install_dir/$(PRODUCT).previous"; \
		fi; \
		if cp -R dist/$(PRODUCT) /Applications/$(PRODUCT) \
			&& open -n /Applications/$(PRODUCT); then \
			if [ -n "$$backup_root" ] && [ -d "$$install_dir/$(PRODUCT).previous" ]; then \
				echo "Previous installation: $$install_dir/$(PRODUCT).previous"; \
			else rm -rf "$$install_dir"; fi; \
		else \
			rm -rf /Applications/$(PRODUCT); \
			if [ -d "$$install_dir/$(PRODUCT).previous" ]; then \
				mv "$$install_dir/$(PRODUCT).previous" /Applications/$(PRODUCT); \
			fi; \
			rmdir "$$install_dir"; \
			exit 1; \
		fi

stable-install: stable-sign
	@$(MAKE) install \
		CODESIGN_IDENTITY="$(STABLE_CODESIGN_IDENTITY)" \
		EXPECTED_TEAM_ID="$(STABLE_TEAM_ID)"

pkg: sign
	@rm -rf dist/pkg-root dist/pkg-dist.xml dist/$(APP_NAME).component.pkg
	@mkdir -p dist/pkg-root/Applications
	@cp -R dist/$(PRODUCT) dist/pkg-root/Applications/
	@pkgbuild --root dist/pkg-root \
		--scripts $(PKG_SCRIPTS) \
		--identifier $(APP_BUNDLE_ID) \
		--version $(APP_VERSION) \
		--install-location / \
		dist/$(APP_NAME).component.pkg
	@sed -e 's/@VERSION@/$(APP_VERSION)/g' \
		-e 's|@COMPONENT@|$(APP_NAME).component.pkg|g' \
		$(PKG_DISTRIBUTION) > dist/pkg-dist.xml
	@if [ -n "$(PKG_CODESIGN_IDENTITY)" ]; then \
		echo "Signing installer package with identity: $(PKG_CODESIGN_IDENTITY)"; \
		productbuild --distribution dist/pkg-dist.xml --package-path dist \
			--sign "$(PKG_CODESIGN_IDENTITY)" dist/$(APP_NAME).pkg; \
	else \
		echo "No PKG_CODESIGN_IDENTITY given: the installer package stays unsigned."; \
		productbuild --distribution dist/pkg-dist.xml --package-path dist \
			dist/$(APP_NAME).pkg; \
	fi
	@rm -rf dist/pkg-root dist/pkg-dist.xml dist/$(APP_NAME).component.pkg
	@rm -f dist/$(APP_NAME).pkg.sha256
	@cd dist && /usr/bin/shasum -a 256 $(APP_NAME).pkg > $(APP_NAME).pkg.sha256
	@echo "Wrote dist/$(APP_NAME).pkg"

dmg: sign
	@rm -rf dist/dmg-root
	@mkdir -p dist/dmg-root
	@cp -R dist/$(PRODUCT) dist/dmg-root/$(PRODUCT)
	@ln -s /Applications dist/dmg-root/Applications
	@hdiutil create dist/$(APP_NAME).dmg -volname "$(APP_DISPLAY_NAME)" -fs APFS -srcfolder dist/dmg-root -ov -format UDZO
	@rm -rf dist/dmg-root

# The drag-and-drop disk image is no longer the release artifact. Kept as a
# fallback for anyone who prefers it; `make pkg` is what gets uploaded.
package: dmg
	@echo "The release artifact is now dist/$(APP_NAME).pkg (make pkg). This built the fallback DMG."

clean:
	swift package reset
	rm -rf $(BUILD_DIR) dist
