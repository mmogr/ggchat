# shellcheck shell=bash
# Sourced by scripts/pin_gglib.sh and scripts/check_gglib_take.sh, after
# ROOT is set and `fail` is defined: the rules for the copies of gglib's
# files in Tests/GGChatCoreTests/Fixtures, in one place, so the take and the
# check follow the same ones, and scripts/check_gglib_copies.sh, which runs
# both against a made-up gglib, checks those.
#
# scripts/gglib_files.txt names every gglib-* file there, one a line, in the
# forms its own header gives: a copy of a file in gglib, with that file's
# path there and, when the copy is ahead of the pin, the gglib commit it was
# taken at; or a file recorded here, with what recorded it.
#
# gglib's file is read from $GGLIB_RAW_URL/<tag or commit>/<path>, and
# whether a release contains a commit is asked of GitHub's compare API under
# $GGLIB_API_URL, with GH_TOKEN or GITHUB_TOKEN when either is set. A
# release's archives are under $GGLIB_RELEASES_URL/v<version>. Each is
# GitHub's own address unless it is set; check_gglib_copies.sh points all
# three at files, and the first, for its 404s, at a server on 127.0.0.1.
#
# Every function here stops the script with `fail` rather than returning a
# status, so each is called alone, never inside `if`, `||` or `$(…)`, where a
# failure would be read as an answer or lost with its subshell.

GGLIB_RAW_URL=${GGLIB_RAW_URL:-https://raw.githubusercontent.com/mmogr/gglib}
GGLIB_API_URL=${GGLIB_API_URL:-https://api.github.com}
GGLIB_RELEASES_URL=${GGLIB_RELEASES_URL:-https://github.com/mmogr/gglib/releases/download}
GGLIB_FILES="$ROOT/scripts/gglib_files.txt"
FIXTURES_DIR=Tests/GGChatCoreTests/Fixtures
FIXTURES="$ROOT/$FIXTURES_DIR"

# Reads the list into LIST_LINES, every line as it is, and, for each copy,
# its fixture, its path in gglib, its note (a commit, or empty) and its
# line's index in LIST_LINES. (Not LINES: bash 5 sets that one to the
# terminal's height after each command run with stderr on a terminal.)
# Fails on a line in none of the three forms, a name that is not a gglib-*
# file's, a path that leaves gglib's tree, a note that is not a full commit,
# and a fixture listed twice. Then fails unless every gglib-* file in the
# fixtures folder is listed and every listed file is there.
gglib_files_read() {
    local line number=0 name kind path at extra listed=" "
    local name_re='^gglib-[A-Za-z0-9._-]+$' path_re='^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$' commit_re='^[0-9a-f]{40}$'
    LIST_LINES=()
    COPY_NAMES=()
    COPY_PATHS=()
    COPY_AT=()
    COPY_LINE=()
    [ -f "$GGLIB_FILES" ] || fail "scripts/gglib_files.txt is missing"
    while IFS= read -r line || [ -n "$line" ]; do
        number=$((number + 1))
        LIST_LINES+=("$line")
        case "$line" in '' | '#'*) continue ;; esac
        read -r name kind path at extra <<<"$line"
        if ! [[ $name =~ $name_re ]]; then
            fail "scripts/gglib_files.txt line $number does not start with a gglib-* file's name: '$line'"
        fi
        case "$listed" in *" $name "*) fail "scripts/gglib_files.txt line $number lists $name again" ;; esac
        listed="$listed$name "
        if [ "$kind" = here ] && [ -n "$path" ] && [ "${line#"$name here "}" != "$line" ]; then
            continue
        fi
        if [ "$kind" != copy ] || ! [[ $path =~ $path_re ]] || [[ /$path/ == */../* ]] \
            || { [ -n "$at" ] && { [ "$at" != at ] || ! [[ $extra =~ $commit_re ]]; }; } \
            || { [ "$line" != "$name copy $path" ] && [ "$line" != "$name copy $path at $extra" ]; }; then
            fail "scripts/gglib_files.txt line $number is not '<file> copy <path in gglib>', '<file> copy <path in gglib> at <40-hex gglib commit>' or '<file> here <what recorded it>': '$line'"
        fi
        COPY_NAMES+=("$name")
        COPY_PATHS+=("$path")
        COPY_AT+=("${extra:-}")
        COPY_LINE+=($((number - 1)))
    done <"$GGLIB_FILES"

    local file unlisted="" missing=""
    for file in "$FIXTURES"/gglib-*; do
        [ -e "$file" ] || continue
        case "$listed" in *" ${file##*/} "*) ;; *) unlisted="$unlisted ${file##*/}" ;; esac
    done
    for name in $listed; do
        [ -f "$FIXTURES/$name" ] || missing="$missing $name"
    done
    [ -z "$unlisted" ] || fail "scripts/gglib_files.txt does not list$unlisted: name each, as a copy or as recorded here"
    [ -z "$missing" ] || fail "scripts/gglib_files.txt lists$missing, which $FIXTURES_DIR does not hold"
}

# Downloads gglib's <path> at <tag or commit> to <out>, for the copy <name>.
gglib_fetch() {
    local name=$1 ref=$2 path=$3 out=$4 url="$GGLIB_RAW_URL/$2/$3" code got=0
    code=$(curl -fsSL --retry 3 -o "$out" -w '%{http_code}' "$url" 2>/dev/null) || got=$?
    [ "$got" -eq 0 ] && return 0
    [ "$code" != 404 ] || fail "$name: gglib has no $path at $ref ($url)"
    fail "$name: could not download gglib's $path at $ref from $url"
}

# Sets CONTAINS to yes when release v<version> contains <commit>, and to no
# when it does not, as GitHub's compare API says, for the copy <name>; the
# answer is written to <out>. No answer, or any other, is a failure: it is
# never taken for either.
gglib_contains() {
    local name=$1 commit=$2 version=$3 out=$4 said
    local url="$GGLIB_API_URL/repos/mmogr/gglib/compare/$commit...v$version" token=${GH_TOKEN:-${GITHUB_TOKEN:-}}
    local asked="$name: could not ask GitHub whether gglib v$version contains $commit"
    if [ -n "$token" ]; then
        # The token goes in on stdin, not on the command line, where any
        # process could read it.
        printf 'Authorization: Bearer %s\n' "$token" \
            | curl -fsSL --retry 3 -H @- -H 'Accept: application/vnd.github+json' -o "$out" "$url" 2>/dev/null \
            || fail "$asked ($url)"
    else
        curl -fsSL --retry 3 -H 'Accept: application/vnd.github+json' -o "$out" "$url" 2>/dev/null \
            || fail "$asked ($url)"
    fi
    said=$(jq -er '.status | strings' "$out" 2>/dev/null) || fail "$asked: GitHub's answer has no status"
    case "$said" in
        ahead | identical) CONTAINS=yes ;;
        behind | diverged) CONTAINS=no ;;
        *) fail "$asked: GitHub answered '$said'" ;;
    esac
}

# The take of release v<version>'s copies, into <work>, changing nothing
# here: a copy with no note is downloaded at the release's tag, and so is one
# whose note's commit the release contains, and that note goes; one whose
# commit the release does not contain is kept as it is, with its note, so no
# copy moves backwards. Leaves each copy that moved in <work>/copies, the
# list as it is to be in <work>/gglib_files.txt, and the names in MOVED and
# KEPT.
gglib_files_take() {
    local version=$1 work=$2 i line
    MOVED=()
    KEPT=()
    mkdir "$work/copies"
    for ((i = 0; i < ${#COPY_NAMES[@]}; i++)); do
        if [ -n "${COPY_AT[i]}" ]; then
            gglib_contains "${COPY_NAMES[i]}" "${COPY_AT[i]}" "$version" "$work/compare.json"
            if [ "$CONTAINS" = no ]; then
                KEPT+=("${COPY_NAMES[i]} (gglib ${COPY_AT[i]:0:8})")
                continue
            fi
            LIST_LINES[${COPY_LINE[i]}]="${COPY_NAMES[i]} copy ${COPY_PATHS[i]}"
        fi
        gglib_fetch "${COPY_NAMES[i]}" "v$version" "${COPY_PATHS[i]}" "$work/copies/${COPY_NAMES[i]}"
        # One whose note went has moved to the release, even with its bytes
        # the same.
        if [ -z "${COPY_AT[i]}" ] && cmp -s "$work/copies/${COPY_NAMES[i]}" "$FIXTURES/${COPY_NAMES[i]}"; then
            rm "$work/copies/${COPY_NAMES[i]}"
        else
            MOVED+=("${COPY_NAMES[i]}")
        fi
    done
    : >"$work/gglib_files.txt"
    for line in ${LIST_LINES[@]+"${LIST_LINES[@]}"}; do
        printf '%s\n' "$line" >>"$work/gglib_files.txt"
    done
}

# Fails unless each copy is byte for byte gglib's file at the commit its note
# names, or, with none, at release v<version>; downloads into <work>. Every
# copy that differs is named, with the command that takes it again.
gglib_files_check() {
    local version=$1 work=$2 i ref differ=""
    for ((i = 0; i < ${#COPY_NAMES[@]}; i++)); do
        ref=${COPY_AT[i]:-v$version}
        gglib_fetch "${COPY_NAMES[i]}" "$ref" "${COPY_PATHS[i]}" "$work/${COPY_NAMES[i]}"
        if ! cmp -s "$work/${COPY_NAMES[i]}" "$FIXTURES/${COPY_NAMES[i]}"; then
            differ="$differ
  ${COPY_NAMES[i]} is not gglib's ${COPY_PATHS[i]} at $ref; take it again with
    curl -fsSL -o $FIXTURES_DIR/${COPY_NAMES[i]} $GGLIB_RAW_URL/$ref/${COPY_PATHS[i]}"
        fi
    done
    [ -z "$differ" ] || fail "a copy of gglib's files is not gglib's:$differ"
}
