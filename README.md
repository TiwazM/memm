# MEMM - the MEGA65 Extended Memory Manager

On a core with 512 KB of chip RAM the MEGA65 has 128 KB at `$60000-$7FFFF`
that the ROM, BASIC 65 and Hyppo know nothing about. MEMM puts it to use
the way DOS used its high memory: at start-up a loader fills it with
**modules**, helper code that stays there, and any program can then find a
module by name and call it.

```
MEMM 1.1 - MEGA65 EXTENDED MEMORY MANAGER
HELLO.MEM LOADED HIGH AT $60100, 95 BYTES
FTPD.MEM LOADED HIGH AT $60200, 55296 BYTES
128K EXTENDED MEMORY: 2 MODULES, 73K FREE
```

**It needs a core that has the RAM**: the M65-MCP core,
[TiwazM/m65-mcp](https://github.com/TiwazM/m65-mcp), release v1.2 or
later, for the MEGA65 R6 (see "The core" below). On any other MEGA65 the
loader says so and goes on, and a program that asks for a module is told
there is none.

## What runs on it

| | |
|---|---|
| **FTPD** | The SD card's files for an FTP client and for a browser: listing, fetching, and with `RUN"FTPW"` storing and deleting, a page with upload and download in the browser. [FTPD.md](FTPD.md) |
| **HELLO** | A first module with four entries and a byte of memory of its own, and the program that calls it: what to start from. |
| **MEMTEST** | Not a module but a program: a test of the 128 KB themselves (see "MEMTEST" below). |

The M65-MCP's own module, `MCPLIB` (its SDK's library in extended
memory), is with the coprocessor in the core's repository.

**Where it stands (2026-12-01):** all of it works in Xemu, and its test
passes there. On a MEGA65 it has run on one R6. The first core
(pre-release
[v1-512k](https://github.com/TiwazM/m65-mcp/releases/tag/v1-512k)) was
loaded over JTAG and then flashed into a slot: from the slot `MEMTEST`
for 73 passes without an error (31 before, over JTAG), then what
`test.py` checks, step by step (the start-up, both examples, a reset,
the memory test from the disk, and its twin with the faults, which it
named). The core of release
[v1.2](https://github.com/TiwazM/m65-mcp/releases/tag/v1.2), the same
with the newer 720p, passed those steps loaded over JTAG. That release
has the core file and a first disk. `FTPD` is newer than that release;
it runs in Xemu and on an R6 ([FTPD.md](FTPD.md)).

## What is here

| | |
|---|---|
| `memm.bas` | `MEMM.SYS`, the loader, in BASIC 65 |
| `autoboot.bas` | `AUTOBOOT.C65`, which the MEGA65 runs at start-up: it runs `MEMM.SYS` |
| `config.sys` | `CONFIG.SYS`, the modules to load: a line `DEVICEHIGH=NAME` each |
| `autoexec.bas` | `AUTOEXEC.BAT`, a BASIC program the loader runs when it is done, if the disk has one |
| `reload.bas` | `RELOAD`, which loads the modules anew: for whoever is writing one |
| `memm.inc` | for a program (find a module, call it) and for a module (its header) |
| [`ABI.md`](ABI.md) | what a module and a program can rely on: the layouts, a call, versions, interrupts |
| `modules/hello.asm` | `HELLO.MEM`, a first module: four entries |
| `modules/ftpd.asm`, `modules/ftpdw.asm`, `modules/ftpdc.asm`, `modules/ftpdh.asm`, `modules/ftpdweb.asm` | `FTPD.MEM`, an FTP server for the SD card's files ([FTPD.md](FTPD.md)); the second file is its writing side, the third its settings and the login, the fourth its web side, the fifth what its web pages are made of |
| `examples/hello.asm` | a program that calls `HELLO` |
| `examples/ftp.asm` | `FTP` and `FTPW`, the programs that start the FTP server |
| `memtest.asm` | `MEMTEST`, a test of the extended memory itself (see "MEMTEST" below) |
| `tools/mkd81.py` | makes the disk image |
| `memm.d81` | the disk, as `build.sh` made it last |
| `build.sh`, `test.py` | build everything into `out/`; try it in Xemu |
| `prebuilt/` | the four BASIC 65 programs as the build made them last, for a build without a tokeniser |
| `ftptest.py`, `tools/ftpnet/` | the FTP server's test: Xemu, and a Linux in a container at the other end of its network cable |
| `tools/fatcheck.py` | checks the FAT32 file system of an SD card image, for that test |

## Trying it

The disk is here, built: [`memm.d81`](memm.d81). Copy it to the SD card
of a MEGA65 with the 512 KB core, `MOUNT "MEMM.D81"`, and type `BOOT`. It
loads the modules and stops at `READY.`; then `RUN"HELLO"`, `RUN"FTP"`
(or `RUN"FTPW"`, see [FTPD.md](FTPD.md)), `RUN"MEMTEST"`. Nothing else is
needed to use it.

To build it yourself:

```
zsh build.sh                    # out/memm.d81 and the files in it, and memm.d81 here
```

That needs [ACME](https://sourceforge.net/projects/acme-crossass/) 0.97
or later and Python 3. The four BASIC 65 programs are tokenised by
`m65rs`, the command line tool of MEGA65 Studio
([TiwazM/mega65-jtag-rs](https://github.com/TiwazM/mega65-jtag-rs)), if
it is there; if not, the ones in `prebuilt/` are taken, which are right
as long as no `.bas` file was changed.

In Xemu (see "The core" below) it runs with `xmega65 -ram512 -8
memm.d81`. `python3 -I test.py` does that by itself and compares the screens,
with the extended memory and without: 21 checks. It needs that Xemu
and `m65rs`, which types and reads the screen (in Xemu through its serial
monitor, on a MEGA65 through the USB JTAG adapter).

## The memory

```
$60000  the header, one page
          +0   "MEMM"
          +4   the version: 1
          +5   the number of modules
          +6   the first free page (2 bytes), counted from $60000
          +16  the directory, 15 entries of 16 bytes:
                 +0   the name, 8 characters, padded with spaces
                 +8   its first page (2 bytes), counted from $60000
                 +10  its length in bytes (2 bytes)
                 +12  its version
                 +13  the number of its entries
$60100  the modules, each from a page boundary
$7FFFF  the end
```

Nothing is ever unloaded: the loader fills the memory from the bottom,
once. A reset keeps it, and the loader then loads nothing again, if what
is resident is whole: it goes through the directory and every module's
first bytes, and loads anew if they do not fit. `RUN"RELOAD"` loads anew
on purpose. [ABI.md](ABI.md) has all of this exactly.

## A module

A module is assembled to run at `$4000`, and its code is at most 16 KB,
because that is where it shows while it is called: the caller maps it to
`$4000-$7FFF` for the call. It starts with sixteen bytes (`+memm_module` in `memm.inc`
writes them) and then its jump table, three bytes an entry:

```
* = MEMM_WINDOW
        +memm_module "HELLO   ", 1, 3, hello_end    ; name, version, entries, its end
        jmp e_version           ; entry 0
        jmp e_add               ; entry 1
        jmp e_text              ; entry 2
```

(`+memm_module_data` instead, with one more address, for a module whose
own memory the loader is to fill with 0: `modules/hello.asm` has it.)

On the disk it is an ordinary PRG file (its load address, `$4000`, is not
used). The length in its header may be more than the file has: what is
beyond the file is the module's own memory, which the loader reserves and
does not clear. `FTPD` has its buffers there. That memory may reach beyond
the 16 KB: the rest never shows at `$4000`, but the module can find its
own place in MEMM's directory, map more of itself while it runs, and have
the DMA copy to and from what it does not map, as `FTPD` does.

What a module can count on, and what not:

- A, X and Y come from the caller and go back to it, with the flags.
- Interrupts are off for the whole call.
- The first 16 KB of memory (`$0000-$3FFF`) and everything from `$8000` up
  is the caller's: the KERNAL at `$E000`, the I/O at `$D000`, the caller's
  own program if it is below `$4000`. An address the caller hands over
  must be outside `$4000-$7FFF`.
- Printing through the KERNAL (`$FFD2`) works from a module with ROM
  920413, scrolling included. No other KERNAL call has been tried from
  one; disk access in particular changes the memory map itself.
- Hyppo's calls (the trap at `$D640`) work from a module, those for the SD
  card's files among them. Hyppo reads the lower 32 KB as they are mapped
  when it is called, so the page it wants for a directory entry can be one
  of the module's own.
- A module may set its own base page (`TAB`), if it gives the KERNAL its
  page 0 back for every call and before it returns.
- A module cannot call another module.

A module's version counts up, and a later version keeps the entries of
the earlier ones where they are: then a program made for the one works
with the other. [ABI.md](ABI.md) has the rules, and what the interface
does not offer (interrupts during a call, a module calling a module) and
why.

## A program

```
        !source "memm.inc"
        ...
        ldx #<name              ; "HELLO   ": 8 characters, padded
        ldy #>name
        jsr memm_find           ; carry set: A = 1 no manager, 2 no such module
        bcs none
        lda #3
        sta memm_reg_x          ; what the module gets in X
        lda #4
        sta memm_reg_y
        lda #1                  ; its entry 1
        jsr memm_call           ; (carry set: the module has no such entry)
        lda memm_reg_a          ; what it returned in A
        ...
        +memm_library           ; the two routines and their variables: once, below $4000
```

`memm_find` and `memm_call` assume the memory map a program started from
BASIC 65 runs under (`RUN`, or `SYS` with the default `BANK`), and put it
back when they are done. The code that calls them, and `+memm_library`
itself, must be below `$4000`: whatever the program has at `$4000-$7FFF`
is out of sight during a call.

## MEMTEST

`RUN"MEMTEST"` tests the 128 KB themselves: the first thing to run on a
new core, before anything is trusted to that memory.

```
MEMTEST 1.0 - THE 128K OF EXTENDED MEMORY, $60000-$7FFFF
PASS 1
  PATTERNS $00 $FF $55 $AA    OK
  OWN ADDRESS                 OK
  RANDOM DATA                 OK
  MARCH                       OK
  DMA FILL                    OK
  DMA COPY                    OK
  THROUGH THE MAP             OK
  THE LOWER 384K UNCHANGED    OK
  THE VIC-IV SHOWS FROM IT    OK
PASSES 7, ERRORS 0 - ANY KEY STOPS
```

It goes on, pass after pass, until a key is pressed, with other random
numbers in every pass, so it can be left running while the FPGA gets
warm. A pass takes about four seconds on an R6 (five in Xemu). The first
is printed in full, a later one only if it found something.

It writes all of the memory. If MEMM is resident it asks first; when it
stops the memory is empty, and `BOOT` loads the modules again. On a core
with 384 KB it says `NO EXTENDED MEMORY: THIS CORE HAS 384K.` and ends.

| | what it does | what it finds |
|---|---|---|
| `PATTERNS` | every byte written with `$00`, `$FF`, `$55`, `$AA` and read | a bit that does not hold a 0 or a 1 |
| `OWN ADDRESS` | every byte holds a number made of its own address, then the opposite | two addresses that are one byte, or an address that is none: the decoding of the 32 new block RAMs |
| `RANDOM DATA` | 128 KB of random numbers, written and then read, twice | the same at any distance, and whatever depends on the data |
| `MARCH` | a March C-: up through the memory and down, every byte read and at once written with the opposite | a write that changes another byte; a read right after a write |
| `DMA FILL` | the DMA fills it, the CPU reads it | the DMA's way to this memory |
| `DMA COPY` | the DMA copies the ROM (`$20000-$3FFFF`) into it, then its lower half to its upper half; the CPU compares | the same both ways, with data that is not a pattern |
| `THROUGH THE MAP` | written by its address and read through a `MAP` window at `$6000`, then the other way round | the way MEMM's modules are called |
| `THE LOWER 384K UNCHANGED` | `$00200-$5FFFF` summed before the tests and after | a write to the extended memory that lands below it |
| `THE VIC-IV SHOWS FROM IT` | a sprite over a screen in four places of the memory, once all filled squares, once all spaces: it must collide with the first only | the VIC-IV's own way to the memory (its `chipram_size`) |

The VIC-IV's check is in the first pass only, because it shows: the
screen is squares and spaces for a second. It first tries itself on a
screen in the lower memory, and says `NOT TESTED: THE CHECK DOES NOT WORK
HERE` if that fails.

An error names its place, and the first four of each check are shown:

```
  RANDOM DATA                 2 ERRORS
    $6A123 WROTE $58 READ $59
    $6A123 WROTE $F1 READ $F0
  4K BLOCKS WITH ERRORS, FROM $60000: ..........X.....................
```

The last line has a character for each 4 KB, which is one block RAM of
the FPGA. As a rule, errors that stay in the same blocks point at the
build, and errors anywhere, in other places every pass, at timing.

It runs at 40 MHz and with interrupts off while it tests. It does not
test the lower 384 KB, and not whether the memory keeps its contents
over a reset (MEMM's `ALREADY RESIDENT.` after one shows that).

`build.sh` builds a second one, `out/memtest-fault.prg` (`-DFAULT=1`),
that damages what it tests: a bit at `$6A123`, a byte at `$7FFFF`, and a
write to `$41234`. `test.py` runs both: the one must find nothing, the
other exactly that.

## The core

The M65-MCP's core ([TiwazM/m65-mcp](https://github.com/TiwazM/m65-mcp),
a MEGA65 core with a floating-point and vector coprocessor) has the RAM
since release v1.2: its chip RAM is built at 512 KB instead of 384 KB.
What follows is about that repository. The MEGA65's CPU decodes
`$00000-$7FFFF` as chip RAM as it is, so the change is three numbers: the
size `mempacker` is given in the Makefile, and `chipram_size` in
`gs4510.vhdl` and `viciv.vhdl`. The 384 KB take 96 of the FPGA's block
RAMs, the 512 KB take 128.

- **The R6** (and by its FPGA the R3, R4 and R5) has the room: the build
  uses 186.5 of 365 block-RAM tiles and meets timing, the CPU's clock
  with 0.18 ns to spare in release v1.2's build (1.1 ns in the one
  before it). The release has the core file; to build it there,
  `NO_FLASHMENU=0 zsh m65build/run-build.sh`.
- **The R2 and the Nexys4 DDR** have not: their FPGA has 135 tiles, and
  the core with 384 KB uses 130.5 of them. The Makefile builds the 512 KB
  for every board, so those two do not build from this source.
- **Xemu** has 384 KB as well; the `mcp` branch of TiwazM/xemu_ai_agent
  has an option for the rest, `-ram512`: for the CPU and the DMA, and its
  VIC-IV shows a text screen from there (MEMTEST's check). A character
  set above `$60000` it does not take from there. For `FTPD`'s test its
  Ethernet also works on macOS, over a TCP connection (`-ethertap
  tcp:HOST:PORT`); that addition is not on GitHub yet, so `ftptest.py`
  does not run with the Xemu that is.

Nothing in the system uses the new part: the ROM and BASIC 65 know
384 KB, and on a core without it a write there is dropped. From BASIC 65:

```
POKE $60000,170:POKE $7FFFF,85:PRINT PEEK($60000);PEEK($7FFFF)
```

prints 170 and 85 where the RAM is.

## Limits

- **The freezer knows nothing of this memory.** What a freeze saves is
  Hyppo's list, unchanged: 384 KB of chip RAM and the registers. The
  extended 128 KB are not in it, and the SD card's freeze slots (512 KB
  each) have no room for them. What follows from that:
  - *A program frozen and resumed while the machine stays on* should find
    its modules as they were: the freezer does not write to the extended
    memory. This has not been tried.
  - *A program resumed from a slot after the machine was off* finds no
    manager, or, if another disk's MEMM has run since, other modules at
    other places. So a program calls `memm_find` whenever it starts and
    after every freeze, and does not keep what it once found.
  - *A freeze during a call of a module* saves the map with the module's
    window in it, but not the module. Resumed after the machine was off,
    that program is lost. A module that runs for long, like FTPD, should
    not be frozen at all: what it has in the extended memory (its
    connections, a file on its way) is in no slot.
  - *The freezer's own tools* (its monitor, its memory views) show the
    384 KB they know.
  - Mounting a disk image with the freezer while modules are resident
    has not been tried; nothing of MEMM depends on which disk is mounted
    once the modules are loaded.
- **Only this core has it.** That is why `memm_find` exists: a program
  that wants to run everywhere carries a fallback.
- **On a MEGA65 it has run on one R6**, the core loaded over JTAG and,
  the first of the two builds, from a flash slot, the disk mounted with
  `MOUNT`. MEMM 1.0 on two evenings (2026-11-30 and 2026-12-01); MEMM 1.1
  on 2026-12-02: the modules loaded, a module's own memory cleared and
  kept over a reset (`ALREADY RESIDENT.`), `RELOAD`, and three kinds of
  damage to what was resident found after a reset and loaded anew.
  Not tried: a core without the extended memory on a real machine (Xemu
  only), a mount by the freezer, PAL, and a run of hours.

## Licence

MIT: see [LICENSE](LICENSE).
