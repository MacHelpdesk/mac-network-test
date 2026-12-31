#!/bin/bash
# Tests for plugin/scripts/network-test.sh
#
# HOME points at a temp directory and the download, signature and notarization checks are replaced, so nothing in
# the real home is touched and nothing is downloaded.
#
# Usage: /bin/bash Tests/test_launcher.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
pass=0
fail=0
check() { # name expected actual
    if [ "$2" = "$3" ]; then
        pass=$((pass + 1)); echo "ok   $1"
    else
        fail=$((fail + 1)); printf 'FAIL %s\n     expected [%s]\n     got      [%s]\n' "$1" "$2" "$3"
    fi
}

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
VERSION="$(plutil -extract version raw -o - "$ROOT/plugin/.claude-plugin/plugin.json")"

# A stand-in for the released program: prints its version, else its arguments.
make_release() { # version directory
    mkdir -p "$2"
    # shellcheck disable=SC2016
    printf '#!/bin/bash\nif [ "${1:-}" = version ]; then echo "mac-network-test %s"; else echo "ran: $*"; exit 7; fi\n' "$1" \
        >"$2/mac-network-test"
}

# Runs the launcher in a shell of its own with parts replaced. $1: replacements, rest: arguments.
launch() {
    local replaced="$1"
    shift
    HOME="$T/person" /bin/bash -c '
        . "$1"; replaced="$2"; shift 2
        download() { echo download >>"$LOG"; cp "$RELEASE" "$2"; }
        signed() { echo signed >>"$LOG"; }
        notarized() { echo notarized >>"$LOG"; }
        eval "$replaced"
        main "$@"' launcher "$ROOT/plugin/scripts/network-test.sh" "$replaced" "$@" 2>"$T/err"
}
fresh() { rm -rf "$T/person"; mkdir -p "$T/person"; : >"$LOG"; }
steps() { tr '\n' ' ' <"$LOG" | sed 's/ $//'; }
kept() { if [ -e "$INSTALLED" ]; then echo yes; else echo no; fi; }

export LOG="$T/log" RELEASE="$T/release.zip"
make_release "$VERSION" "$T/good"
(cd "$T/good" && zip -q "$RELEASE" mac-network-test)
INSTALLED="$T/person/.local/libexec/mac-network-test/$VERSION/mac-network-test"

# spectra-scenario: network-plugin / The released program is installed once and then used / first use
fresh
out="$(launch : quick --json)"
check "first use runs the program with its arguments" "ran: quick --json" "$out"
check "first use downloads once and checks it" "download signed notarized signed" "$(steps)"
check "the program is kept" yes "$(kept)"
check "no temporary directory is left" 1 \
    "$(find "$T/person/.local/libexec/mac-network-test" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')"

# spectra-scenario: network-plugin / The released program is installed once and then used / later use
: >"$LOG"
launch : quick --json >/dev/null
check "the exit code of the program is passed on" 7 "$?"
check "later use checks the signature and downloads nothing" signed "$(steps)"

# spectra-scenario: network-plugin / Nothing unchecked is run / a file that fails a check
for part in signed notarized; do
    fresh
    out="$(launch "$part() { return 1; }" quick)"
    check "$part fails: exit code, and nothing ran" "1/" "$?/$out"
    check "$part fails: nothing was kept, not even the download" "no/0" \
        "$(kept)/$(find "$T/person/.local/libexec/mac-network-test" -mindepth 1 | wc -l | tr -d ' ')"
done

# spectra-scenario: network-plugin / Nothing unchecked is run / a program notarized minutes ago
fresh
launch 'notarized() { return 1; }' quick >/dev/null
message="$(cat "$T/err")"
check "not notarized yet: the message says to try again later" yes \
    "$(echo "$message" | grep -q '公證.*幾分鐘' && echo yes || echo "$message")"
fresh
launch 'signed() { return 1; }' quick >/dev/null
message="$(cat "$T/err")"
check "a wrong signature: the message does not say to try again" no \
    "$(echo "$message" | grep '簽章' | grep -qv '幾分鐘' && echo no || echo "$message")"

# The checks themselves, not their replacements: an unsigned program, and one that Apple signed.
printf 'int main(void) { return 0; }\n' >"$T/unsigned.c"
cc -o "$T/unsigned" "$T/unsigned.c"
for part in signed notarized; do
    for program in "$T/unsigned" /bin/ls; do
        # shellcheck disable=SC2016
        answer="$(/bin/bash -c '. "$1"; if "$2" "$3"; then echo accepted; else echo refused; fi' check \
            "$ROOT/plugin/scripts/network-test.sh" "$part" "$program" 2>/dev/null)"
        check "$part refuses $(basename "$program")" refused "$answer"
    done
done

fresh
launch : quick >/dev/null
out="$(launch 'signed() { return 1; }' quick)"
check "an installed program that no longer passes is not run" "1/" "$?/$out"

# spectra-scenario: network-plugin / Nothing unchecked is run / another version
make_release 9.9.9 "$T/other"
(cd "$T/other" && zip -q "$T/other.zip" mac-network-test)
fresh
out="$(RELEASE="$T/other.zip" launch : quick)"
check "a release of another version is refused" "1/" "$?/$out"
check "a release of another version is not kept" no "$(kept)"

make_release "$VERSION" "$T/extra"
echo x >"$T/extra/more"
(cd "$T/extra" && zip -q "$T/extra.zip" mac-network-test more)
fresh
out="$(RELEASE="$T/extra.zip" launch : quick)"
check "an archive with something else in it is refused" "1/" "$?/$out"

mkdir -p "$T/linked"
ln -s /bin/ls "$T/linked/mac-network-test"
(cd "$T/linked" && zip -q -y "$T/linked.zip" mac-network-test)
fresh
out="$(RELEASE="$T/linked.zip" launch : version)"
check "an archive that holds a link is refused" "1/no" "$?/$(kept)"

fresh
mkdir -p "$(dirname "$INSTALLED")"
echo broken >"$INSTALLED"
out="$(launch : quick)"
check "an install directory without a usable program is replaced" "7/ran: quick" "$?/$out"

out="$(HOME='' /bin/bash "$ROOT/plugin/scripts/network-test.sh" quick 2>&1)"
check "no home directory: a message, not an error of the shell" \
    "1/mac-network-test: 找不到家目錄（HOME）。" "$?/$out"

fresh
out="$(launch 'download() { return 22; }' quick)"
check "a failed download stops" "1/" "$?/$out"
check "messages go to standard error" 1 "$(grep -c '版失敗' "$T/err")"

fresh
out="$(launch 'system_version() { echo 13.6; }' quick)"
check "an older macOS is refused before the download" "1//" "$?/$out/$(steps)"

check "the plugin and the program have one version" "$VERSION" \
    "$(sed -n 's/.*static let current = "\(.*\)"/\1/p' "$ROOT/Sources/MacNetworkTestCLI/Version.swift")"

echo "passed $pass, failed $fail"
[ "$fail" -eq 0 ]
