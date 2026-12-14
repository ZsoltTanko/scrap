APP_DIR ?= /Applications
SWIFTFLAGS ?=
BUILD = build
APP = $(BUILD)/Scrap.app

.PHONY: build app install uninstall test clean icons

build:
	swift build -c release $(SWIFTFLAGS)

# $(call assemble_app,<Scrap.app to make>,<the ScrapApp binary>)
define assemble_app
	rm -rf $(1)
	mkdir -p $(1)/Contents/MacOS $(1)/Contents/Resources
	cp $(2) $(1)/Contents/MacOS/ScrapApp
	cp Resources/Info.plist $(1)/Contents/Info.plist
	cp Resources/AppIcon.icns Resources/MenuBarIcon.png Resources/MenuBarIcon@2x.png $(1)/Contents/Resources/
	cp -R Resources/Icons $(1)/Contents/Resources/Icons
	codesign --force --sign - $(1)
endef

app: build
	$(call assemble_app,$(APP),.build/release/ScrapApp)

install: app
	rm -rf $(APP_DIR)/Scrap.app
	cp -R $(APP) $(APP_DIR)/Scrap.app

uninstall:
	rm -rf $(APP_DIR)/Scrap.app

# Regenerates the logo assets from scripts/make_icon.swift.
icons:
	rm -rf $(BUILD)/icons && mkdir -p $(BUILD)/icons
	swift scripts/make_icon.swift $(BUILD)/icons
	iconutil -c icns $(BUILD)/icons/AppIcon.iconset -o Resources/AppIcon.icns
	cp $(BUILD)/icons/MenuBarIcon.png $(BUILD)/icons/MenuBarIcon@2x.png Resources/
	mkdir -p Resources/Icons && cp $(BUILD)/icons/Icons/*.png Resources/Icons/
	cp $(BUILD)/icons/logo.png $(BUILD)/icons/social-preview.png docs/

test:
	swift test

clean:
	rm -rf .build $(BUILD)
