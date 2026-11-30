APP      := build/Birdcage.app
CONTENTS := $(APP)/Contents
BINARY   := .build/release/Birdcage
INSTALL  := /Applications/Birdcage.app

.PHONY: build test app install uninstall clean

build:
	swift build -c release

test:
	swift run BirdcageTests

app: build
	rm -rf $(APP)
	mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	cp Info.plist $(CONTENTS)/Info.plist
	cp $(BINARY) $(CONTENTS)/MacOS/Birdcage
	codesign --force --sign - $(APP)

install: app
	killall Birdcage 2>/dev/null || true
	sleep 0.4
	rm -rf $(INSTALL)
	cp -R $(APP) $(INSTALL)
	/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f $(INSTALL)
	open $(INSTALL)

uninstall:
	killall Birdcage 2>/dev/null || true
	rm -rf $(INSTALL)

clean:
	rm -rf build .build
