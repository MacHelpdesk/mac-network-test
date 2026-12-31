SHELL := /bin/bash
.PHONY: test release-sign release-notarize
.NOTPARALLEL:

VERSION := $(shell plutil -extract version raw -o - plugin/.claude-plugin/plugin.json)
IDENTIFIER := io.github.machelpdesk.mac-network-test
OUT := .release/$(VERSION)
ZIP := $(OUT)/mac-network-test-$(VERSION)-macos.zip
UNIVERSAL := swift build -c release --arch arm64 --arch x86_64

test:
	swift test
	for t in Tests/test_*.sh; do /bin/bash "$$t" || exit 1; done
	/bin/bash scripts/check-privacy.sh

# A release, in two steps. The plugin downloads this zip from the GitHub release v$(VERSION).
# After publishing it, try a first install with an empty home directory before it goes into the index:
#   HOME="$$(mktemp -d)" /bin/bash plugin/scripts/network-test.sh version
#   DEVELOPER_ID    the Developer ID Application identity of the publisher, as codesign takes it
#   NOTARY_PROFILE  the name of the notarytool profile in the keychain
release-sign:
	@test -n "$$DEVELOPER_ID" || { echo "請設定 DEVELOPER_ID（Developer ID Application 憑證）。" >&2; exit 1; }
	$(UNIVERSAL)
	mkdir -p $(OUT)
	cp "$$($(UNIVERSAL) --show-bin-path)/mac-network-test" $(OUT)/mac-network-test
	codesign --force --options runtime --timestamp --identifier $(IDENTIFIER) --sign "$$DEVELOPER_ID" $(OUT)/mac-network-test
	test "$$($(OUT)/mac-network-test version)" = "mac-network-test $(VERSION)"
	rm -f $(ZIP)
	cd $(OUT) && zip -q -X $(notdir $(ZIP)) mac-network-test

# Uploads the program to Apple. A command-line program cannot carry the ticket: macOS asks Apple for it.
release-notarize:
	@test -n "$$NOTARY_PROFILE" || { echo "請設定 NOTARY_PROFILE（鑰匙圈裡的公證設定名稱）。" >&2; exit 1; }
	xcrun notarytool submit $(ZIP) --keychain-profile "$$NOTARY_PROFILE" --wait
	@# Asking at once gets a no that this Mac then remembers for some minutes, so wait first (#33).
	for i in $$(seq 1 20); do sleep 60; \
	  codesign --verify --strict --check-notarization -R '=notarized' $(OUT)/mac-network-test && exit 0; \
	done; echo "Apple accepted the program, but this Mac cannot see it after 20 minutes." >&2; exit 1
	cd $(OUT) && shasum -a 256 $(notdir $(ZIP)) > $(notdir $(ZIP)).sha256
