#!/usr/bin/env bash
# A take of gglib takes its recorded files, and check_gglib_take.sh holds
# every copy to gglib. This runs both scripts, as they are, against a
# made-up gglib in a fresh temporary folder, so their rules for copies are
# checked with no network and on Linux.
#
# The made-up gglib is files under file:// addresses, which the scripts are
# pointed at through GGLIB_RAW_URL, GGLIB_API_URL and GGLIB_RELEASES_URL: a
# file at two releases, v1.0.0 and v1.1.0, and at two commits, one the newer
# release contains and one it does not, what GitHub's compare API answers for
# each, and each release's SHA256SUMS and three archives. For the cases that
# need a 404, which a file:// address cannot answer, its files are also
# served over HTTP on 127.0.0.1, at a port the system picks. A made-up gglib
# checkout with a build of its own is there for --local. The tree the
# scripts run in is a copy of scripts/ beside a Package.swift that pins
# v1.0.0, its Sources/GGLib, a fixtures folder and the list. A take that
# is refused must leave that tree as it was, file for file. Nothing is left
# behind: the server is stopped and the folder removed on the way out.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
status=0
fail() { echo "copies: $*" >&2; status=1; }

sha256() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

T=$(mktemp -d)
SERVER=
trap '[ -z "$SERVER" ] || kill "$SERVER" 2>/dev/null; rm -rf "$T"' EXIT
GGLIB="$T/gglib"
IN=1111111111111111111111111111111111111111
OUT=2222222222222222222222222222222222222222
FIXTURES=Tests/GGChatCoreTests/Fixtures

# An mv the scripts find first, which fails a move to a path that ends in
# MV_FAILS, as a full disk or an interrupt would, and is mv otherwise.
mkdir "$T/shim"
cat >"$T/shim/mv" <<EOF
#!/bin/sh
for to; do :; done
case "\${MV_FAILS:-}" in
    ?*) case "\$to" in *"\$MV_FAILS") echo "mv: made to fail moving to \$to" >&2; exit 1 ;; esac ;;
esac
exec $(command -v mv) "\$@"
EOF
chmod +x "$T/shim/mv"

# Writes <text> to <file>, making its folder.
put() {
    mkdir -p "$(dirname "$1")"
    printf '%s\n' "$2" >"$1"
}

# One release of the made-up gglib: the three archives, their SHA256SUMS,
# and the swift archive's four files.
release() {
    local version=$1 dir="$GGLIB/releases/v$1" build="$T/build-$1"
    mkdir -p "$dir" "$build/GglibFFI.xcframework" "$build/llama.xcframework" "$build/swift"
    put "$build/GglibFFI.xcframework/Info.plist" "gglib framework $version"
    put "$build/llama.xcframework/Info.plist" "llama framework $version"
    put "$build/swift/gglib_ffi.swift" "// gglib $version"
    put "$build/swift/GglibFFI.h" "// gglib $version"
    put "$build/swift/module.modulemap" "// gglib $version"
    printf '{"gglib_version":"%s","uniffi_version":"0.29.0","llama_pin":"b%s"}\n' "$version" "${version//./}" \
        >"$build/swift/binding.json"
    python3 -I - "$build" "$dir" "$version" <<'PY'
import os, sys, zipfile
build, out, version = sys.argv[1:]
def pack(name, root, files):
    with zipfile.ZipFile(os.path.join(out, name), "w") as z:
        for f in files:
            z.write(os.path.join(build, root, f), f if root == "swift" else os.path.join(root, f))
pack(f"GglibFFI-{version}.xcframework.zip", "GglibFFI.xcframework", ["Info.plist"])
pack(f"llama-{version}.xcframework.zip", "llama.xcframework", ["Info.plist"])
pack(f"GglibFFI-swift-{version}.zip", "swift", ["gglib_ffi.swift", "GglibFFI.h", "module.modulemap", "binding.json"])
PY
    : >"$dir/SHA256SUMS"
    for zip in "GglibFFI-$version.xcframework.zip" "llama-$version.xcframework.zip" "GglibFFI-swift-$version.zip"; do
        printf '%s  %s\n' "$(sha256 "$dir/$zip")" "$zip" >>"$dir/SHA256SUMS"
    done
}

# What GitHub's compare API answers for <commit>...v<version>.
compare() {
    put "$GGLIB/api/repos/mmogr/gglib/compare/$1...v$2" "{\"status\":\"$3\",\"ahead_by\":1}"
}

release 1.0.0
release 1.1.0
put "$GGLIB/raw/v1.0.0/contracts/pinned.json" "pinned at 1.0.0"
put "$GGLIB/raw/v1.1.0/contracts/pinned.json" "pinned at 1.1.0"
put "$GGLIB/raw/v1.0.0/contracts/in.json" "in at 1.0.0"
put "$GGLIB/raw/$IN/contracts/in.json" "in at its commit"
put "$GGLIB/raw/v1.1.0/contracts/in.json" "in at 1.1.0"
put "$GGLIB/raw/v1.0.0/contracts/out.json" "out at 1.0.0"
put "$GGLIB/raw/$OUT/contracts/out.json" "out at its commit"
put "$GGLIB/raw/v1.1.0/contracts/out.json" "out at 1.1.0"
compare "$IN" 1.1.0 ahead
compare "$OUT" 1.1.0 diverged
PRISTINE_GGLIB="$T/gglib-pristine"
cp -R "$GGLIB" "$PRISTINE_GGLIB"

LIST="# The made-up list.
gglib-here.json here written by hand for this test
gglib-in.json copy contracts/in.json at $IN
gglib-out.json copy contracts/out.json at $OUT
gglib-pinned.json copy contracts/pinned.json"

# A tree that pins v1.0.0 and holds its Swift, with every copy as the list
# has it: one at the pin, one ahead at a commit v1.1.0 contains and one
# ahead at a commit it does not.
tree() {
    local dir=$1
    rm -rf "$dir"
    mkdir -p "$dir/scripts/lib" "$dir/Sources/GGLib" "$dir/$FIXTURES"
    cp "$ROOT/scripts/pin_gglib.sh" "$ROOT/scripts/check_gglib_take.sh" "$dir/scripts/"
    cp "$ROOT/scripts/lib/gglib_files.sh" "$dir/scripts/lib/"
    printf '%s\n' "$LIST" >"$dir/scripts/gglib_files.txt"
    cp "$T/build-1.0.0/swift/"* "$dir/Sources/GGLib/"
    local sums="$GGLIB/releases/v1.0.0/SHA256SUMS"
    {
        echo "// swift-tools-version: 6.2"
        echo 'let gglibVersion = "1.0.0"'
        echo "let gglibChecksum = \"$(awk '$2 == "GglibFFI-1.0.0.xcframework.zip" { print $1 }' "$sums")\""
        echo "let llamaChecksum = \"$(awk '$2 == "llama-1.0.0.xcframework.zip" { print $1 }' "$sums")\""
    } >"$dir/Package.swift"
    put "$dir/$FIXTURES/gglib-pinned.json" "pinned at 1.0.0"
    put "$dir/$FIXTURES/gglib-in.json" "in at its commit"
    put "$dir/$FIXTURES/gglib-out.json" "out at its commit"
    put "$dir/$FIXTURES/gglib-here.json" "recorded here"
    put "$dir/$FIXTURES/modelpipe-codes.json" "not gglib's"
}
tree "$T/pristine"

# Runs <command> with its stderr on a terminal 40 rows high, as a take run
# by hand has it, and copies what it writes there to this one's stderr.
on_terminal() {
    python3 -I - "$@" <<'PY'
import fcntl, os, pty, struct, subprocess, sys, termios
master, slave = pty.openpty()
fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 80, 0, 0))
child = subprocess.Popen(sys.argv[1:], stdin=subprocess.DEVNULL, stderr=slave)
os.close(slave)
while True:
    try:
        chunk = os.read(master, 4096)
    except OSError:
        break
    if not chunk:
        break
    sys.stderr.buffer.write(chunk)
sys.exit(child.wait())
PY
}

# Runs one of the tree's scripts against the made-up gglib, with GH_TOKEN
# set to TOKEN when TOKEN is set, and with no token otherwise, with its
# stderr on a terminal when TERMINAL is set, and with the made-up mv, which
# fails a move to a path that ends in MV_FAILS when that is set.
run() {
    local dir=$1 script=$2 token=() terminal=()
    shift 2
    [ -z "$TOKEN" ] || token=("GH_TOKEN=$TOKEN")
    [ -z "$TERMINAL" ] || terminal=(on_terminal)
    ${terminal[@]+"${terminal[@]}"} env -u GH_TOKEN -u GITHUB_TOKEN ${token[@]+"${token[@]}"} \
        PATH="$T/shim:$PATH" MV_FAILS="$MV_FAILS" no_proxy=127.0.0.1 NO_PROXY=127.0.0.1 \
        GGLIB_RAW_URL="${RAW:-file://$GGLIB/raw}" \
        GGLIB_API_URL="file://$GGLIB/api" \
        GGLIB_RELEASES_URL="file://$GGLIB/releases" \
        "$dir/scripts/$script" "$@" >"$T/out" 2>"$T/err"
}

# The file <file> in <dir>'s fixtures holds <text>.
holds() {
    local dir=$1 file=$2 text=$3 case=$4
    if [ "$(cat "$dir/$FIXTURES/$file")" != "$text" ]; then
        fail "$case: $file holds '$(cat "$dir/$FIXTURES/$file")', not '$text'"
    fi
}

# <script> refuses the tree <dir>, saying <words>, and leaves it as it was.
refuses() {
    local case=$1 dir=$2 script=$3 words=$4
    shift 4
    cp -R "$dir" "$T/before"
    if run "$dir" "$script" "$@"; then
        fail "$case: $script passed; it should refuse"
    elif ! grep -qF -- "$words" "$T/err"; then
        fail "$case: $script refused saying '$(cat "$T/err")'; it should say '$words'"
    fi
    if ! difference=$(diff -r "$T/before" "$dir" 2>&1); then
        fail "$case: $script changed the tree it refused: $difference"
    fi
    rm -rf "$T/before"
}

# Each case starts from the pristine tree and the pristine gglib.
fresh() {
    tree "$T/tree"
    rm -rf "$GGLIB"
    cp -R "$PRISTINE_GGLIB" "$GGLIB"
    RAW=
    TOKEN=
    TERMINAL=
    MV_FAILS=
}

# C1: every copy as the list has it passes the check.
fresh
run "$T/tree" check_gglib_take.sh || fail "C1: the check refused a tree whose copies are gglib's: $(cat "$T/err")"

# T1, T2, T3, T7, T8: the take of v1.1.0.
fresh
if ! run "$T/tree" pin_gglib.sh 1.1.0; then
    fail "take: refused v1.1.0: $(cat "$T/err")"
else
    holds "$T/tree" gglib-pinned.json "pinned at 1.1.0" "T1"
    holds "$T/tree" gglib-out.json "out at its commit" "T2"
    holds "$T/tree" gglib-in.json "in at 1.1.0" "T3"
    holds "$T/tree" gglib-here.json "recorded here" "T7"
    holds "$T/tree" modelpipe-codes.json "not gglib's" "T7"
    want="# The made-up list.
gglib-here.json here written by hand for this test
gglib-in.json copy contracts/in.json
gglib-out.json copy contracts/out.json at $OUT
gglib-pinned.json copy contracts/pinned.json"
    [ "$(cat "$T/tree/scripts/gglib_files.txt")" = "$want" ] \
        || fail "T2/T3: the list after the take is not the note of gglib-in.json gone and the rest as it was:
$(cat "$T/tree/scripts/gglib_files.txt")"
    grep -qxF 'pin_gglib: copies moved: gglib-in.json, gglib-pinned.json' "$T/out" \
        || fail "T8: the take did not say which copies moved: $(cat "$T/out")"
    grep -qxF "pin_gglib: copies kept ahead: gglib-out.json (gglib ${OUT:0:8})" "$T/out" \
        || fail "T8: the take did not say which copies were kept ahead: $(cat "$T/out")"
    grep -qxF 'let gglibVersion = "1.1.0"' "$T/tree/Package.swift" || fail "T9: Package.swift does not pin 1.1.0"
    diff -r "$T/build-1.1.0/swift" "$T/tree/Sources/GGLib" >/dev/null || fail "T9: Sources/GGLib is not v1.1.0's"
    left=$(find "$T/tree" -name '.*')
    [ -z "$left" ] || fail "S3: the take left its staging behind: $left"
    # C1 again: what the take made, the check holds.
    run "$T/tree" check_gglib_take.sh || fail "C1: the check refused what the take made: $(cat "$T/err")"
fi

# The other two answers that settle a commit: identical, contained, and
# behind, not. The release's file is the one the commit had, so the copy
# whose note goes keeps its bytes, and has still moved to the release.
fresh
compare "$IN" 1.1.0 identical
compare "$OUT" 1.1.0 behind
put "$GGLIB/raw/v1.1.0/contracts/in.json" "in at its commit"
if ! run "$T/tree" pin_gglib.sh 1.1.0; then
    fail "take: refused v1.1.0 with identical and behind: $(cat "$T/err")"
else
    holds "$T/tree" gglib-in.json "in at its commit" "T3 (identical)"
    holds "$T/tree" gglib-out.json "out at its commit" "T2 (behind)"
    grep -qxF "gglib-in.json copy contracts/in.json" "$T/tree/scripts/gglib_files.txt" \
        || fail "T3 (identical): the note of gglib-in.json did not go"
    grep -qxF "gglib-out.json copy contracts/out.json at $OUT" "$T/tree/scripts/gglib_files.txt" \
        || fail "T2 (behind): the note of gglib-out.json went"
    grep -qxF 'pin_gglib: copies moved: gglib-in.json, gglib-pinned.json' "$T/out" \
        || fail "T8: a copy whose note went, with its bytes the same, was not said to have moved: $(cat "$T/out")"
fi

# The take run by hand, with its stderr on a terminal, where bash 5 sets
# LINES to the terminal's height after each command it runs: the list it
# writes is the same.
fresh
TERMINAL=yes
if ! run "$T/tree" pin_gglib.sh 1.1.0; then
    fail "terminal: the take refused v1.1.0: $(cat "$T/err")"
else
    want=$(sed -e "s/^gglib-in.json copy contracts\/in.json at $IN\$/gglib-in.json copy contracts\/in.json/" \
        "$T/pristine/scripts/gglib_files.txt")
    [ "$(cat "$T/tree/scripts/gglib_files.txt")" = "$want" ] \
        || fail "terminal: the take run on a terminal wrote the list as:
$(cat "$T/tree/scripts/gglib_files.txt")"
fi

# T9: the Swift, the copies and the list go in before Package.swift, so a
# take whose move of any of them fails leaves Package.swift pinning v1.0.0,
# and leaves no staging behind.
for into in Sources/GGLib "$FIXTURES/gglib-pinned.json" scripts/gglib_files.txt; do
    fresh
    MV_FAILS=$into
    if run "$T/tree" pin_gglib.sh 1.1.0; then
        fail "T9 ($into): the take passed with its move to $into made to fail"
    elif ! grep -qF "made to fail moving to $T/tree/$into" "$T/err"; then
        fail "T9 ($into): the take did not stop at its move to $into: $(cat "$T/err")"
    fi
    cmp -s "$T/pristine/Package.swift" "$T/tree/Package.swift" \
        || fail "T9 ($into): Package.swift moved in before $into did"
    left=$(find "$T/tree" -name '.*')
    [ -z "$left" ] || fail "S3 ($into): the take left its staging behind: $left"
done

# T4: a copy's file gone from the release.
fresh
rm "$GGLIB/raw/v1.1.0/contracts/pinned.json"
refuses T4 "$T/tree" pin_gglib.sh gglib-pinned.json 1.1.0
fresh
rm "$GGLIB/raw/v1.1.0/contracts/in.json"
refuses "T4 (ahead, contained)" "$T/tree" pin_gglib.sh gglib-in.json 1.1.0

# T5: a download that fails, of an archive or of a copy, or an archive that
# is not its line in SHA256SUMS.
fresh
rm "$GGLIB/releases/v1.1.0/llama-1.1.0.xcframework.zip"
refuses "T5 (archive)" "$T/tree" pin_gglib.sh "could not download llama-1.1.0.xcframework.zip" 1.1.0
fresh
RAW="file://$T/nowhere"
refuses "T5 (copy)" "$T/tree" pin_gglib.sh "could not download" 1.1.0
fresh
printf 'x' >>"$GGLIB/releases/v1.1.0/GglibFFI-1.1.0.xcframework.zip"
refuses "T5 (checksum)" "$T/tree" pin_gglib.sh "does not hash to its line" 1.1.0

# T6: GitHub not answering, or answering something else, is neither yes nor
# no.
fresh
rm "$GGLIB/api/repos/mmogr/gglib/compare/$IN...v1.1.0"
refuses "T6 (no answer)" "$T/tree" pin_gglib.sh "gglib-in.json" 1.1.0
fresh
compare "$IN" 1.1.0 unknown
refuses "T6 (unknown status)" "$T/tree" pin_gglib.sh "gglib-in.json" 1.1.0
fresh
put "$GGLIB/api/repos/mmogr/gglib/compare/$OUT...v1.1.0" "<html>rate limited</html>"
refuses "T6 (not JSON)" "$T/tree" pin_gglib.sh "gglib-out.json" 1.1.0

# With a token, as the Update gglib workflow runs it, the take asks the
# same and settles the same, and prints the token nowhere, taken or not.
fresh
TOKEN=ggchat-self-test-token
if ! run "$T/tree" pin_gglib.sh 1.1.0; then
    fail "token: the take with a token refused v1.1.0: $(cat "$T/err")"
else
    holds "$T/tree" gglib-in.json "in at 1.1.0" "T3 (token)"
    holds "$T/tree" gglib-out.json "out at its commit" "T2 (token)"
fi
! grep -qF "$TOKEN" "$T/out" "$T/err" || fail "token: the take printed the token"
fresh
TOKEN=ggchat-self-test-token
rm "$GGLIB/api/repos/mmogr/gglib/compare/$IN...v1.1.0"
refuses "T6 (token, no answer)" "$T/tree" pin_gglib.sh "gglib-in.json" 1.1.0
! grep -qF "$TOKEN" "$T/out" "$T/err" || fail "token: the refused take printed the token"

# L2, L3, L4, L5, for the check and for the take.
for script in check_gglib_take.sh pin_gglib.sh; do
    set -- 1.1.0
    [ "$script" = pin_gglib.sh ] || set --
    fresh
    put "$T/tree/$FIXTURES/gglib-extra.json" "nobody listed this"
    refuses "L2 ($script)" "$T/tree" "$script" "gglib-extra.json" "$@"
    fresh
    rm "$T/tree/$FIXTURES/gglib-here.json"
    refuses "L3 ($script)" "$T/tree" "$script" "gglib-here.json" "$@"
    for line in "gglib-x.json kopy contracts/x.json" "gglib-x.json copy" "gglib-x.json here" \
        "gglib-x.json  copy contracts/x.json" "gglib-x.json copy contracts/x.json at" \
        "gglib-x.json copy /contracts/x.json" "gglib-x.json copy contracts/../x.json" \
        "gglib-pinned.json copy contracts/pinned.json" "x.json copy contracts/x.json" " # indented"; do
        fresh
        put "$T/tree/$FIXTURES/gglib-x.json" "x"
        printf '%s\n' "$line" >>"$T/tree/scripts/gglib_files.txt"
        refuses "L4 ($script, '$line')" "$T/tree" "$script" "gglib_files.txt line 6" "$@"
    done
    for note in "${IN:0:8}" "${IN}1" "$(printf '%s' "$IN" | tr 1 G)"; do
        fresh
        sed -e "s/ at $IN\$/ at $note/" "$T/pristine/scripts/gglib_files.txt" >"$T/tree/scripts/gglib_files.txt"
        refuses "L5 ($script, $note)" "$T/tree" "$script" "gglib_files.txt line 3" "$@"
    done
done

# C2: a byte changed in a copy, named, with how to take it again.
fresh
put "$T/tree/$FIXTURES/gglib-pinned.json" "pinned at 1.0.1"
refuses C2 "$T/tree" check_gglib_take.sh "gglib-pinned.json is not gglib's contracts/pinned.json at v1.0.0"
grep -qF "curl -fsSL -o $FIXTURES/gglib-pinned.json file://$GGLIB/raw/v1.0.0/contracts/pinned.json" "$T/err" \
    || fail "C2: the check did not say how to take gglib-pinned.json again: $(cat "$T/err")"

# C3: an ahead copy is held to its commit, not to the pin.
fresh
put "$T/tree/$FIXTURES/gglib-out.json" "out at 1.0.0"
refuses C3 "$T/tree" check_gglib_take.sh "gglib-out.json is not gglib's contracts/out.json at $OUT"

# C4: a copy with no note is held to the pin, even when it is gglib's at a
# commit.
fresh
sed -e "s/ at $IN\$//" "$T/pristine/scripts/gglib_files.txt" >"$T/tree/scripts/gglib_files.txt"
refuses C4 "$T/tree" check_gglib_take.sh "gglib-in.json is not gglib's contracts/in.json at v1.0.0"

# C5: a download that fails is a failure.
fresh
RAW="file://$T/nowhere"
refuses C5 "$T/tree" check_gglib_take.sh "could not download"
fresh
rm "$GGLIB/raw/$OUT/contracts/out.json"
refuses "C5 (one file)" "$T/tree" check_gglib_take.sh "gglib-out.json"

# T4 and C5 over HTTP, as raw.githubusercontent.com answers: a file gglib
# does not have is a 404 with a body, which is never taken for the file. A
# file:// address cannot say 404, so gglib's files are served here, from a
# port the system picks on 127.0.0.1.
python3 -I - "$GGLIB/raw" "$T/port" <<'PY' &
import functools, http.server, os, sys
root, port = sys.argv[1:]
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=root))
with open(port + ".part", "w") as out:
    out.write(str(server.server_address[1]))
os.rename(port + ".part", port)
server.serve_forever()
PY
SERVER=$!
for _ in $(seq 100); do
    [ -f "$T/port" ] && break
    sleep 0.1
done
if ! [ -f "$T/port" ]; then
    fail "HTTP: the made-up gglib's files could not be served on 127.0.0.1"
else
    fresh
    RAW="http://127.0.0.1:$(cat "$T/port")"
    rm "$GGLIB/raw/v1.1.0/contracts/pinned.json"
    refuses "T4 (HTTP)" "$T/tree" pin_gglib.sh "gglib-pinned.json: gglib has no contracts/pinned.json at v1.1.0" 1.1.0
    fresh
    RAW="http://127.0.0.1:$(cat "$T/port")"
    rm "$GGLIB/raw/v1.0.0/contracts/pinned.json"
    refuses "C5 (HTTP)" "$T/tree" check_gglib_take.sh "gglib-pinned.json: gglib has no contracts/pinned.json at v1.0.0"
    fresh
    RAW="http://127.0.0.1:$(cat "$T/port")"
    run "$T/tree" check_gglib_take.sh || fail "C1 (HTTP): the check refused a tree whose copies are gglib's: $(cat "$T/err")"
fi
kill "$SERVER" 2>/dev/null || true
wait "$SERVER" 2>/dev/null || true
SERVER=

# C6: the Swift is still held to the release.
fresh
printf '// edited\n' >>"$T/tree/Sources/GGLib/gglib_ffi.swift"
refuses C6 "$T/tree" check_gglib_take.sh "Sources/GGLib is not GglibFFI-swift-1.0.0.zip as released"

# T10: --local takes a made-up gglib checkout's build into build/ and
# Sources/GGLib, and touches no copy, not the list and not Package.swift,
# even when the list would be refused: it never reads it.
CHECKOUT="$T/checkout"
APPLE="$CHECKOUT/target/apple"
put "$CHECKOUT/scripts/llama_pin.sh" '#!/bin/sh
echo b9999'
chmod +x "$CHECKOUT/scripts/llama_pin.sh"
put "$CHECKOUT/Cargo.toml" '[workspace.package]
version = "9.9.9"'
put "$CHECKOUT/Cargo.lock" '[[package]]
name = "uniffi"
version = "0.29.0"'
put "$APPLE/GglibFFI.xcframework/Info.plist" "gglib framework, built locally"
put "$APPLE/llama-b9999/llama.xcframework/Info.plist" "llama framework, built locally"
put "$APPLE/llama-b9999/pin.txt" "b9999"
for file in gglib_ffi.swift GglibFFI.h module.modulemap; do
    put "$APPLE/swift/$file" "// $file, built locally"
done
for list in kept refused; do
    fresh
    if [ "$list" = refused ]; then
        put "$T/tree/$FIXTURES/gglib-extra.json" "nobody listed this"
        printf 'not a line of the list\n' >>"$T/tree/scripts/gglib_files.txt"
    fi
    cp -R "$T/tree" "$T/before"
    if ! run "$T/tree" pin_gglib.sh --local "$CHECKOUT"; then
        fail "T10 ($list list): --local refused a checkout with its build: $(cat "$T/err")"
    else
        for path in "$FIXTURES" scripts/gglib_files.txt Package.swift; do
            diff -r "$T/before/$path" "$T/tree/$path" >/dev/null || fail "T10 ($list list): --local changed $path"
        done
        diff -r "$APPLE/GglibFFI.xcframework" "$T/tree/build/GglibFFI.xcframework" >/dev/null \
            || fail "T10 ($list list): build/GglibFFI.xcframework is not the checkout's"
        diff -r "$APPLE/llama-b9999/llama.xcframework" "$T/tree/build/llama.xcframework" >/dev/null \
            || fail "T10 ($list list): build/llama.xcframework is not the checkout's"
        for file in gglib_ffi.swift GglibFFI.h module.modulemap; do
            cmp -s "$APPLE/swift/$file" "$T/tree/Sources/GGLib/$file" \
                || fail "T10 ($list list): Sources/GGLib/$file is not the checkout's"
        done
        [ "$(jq -c . "$T/tree/Sources/GGLib/binding.json")" = \
            '{"gglib_version":"9.9.9","uniffi_version":"0.29.0","llama_pin":"b9999"}' ] \
            || fail "T10 ($list list): binding.json is not the checkout's: $(cat "$T/tree/Sources/GGLib/binding.json")"
        left=$(find "$T/tree" -name '.*')
        [ -z "$left" ] || fail "S3 (--local): it left its staging behind: $left"
    fi
    rm -rf "$T/before"
done

# W1: the Update gglib workflow commits the copies and the list with the
# Swift and the manifest.
staged=$(grep -E '^ +git add ' "$ROOT/.github/workflows/update-gglib.yml" || true)
for wanted in Package.swift Sources/GGLib "$FIXTURES" scripts/gglib_files.txt; do
    case " $staged " in
        *" $wanted "*) ;;
        *) fail "W1: the Update gglib workflow's commit leaves out $wanted: '$staged'" ;;
    esac
done

[ $status -eq 0 ] && echo "copies: ok"
exit $status
