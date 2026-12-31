#!/bin/bash
# Runs mac-network-test with the given arguments. Installs the release that belongs to this plugin first when it
# is not there yet: ~/.local/libexec/mac-network-test/<version>/.
#
# Nothing is run before it is known to carry the publisher's Developer ID signature; a download also has to be
# notarized and of the right version. Standard output belongs to the program, so every message goes to standard
# error. There is no switch to skip a check: the tests load this file and replace single functions.
set -uo pipefail
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH

REPO="MacHelpdesk/mac-network-test"
TEAM="6W377FS7BS"
IDENTIFIER="io.github.machelpdesk.mac-network-test"
MINIMUM_MACOS=14
MANIFEST="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/.claude-plugin/plugin.json"
WORK=""

say() { printf 'mac-network-test: %s\n' "$1" >&2; }
fail() {
    say "$1"
    exit 1
}

system_version() { sw_vers -productVersion; }

download() { # version file
    # -q comes first: the settings file of the person is not read.
    curl -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --max-time 300 \
        --output "$2" "https://github.com/$REPO/releases/download/v$1/mac-network-test-$1-macos.zip" >&2
}

signed() { # program
    codesign --verify --strict -R "=anchor apple generic and identifier \"$IDENTIFIER\" \
and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists \
and certificate leaf[subject.OU] = \"$TEAM\"" "$1" 2>/dev/null
}
notarized() { codesign --verify --strict --check-notarization -R '=notarized' "$1" 2>/dev/null; }

install_release() { # version directory
    local base
    base="$(dirname "$2")"
    mkdir -p "$base" || fail "無法建立 ${base}。"
    WORK="$(mktemp -d "$base/.download.XXXXXX")" || fail "無法建立暫存目錄。"
    trap 'rm -rf "$WORK"' EXIT
    trap 'exit 1' HUP INT TERM
    say "第一次使用，正在下載 $1 版（只會下載一次）…"
    download "$1" "$WORK/release.zip" ||
        fail "下載 $1 版失敗。請確認網路，以及這個版本已經發布：https://github.com/$REPO/releases"
    [ "$(zipinfo -1 "$WORK/release.zip" 2>/dev/null)" = mac-network-test ] || fail "下載的檔案內容不符，已刪除。"
    mkdir "$WORK/$1" && unzip -q "$WORK/release.zip" -d "$WORK/$1" >&2 || fail "下載的檔案無法解開，已刪除。"
    [ -f "$WORK/$1/mac-network-test" ] && [ ! -L "$WORK/$1/mac-network-test" ] ||
        fail "下載的檔案內容不符，已刪除。"
    chmod 755 "$WORK/$1/mac-network-test"
    signed "$WORK/$1/mac-network-test" || fail "下載的程式沒有通過簽章檢查，已刪除。"
    # For some minutes after a release is notarized, the answer of Apple can still be no (#33).
    notarized "$WORK/$1/mac-network-test" ||
        fail "下載的程式沒有通過公證檢查，沒有執行，已刪除。版本剛發布時，Apple 的公證紀錄可能還查不到。請確認網路，過幾分鐘再試一次。"
    [ "$("$WORK/$1/mac-network-test" version 2>/dev/null)" = "mac-network-test $1" ] ||
        fail "下載的程式不是 $1 版，已刪除。"
    # Another session may have finished first. Its copy passed the same checks. A directory without the program
    # is in the way.
    if [ ! -x "$2/mac-network-test" ]; then
        if [ -e "$2" ] || [ -L "$2" ]; then mv "$2" "$WORK/unusable" || fail "無法移開 ${2}。"; fi
        mv "$WORK/$1" "$2" || fail "無法放進 ${2}。"
    fi
    rm -rf "$WORK"
    trap - EXIT HUP INT TERM
}

main() {
    local version directory system
    system="$(system_version)"
    [ "${system%%.*}" -ge "$MINIMUM_MACOS" ] 2>/dev/null || fail "需要 macOS $MINIMUM_MACOS 以上，這台是 ${system}。"
    [ -d "${HOME:-}" ] || fail "找不到家目錄（HOME）。"
    version="$(plutil -extract version raw -o - "$MANIFEST" 2>/dev/null)"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "讀不到 plugin 的版本：$MANIFEST"
    directory="$HOME/.local/libexec/mac-network-test/$version"
    [ -x "$directory/mac-network-test" ] || install_release "$version" "$directory"
    signed "$directory/mac-network-test" ||
        fail "$directory 裡的程式沒有通過簽章檢查，沒有執行。刪掉這個資料夾後再試一次，會重新下載。"
    exec "$directory/mac-network-test" "$@"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then main "$@"; fi
