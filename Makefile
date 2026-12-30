SWIFT = swiftc -module-cache-path .build/modules -target $(shell uname -m)-apple-macosx14.0
CORE = Sources/Filters.swift Sources/Game.swift Sources/Guru.swift Sources/Lookup.swift Sources/Placement.swift
APP = HearthHelp.app
.PHONY: build test live replay release release-zip
build: .build/read-table.js
	mkdir -p .build
	$(SWIFT) -O Sources/*.swift -o .build/HearthHelp
	sh Scripts/sign.sh "$(APP)"

release:
	+sh Scripts/release.sh publish "$(MAKE)" "$(RELEASE_NOTES)"

release-zip:
	+sh Scripts/release.sh package "$(MAKE)"

# The extension loads both scripts through its manifest. WebKit needs one expression.
.build/read-table.js: Extension/rows.js Resources/read-table.js Makefile
	mkdir -p .build
	{ echo '(() => {'; cat Extension/rows.js; echo 'return ('; cat Resources/read-table.js; echo '); })()'; } > $@

.build/%: Resources/%
	mkdir -p .build
	cp $< $@

test: .build/cards.json
	$(SWIFT) $(CORE) Tests/Checks.swift Tests/LookupChecks.swift Tests/SessionChecks.swift -o .build/checks
	.build/checks
	node Tests/extension.cjs

live: .build/cards.json .build/read-table.js
	$(SWIFT) $(CORE) Sources/Direct.swift Tests/Live.swift -o .build/live
	.build/live

replay: .build/cards.json
	$(SWIFT) Sources/Game.swift Tests/Replay.swift -o .build/replay
	.build/replay

.PHONY: web
web: .build/read-table.js
	mkdir -p .build
	$(SWIFT) -parse-as-library Tests/Web.swift -o .build/web
	.build/web

.PHONY: icons
icons:
	mkdir -p .build/HearthHelp.iconset
	swiftc -module-cache-path .build/modules Scripts/Icons.swift -o .build/icons
	.build/icons
	iconutil -c icns .build/HearthHelp.iconset -o Resources/HearthHelp.icns
	cp .build/HearthHand*.png Resources/

.PHONY: overlay
overlay: .build/cards.json .build/read-table.js
	cp Resources/HearthHand*.png .build/
	$(SWIFT) $(CORE) Sources/Direct.swift Sources/Panel.swift Sources/Overlay.swift Tests/OverlayChecks.swift -o .build/overlay
	.build/overlay
