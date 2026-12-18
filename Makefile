APP = Pharos
DIST = dist/$(APP).app
DEMO_APP = Pharos Demo
DEMO_DIST = dist/$(DEMO_APP).app
VERSION ?= 3.5.0
DMG_NAME = $(APP)-$(VERSION).dmg
DMG_PATH = dist/$(DMG_NAME)
DMG_STAGE = dist/dmg-stage
ARCH_FLAGS = --arch arm64 --arch x86_64
RELEASE_BIN = .build/apple/Products/Release

.PHONY: build test app install install-cli clean icon assets dmg demo-app demo-install verify-arch

build:
	swift build -c release $(ARCH_FLAGS)

test:
	swift run pharos-tests

# Regenerates the committed icons from Scripts/make-icon.swift (Swift + iconutil only):
#   Resources/Pharos.icns       light (default) icon, used everywhere
#   Resources/PharosDark.icns   dark icon for runtime Dock appearance switching
#   Resources/AppIcon.icon      Icon Composer source with Light + Dark layers for actool
icon:
	rm -rf .build/Pharos.iconset .build/PharosDark.iconset
	swift Scripts/make-icon.swift .build/Pharos.iconset light
	iconutil -c icns .build/Pharos.iconset -o Resources/Pharos.icns
	swift Scripts/make-icon.swift .build/PharosDark.iconset dark
	iconutil -c icns .build/PharosDark.iconset -o Resources/PharosDark.icns
	swift Scripts/make-icon.swift Resources/AppIcon.icon/Assets/light.png light layer
	swift Scripts/make-icon.swift Resources/AppIcon.icon/Assets/dark.png dark layer

# Compiles Resources/AppIcon.icon into Assets.car (Any + Dark appearances). Needs Xcode's actool;
# without it the bundle simply ships Pharos.icns (light) and never fails the build.
assets:
	rm -rf .build/icon-assets && mkdir -p .build/icon-assets
	@if xcrun --find actool >/dev/null 2>&1 && \
	    xcrun actool Resources/AppIcon.icon --compile .build/icon-assets --platform macosx \
	        --minimum-deployment-target 12.0 --app-icon AppIcon \
	        --output-partial-info-plist .build/icon-assets/partial.plist >/dev/null 2>&1 && \
	    test -f .build/icon-assets/Assets.car; then \
	    echo "actool: built Assets.car (light + dark icon)"; \
	else \
	    rm -rf .build/icon-assets && mkdir -p .build/icon-assets; \
	    echo "actool unavailable: shipping Pharos.icns only"; \
	fi

app: build assets
	rm -rf $(DIST)
	mkdir -p $(DIST)/Contents/MacOS $(DIST)/Contents/Resources
	cp $(RELEASE_BIN)/$(APP) $(DIST)/Contents/MacOS/$(APP)
	# Optional fan-control helper; only installed if the user asks (Thermal page).
	cp $(RELEASE_BIN)/pharos-fand $(DIST)/Contents/MacOS/pharos-fand
	# Optional battery-control helper; only installed if the user asks (Battery page).
	cp $(RELEASE_BIN)/pharos-battd $(DIST)/Contents/MacOS/pharos-battd
	# Strip Mach-O symbols to reduce binary footprint by >50% before codesigning
	strip -u -r $(DIST)/Contents/MacOS/$(APP)
	strip -u -r $(DIST)/Contents/MacOS/pharos-fand
	strip -u -r $(DIST)/Contents/MacOS/pharos-battd
	cp Resources/Info.plist $(DIST)/Contents/Info.plist
	cp Resources/Pharos.icns $(DIST)/Contents/Resources/Pharos.icns
	cp Sources/Pharos/Resources/FavoritesLauncherFolder*.png Sources/Pharos/Resources/FavoritesLauncherStamp.jpg $(DIST)/Contents/Resources/
	if [ -f Resources/PharosDark.icns ]; then cp Resources/PharosDark.icns $(DIST)/Contents/Resources/PharosDark.icns; fi
	if [ -f .build/icon-assets/Assets.car ]; then cp .build/icon-assets/Assets.car $(DIST)/Contents/Resources/Assets.car; fi
	codesign --force --sign - $(DIST)/Contents/MacOS/pharos-fand
	codesign --force --sign - $(DIST)/Contents/MacOS/pharos-battd
	codesign --force --sign - $(DIST)

verify-arch: app
	@for bin in $(DIST)/Contents/MacOS/$(APP) $(DIST)/Contents/MacOS/pharos-fand $(DIST)/Contents/MacOS/pharos-battd; do \
		lipo -info "$$bin"; \
		lipo "$$bin" -verify_arch arm64 x86_64; \
	done
	codesign --verify --deep --strict $(DIST)

dmg: app
	rm -rf $(DMG_STAGE) $(DMG_PATH) dist/$(APP).dmg
	mkdir -p $(DMG_STAGE)
	cp -R $(DIST) $(DMG_STAGE)/
	ln -s /Applications $(DMG_STAGE)/Applications
	hdiutil create -volname "$(APP)" -srcfolder $(DMG_STAGE) -ov -format UDZO $(DMG_PATH)
	rm -rf $(DMG_STAGE)
	cp $(DMG_PATH) dist/$(APP).dmg
	shasum -a 256 $(DMG_PATH) > $(DMG_PATH).sha256
	@echo "Built $(DMG_PATH) with SHA256:"
	@cat $(DMG_PATH).sha256

install: app
	-pkill -x $(APP)
	sleep 0.5
	rm -rf /Applications/$(APP).app
	cp -R $(DIST) /Applications/
	@$(MAKE) --no-print-directory install-cli
	open /Applications/$(APP).app

install-cli:
	@if [ "$$(uname -m)" = "arm64" ] && [ -w /opt/homebrew/bin ]; then \
		ln -sf /Applications/$(APP).app/Contents/MacOS/$(APP) /opt/homebrew/bin/pharos && \
		echo "CLI symlink installed: /opt/homebrew/bin/pharos"; \
	elif [ -w /usr/local/bin ]; then \
		ln -sf /Applications/$(APP).app/Contents/MacOS/$(APP) /usr/local/bin/pharos && \
		echo "CLI symlink installed: /usr/local/bin/pharos"; \
	else \
		echo "Note: launch Pharos.app to auto-install or authorize the 'pharos' CLI command"; \
	fi

demo-app: build assets
	rm -rf "$(DEMO_DIST)"
	mkdir -p "$(DEMO_DIST)/Contents/MacOS" "$(DEMO_DIST)/Contents/Resources"
	cp $(RELEASE_BIN)/$(APP) "$(DEMO_DIST)/Contents/MacOS/$(DEMO_APP)"
	cp $(RELEASE_BIN)/pharos-fand "$(DEMO_DIST)/Contents/MacOS/pharos-fand"
	cp $(RELEASE_BIN)/pharos-battd "$(DEMO_DIST)/Contents/MacOS/pharos-battd"
	strip -u -r "$(DEMO_DIST)/Contents/MacOS/$(DEMO_APP)"
	strip -u -r "$(DEMO_DIST)/Contents/MacOS/pharos-fand"
	strip -u -r "$(DEMO_DIST)/Contents/MacOS/pharos-battd"
	sed -e 's/<string>Pharos<\/string>/<string>Pharos Demo<\/string>/g' \
	    -e 's/<string>local.pharos<\/string>/<string>local.pharos.demo<\/string>/g' \
	    Resources/Info.plist > "$(DEMO_DIST)/Contents/Info.plist"
	cp Resources/Pharos.icns "$(DEMO_DIST)/Contents/Resources/Pharos.icns"
	cp Resources/Pharos.icns "$(DEMO_DIST)/Contents/Resources/Pharos Demo.icns"
	cp Sources/Pharos/Resources/FavoritesLauncherFolder*.png Sources/Pharos/Resources/FavoritesLauncherStamp.jpg "$(DEMO_DIST)/Contents/Resources/"
	if [ -f Resources/PharosDark.icns ]; then cp Resources/PharosDark.icns "$(DEMO_DIST)/Contents/Resources/PharosDark.icns"; fi
	if [ -f .build/icon-assets/Assets.car ]; then cp .build/icon-assets/Assets.car "$(DEMO_DIST)/Contents/Resources/Assets.car"; fi
	codesign --force --sign - "$(DEMO_DIST)/Contents/MacOS/pharos-fand"
	codesign --force --sign - "$(DEMO_DIST)/Contents/MacOS/pharos-battd"
	codesign --force --sign - "$(DEMO_DIST)"

demo-install: demo-app
	-pkill -f "Pharos Demo"
	sleep 0.5
	rm -rf "/Applications/$(DEMO_APP).app"
	cp -R "$(DEMO_DIST)" /Applications/
	@echo "Installed /Applications/$(DEMO_APP).app"

clean:
	rm -rf .build dist
