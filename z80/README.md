# Blood on the Z80

This branch adds a Z80 target to [Blood](https://github.com/anomalyco/blood). `blood build --target z80` turns a Blood program into a ROM that runs without an operating system. It is an experiment, and so far it has only run in emulators.

## Run the ROMs

The finished ROMs are in [`roms`](roms), so you can try them without building the compiler. `mandel.bin`, `bloodos.bin`, and `vault.bin` run in my [RetroShield emulator](https://github.com/ajokela/retro-z80-emulator), which needs Rust:

```sh
git clone https://github.com/ajokela/retro-z80-emulator
cd retro-z80-emulator
cargo build --release

curl -LO https://github.com/ajokela/blood-z80/raw/z80-backend/z80/roms/mandel.bin
curl -LO https://github.com/ajokela/blood-z80/raw/z80-backend/z80/roms/bloodos.bin
./target/release/retroshield mandel.bin
./target/release/retroshield_tui bloodos.bin
```

`bloodos.bin` and `vault.bin` wait for you to type, so run them in `retroshield_tui`. In BloodOS, `help` lists the commands. F12 quits the emulator (Fn+F12 on most Mac keyboards). Ctrl+C goes to the Z80.

## Build it

You need about 6 GB of free disk space and one of these:

- a Mac with Apple silicon, macOS 15 or newer, and the Xcode Command Line Tools
- a Linux machine as new as Ubuntu 22.04, with Clang 16 or newer

Blood is written in Blood, so you also need a stock Blood compiler to build this one. Version 0.0.22 is the one I used:

```sh
git clone https://github.com/ajokela/blood-z80
cd blood-z80
sh tools/install/install.sh --version 0.0.22 --no-default
z80/build.sh
```

`build.sh` downloads [`llvm-z80`](https://github.com/llvm-z80/llvm-z80), builds the compiler as `target/blood-z80`, builds Blood's standard library for it, builds the ROMs into `z80/out`, and compares them with the ones in `z80/roms`. I have only run it on a Mac, where the whole build takes 3 to 5 minutes on an M3 Max. Run it again after you change the compiler, or run `z80/build.sh roms` if you only changed a program.

`z80/run-tests.sh` runs the test programs and checks their results. It needs `ucsim_z80`, which comes with [SDCC](https://sdcc.sourceforge.net/) (Debian and Ubuntu have it in a separate package, `sdcc-ucsim`), and `retroshield` from the emulator above on your `PATH`.

## Compile your own program

Run these commands in this folder, after `build.sh`. Start with a copy of `mandel`; this one is called `hello`:

```sh
cp -R mandel hello
sed -i.bak 's/mandel/hello/g' hello/package.blood hello/main.blood
sed -i.bak 's/"mandel", /"mandel", "hello", /' workspace.blood
```

Every package needs its own name, so the `sed` lines change it in `package.blood`, in the `namespace` at the top of `main.blood`, and in the list of packages. Then edit `hello/main.blood`, and build it:

```sh
export BLOOD_STD_STORE=$PWD/../target/std-store-z80
export BLOOD_CC=$PWD/../target/llvm-z80/bin/clang

../target/blood-z80 load .
../target/blood-z80 build hello.main --target z80 --opt z -o out/hello.elf
../target/llvm-z80/bin/llvm-objcopy -O binary out/hello.elf out/hello.bin
```

## What is in this folder

| Folder | What it is |
| --- | --- |
| `retroshield` | Serial port and SD card services for my RetroShield firmware and emulator |
| `mandel` | Mandelbrot set in Q8.8 fixed-point math |
| `bloodos` | Interactive shell with an expression evaluator, a memory viewer, and SD card files |
| `vault` | Text adventure that saves your game to the SD card |
| `z80sdk` | Console services that print through I/O port 0x01 |
| `life`, `sieve`, `calc`, `mandelbrot` | Programs that use `z80sdk` |
| `tests` | Small test programs |
| `roms` | Finished ROMs |

The programs that use `z80sdk` print nothing in `retroshield`, because port 0x01 belongs to a different serial chip there. They need an emulator that shows what a program writes to port 0x01.

## Limits

- `--opt 0` and `--dev` do not compile yet. Use `--opt 2`, `--opt s`, or `--opt z`.
- `f64` math does not link, because `llvm-z80`'s runtime library only has routines for 32-bit floats. `f32` works.
- Heap collections are large. A small program that uses `Vec` and heap `str` comes to about 35 KiB, one that sorts a `Vec` to about 47 KiB, and one with a single `Map` does not fit in 64 KiB. Freed memory is not reused.
- `sort_by_key` does not compile, because its tables are larger than 32 KiB. `sort` works.
- The ROMs expect 64 KiB of RAM starting at 0x0000. A board with less needs its own linker script, stack address, and heap limit.
- The port is based on Blood's `dev` branch from December 24, 2026 (`7d69c19`). Blood is pre-alpha and changes every day.

## The changes to the compiler

```sh
git diff 7d69c19 -- compiler
```

The new runtime is [`compiler/llvm/runtime/z80.blood`](../compiler/llvm/runtime/z80.blood). The rest is changes to existing code, mostly in places that assumed 32-bit or 64-bit pointers.

I ran the compiler tests that Blood's CI script picks for these changes, about 1,600 of them. Six fail on my Mac, and the same six fail without the changes.

Everything here has the same MIT license as Blood.
