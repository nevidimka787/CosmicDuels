#!/bin/bash

CLANG_FORMAT="clang-format/clang-format"

test -x $CLANG_FORMAT || { echo "error: cannot find local copy of clang-format" >&2; exit 1; }

EXIT_CODE=0

SCAN_DIRS=(
    AstroPartyWindows/AstroPartyWindows/Classes
    AstroPartyWindows/AstroPartyWindows/Constants
    AstroPartyWindows/AstroPartyWindows/SubClasses
    AstroPartyWindows/AstroPartyWindows/Types)

TRACK_FILES=()

FMT_WORK=0
FMT_DIFF=0
FMT_ALL=0

print_help() {
    cat <<EOF
Usage: $0 [options]

Options:
    -h, --help                  Show this help message
    -a, --all                   Process all files in current directory
    -f, --format                Process specified files
    -d, --diff <file1> <fileN>  Just print diff (for specified files)

Note:
    install colordiff package

Examples:
    ./format.sh --diff --all | colordiff | less -R
    ./format.sh --diff core0/core0.c radar/tracking.*
    ./format.sh --format --all
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            print_help
            exit 0
            ;;
        -a|--all)
            FMT_ALL=1
            shift
            ;;
        -f|--format)
            FMT_WORK=1
            shift
            ;;
        -d|--diff)
            shift
            FMT_DIFF=1
            ;;
        *)
            if [ $FMT_WORK -eq 0 ] && [ $FMT_DIFF -eq 0 ]; then
                echo "error: unknown argument: $1, use --help for usage" > /dev/stderr
                exit 1
            fi

            if [ -r "$1" ]; then
                TRACK_FILES+=("$1")
            else
                echo "error: cannot open file '$1'" > /dev/stderr
                exit 1
            fi

            shift
            ;;
    esac
done

if [ $FMT_WORK -eq 0 ] && [ $FMT_DIFF -eq 0 ]; then
    echo "error: you must specify a mode (--format or --diff), use --help for usage" > /dev/stderr
    exit 1
fi

has_colordiff() {
    [ -t 1 ] && command -v colordiff >/dev/null 2>&1
}

if [ $FMT_ALL -eq 1 ]; then

    while IFS= read -r file; do
        case "$file" in
            *.c|*.cc|*.cpp|*.h|*.hpp) TRACK_FILES+=("$file");;
        esac
    done < <(find ${SCAN_DIRS[@]} -type f)

fi

if [ ${#TRACK_FILES[@]} -eq 0 ]; then
    echo "error: --diff/--format requires at least one filename" > /dev/stderr
    exit 1
fi

#

if [ $FMT_DIFF -eq 1 ]; then

    for file in "${TRACK_FILES[@]}"; do

        if [ ! -f "$file" ]; then
            echo "error: $file cannot open" >&2
            continue
        fi

        diff_output=$(${CLANG_FORMAT} "$file" | diff -u "$file" -)

        if [ -n "$diff_output" ]; then
            if has_colordiff; then
                echo "$diff_output" | colordiff
            else
                echo "$diff_output"
            fi
            EXIT_CODE=1
        fi
    done

    # prevent auto formatting
    FMT_WORK=0

fi

if [ $FMT_WORK -eq 1 ]; then

    for file in "${TRACK_FILES[@]}"; do

        if [ ! -f "$file" ]; then
            echo "error: $file cannot open" >&2
            continue
        fi

        before_hash=$(sha256sum "$file" | cut -d" " -f1)

        ${CLANG_FORMAT} -i "$file"

        after_hash=$(sha256sum "$file" | cut -d" " -f1)

        if [ "$before_hash" != "$after_hash" ]; then
            echo "Formatted: $file" > /dev/stderr
        fi

    done
fi

exit $EXIT_CODE

