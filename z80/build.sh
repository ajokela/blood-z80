#!/usr/bin/env bash
# Builds the Z80 compiler and the ROMs in this folder.
#
#   z80/build.sh         build everything, then compare the ROMs with z80/roms
#   z80/build.sh roms    rebuild only the ROMs, with the compiler from the last run
#
# Settings (all optional):
#   BLOOD=/path/to/blood        the stock Blood 0.0.22 compiler that builds this one
#   LLVM_Z80=/path/to/llvm-z80  an unpacked llvm-z80 23.1.7-r1, to skip the download
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

HOST_VERSION=0.0.22
LLVM_RELEASE=23.1.7-r1
BLOOD=${BLOOD:-$HOME/.blood/toolchains/v$HOST_VERSION/blood}
LLVM_Z80=${LLVM_Z80:-$ROOT/target/llvm-z80}
COMPILER=$ROOT/target/blood-z80
STD_STORE=$ROOT/target/std-store-z80
HOST_DB=$ROOT/target/z80-host-db
STD_DB=$ROOT/target/z80-std-db

say() { printf '\n==> %s\n' "$*"; }
die() { printf 'build.sh: %s\n' "$*" >&2; exit 1; }

sha256() {
    if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

get_llvm_z80() {
    [ -x "$LLVM_Z80/bin/clang" ] && return
    [ "$LLVM_Z80" = "$ROOT/target/llvm-z80" ] || die "no bin/clang in $LLVM_Z80"
    local platform sum
    case "$(uname -sm)" in
        "Darwin arm64")  platform=macOS-ARM64; sum=b9ea31b927aec9759b66998f3b25eb1a041c730b2b4706464e848f17fad36b5e ;;
        "Linux x86_64")  platform=Linux-X64;   sum=a98582dcbcca0043806b2d96683d1455d6b7d6dc26623a14d67a6ee4dac9a4a2 ;;
        "Linux aarch64") platform=Linux-ARM64; sum=999ebe740eda42eb69d1fa6866a824aa3a24756a2cd1f25c3c2b169b949309ae ;;
        *) die "llvm-z80 has no build for $(uname -sm)" ;;
    esac
    local archive=$ROOT/target/llvm-z80.tar.xz
    say "Downloading llvm-z80 $LLVM_RELEASE for $platform (about 170 MB)"
    mkdir -p "$ROOT/target"
    curl -fL --retry 3 -o "$archive" \
        "https://github.com/llvm-z80/llvm-z80/releases/download/llvmz80-$LLVM_RELEASE/LLVM-Z80-$LLVM_RELEASE-$platform.tar.xz"
    [ "$(sha256 "$archive")" = "$sum" ] || die "the checksum of $archive is wrong"
    mkdir -p "$LLVM_Z80"
    tar -xf "$archive" -C "$LLVM_Z80" --strip-components=1
    rm "$archive"
}

build_compiler() {
    [ -x "$BLOOD" ] || die "Blood $HOST_VERSION is not installed. Run:
    sh tools/install/install.sh --version $HOST_VERSION --no-default"
    # Blood does not stage changed sources into a database it has already checked, so start clean.
    rm -rf "$HOST_DB" "$STD_DB" "$STD_STORE"
    say "Building the compiler (a few minutes)"
    "$BLOOD" --db "$HOST_DB" load --stage-only .
    "$BLOOD" --db "$HOST_DB" build --dev blood.drive.main -o "$COMPILER"

    say "Building the standard library for it"
    "$COMPILER" --db "$STD_DB" load --stage-only .
    "$COMPILER" --db "$STD_DB" build --std-store "$STD_STORE"
}

# rom <name> <entry point> <optimization level>
rom() {
    BLOOD_CC=$LLVM_Z80/bin/clang "$COMPILER" build "$2" --target z80 --opt "$3" -o "out/$1.elf"
    "$LLVM_Z80/bin/llvm-objcopy" -O binary "out/$1.elf" "out/$1.bin"
}

build_roms() {
    [ -x "$COMPILER" ] || die "there is no compiler yet. Run z80/build.sh first."
    say "Building the ROMs"
    export BLOOD_STD_STORE=$STD_STORE
    cd "$ROOT/z80"
    rm -rf .blood out
    mkdir out
    "$COMPILER" load .
    rom mandel     mandel.main            z
    rom bloodos    bloodos.main           z
    rom vault      vault.main             z
    rom life       life.main              z
    rom sieve      sieve.main             z
    rom calc       calc.main              z
    rom mandelbrot mandelbrot.main        z
    rom z80basic   z80basic.main          2
    rom z80hal     z80hal.main            2
    rom z80ovf     z80traps.overflow_main 2
    rom z80bnd     z80traps.bounds_main   2
    rom z80input   z80input.main          2
    rom z80sizes   z80sizes.main          2
    rom z80heap    z80heap.main           z
}

compare_roms() {
    say "Comparing with z80/roms"
    local f changed=0
    for f in roms/*.bin; do
        if cmp -s "$f" "out/${f#roms/}"; then
            echo "same       ${f#roms/}"
        else
            echo "different  ${f#roms/}"
            changed=1
        fi
    done
    [ "$changed" = 0 ] || echo "That is expected if you changed the compiler or a program."
}

case "${1:-all}" in
    all)  get_llvm_z80; build_compiler; build_roms; compare_roms ;;
    roms) get_llvm_z80; build_roms; compare_roms ;;
    *)    die "usage: z80/build.sh [roms]" ;;
esac
