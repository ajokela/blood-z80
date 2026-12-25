#!/usr/bin/env bash
# Runs the test ROMs in z80/out and compares what they do with what they should do.
#
# Needs ucsim_z80 (part of uCsim and SDCC) and the retroshield emulator from
# https://github.com/ajokela/retro-z80-emulator
# Set RETROSHIELD=/path/to/retroshield if it is not on your PATH.
set -euo pipefail
cd "$(dirname "$0")"

LLVM_Z80=${LLVM_Z80:-$PWD/../target/llvm-z80}
RETROSHIELD=${RETROSHIELD:-retroshield}
for tool in ucsim_z80 "$RETROSHIELD"; do
    command -v "$tool" >/dev/null || { echo "run-tests.sh: cannot find $tool" >&2; exit 1; }
done
failed=0

check() { # name, expected, actual
    if [ "$2" = "$3" ]; then
        echo "ok    $1: $3"
    else
        echo "FAIL  $1: expected $2, got $3"
        failed=1
    fi
}

# A program that finishes halts at 0x001c with main's result in DE.
# A trap halts in its handler with the trap number in BC.
simulate() { # ROM
    local log
    "$LLVM_Z80/bin/llvm-objcopy" -O ihex "out/$1.elf" "out/$1.ihx"
    log=$(printf 'run\ninfo reg\nquit\n' | ucsim_z80 -q "out/$1.ihx" 2>&1)
    if grep -q 'Stop at 0x00001d' <<<"$log"; then
        echo "returned $((16#$(sed -nE 's/.*DE= 0x([0-9a-f]{4}).*/\1/p' <<<"$log")))"
    else
        echo "trap $((16#$(sed -nE 's/.*BC= 0x([0-9a-f]{4}).*/\1/p' <<<"$log")))"
    fi
}

# Sends text to a ROM over the serial port. Prints its last line, or the handler it halted in.
serial() { # ROM, text
    local out pc
    out=$(printf '%s' "$2" | "$RETROSHIELD" -d -c 10000000 "out/$1.bin" 2>"out/$1.log")
    pc=$(sed -nE 's/.*halted at PC=([0-9A-F]{4}).*/0000\1/p' "out/$1.log" | tr 'A-F' 'a-f')
    if [ "$pc" = 0000001c ]; then
        grep -v '^$' <<<"$out" | tail -1 | tr -d '\r'
    else
        "$LLVM_Z80/bin/llvm-nm" -n "out/$1.elf" | awk -v pc="$pc" '$2 ~ /^[Tt]$/ && $1 <= pc { name = $3 } END { sub(/^_*blood_/, "", name); print name }'
    fi
}

check z80basic "returned 86" "$(simulate z80basic)"
check z80heap "returned 171" "$(simulate z80heap)"
check z80sizes "returned 54" "$(simulate z80sizes)"
check z80ovf "trap 1" "$(simulate z80ovf)"
check z80bnd "trap 4" "$(simulate z80bnd)"
check "z80input i3" "40" "$(serial z80input i3)"
check "z80input i4" "trap_bounds_check" "$(serial z80input i4)"
check "z80input a5" "255" "$(serial z80input a5)"
check "z80input a6" "trap_integer_overflow" "$(serial z80input a6)"
exit "$failed"
