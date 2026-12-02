# MEMM's interface for modules and programs

What a module and a program can rely on, and what MEMM relies on in
turn. This is **interface version 1**. MEMM is a loader and a calling
convention, and is meant to stay that: nothing here runs by itself, hooks
an interrupt or manages anything after the modules are loaded.

**What "stable" means here.** Nothing described below moves or changes
its meaning as long as the layout version is 1. What is added later goes
into bytes that are 0 today, so that a module or program made for an
earlier MEMM still works with a later one, and the other way round as far
as it does not need the addition. A change that breaks this gets layout
version 2, and a program made for version 1 then says "no manager"
instead of misreading it.

## The resident memory

`$60000-$7FFFF`, 512 pages of 256 bytes. The loader fills it from the
bottom, once; nothing is unloaded or moved.

```
$60000  the header, one page
  +0    "MEMM"
  +4    the layout version: 1
  +5    the number of modules, 0 to 15
  +6    the first free page, counted from $60000 (2 bytes, low first)
  +8    which loader made it: 0 MEMM.SYS 1.0, 1 MEMM.SYS 1.1
  +9    0 (seven bytes, for later)
  +16   the directory: an entry of 16 bytes for each module
          +0   its name: 8 characters, padded with spaces
          +8   its first page, counted from $60000 (2 bytes)
          +10  its length in bytes, its own memory included (2 bytes)
          +12  its version
          +13  the number of its entries
          +14  0 (two bytes, for later)
$60100  the modules, each from a page boundary, in the order of CONFIG.SYS
```

## A module

A file with the load address `$4000` (not used) and then:

```
+0    "MX"
+2    its length in bytes, its own memory after the code included (2 bytes)
+4    its version
+5    the number of its entries, 1 to 85
+6    its name: 8 characters, padded with spaces
+14   where its own memory starts that the loader is to fill with 0,
      counted from the module's start (2 bytes); 0: nothing is filled
+16   the entries: a JMP for each, three bytes
```

`+memm_module` and `+memm_module_data` in `memm.inc` write the first
sixteen bytes.

- **It is assembled for `$4000`**, and that is where it shows when it is
  called. Its place in the extended memory is the loader's choice and
  differs from disk to disk: a module that needs its real address (for
  the DMA, for a map of its own) looks itself up in the directory.
- **Its length may be more than the file has.** What is beyond the file
  is the module's own memory. The loader reserves it. Up to 64 KB in all;
  the first 16 KB show at `$4000`, the rest the module reaches by a map of
  its own or by the DMA.
- **Its own memory is filled with 0 if the header says from where**
  (`+14`), each time the module is loaded. That is done by MEMM.SYS 1.1
  and later; 1.0 ignores the field. Without it the memory is as the
  loader found it: after switching on that is whatever the RAM holds,
  after a `RELOAD` what the module left there before.

## A call

`memm_find` and `memm_call` (`+memm_library` in `memm.inc`) do this; a
program that does it by itself has to do the same.

| | when the entry is entered | when it returns |
|---|---|---|
| A, X, Y | the caller's `memm_reg_a`, `memm_reg_x`, `memm_reg_y` | go back to the caller, with the flags |
| Z | 0 | 0 |
| B (the base page) | the caller's, 0 from BASIC 65 | as it was |
| the stack | the caller's | as it was |
| interrupts | off | off |
| `$4000-$7FFF` | the module's first 16 KB | |
| the rest of the map | the caller's: its memory below `$4000`, the KERNAL at `$E000`, the I/O at `$D000` | as it was |

A module may, if it puts things back before it returns and around every
call of someone else's code:

- set a base page of its own (`TAB`);
- map more of itself above `$8000`;
- call Hyppo (the trap at `$D640`), which reads the lower 32 KB as they
  are mapped then;
- print through the KERNAL at `$FFD2` (works with ROM 920413; no other
  KERNAL call has been tried from a module).

A module may not:

- turn interrupts on (see "Interrupts" below);
- count on any memory but its own, or on an address the caller did not
  hand over; an address handed over must be outside `$4000-$7FFF`;
- call another module (see "A module calling a module" below).

## Versions

- **The layout version** (`+4` of the header) is 1. `memm_find` reports
  "no manager" for any other.
- **The loader's number** (`+8`) says which additions the resident memory
  was made with. Nothing has to read it; a program or tool that wants to
  know whether a module's memory was cleared can.
- **A module's version** is one byte and its author's to count. The rule
  that makes it useful: **a later version keeps every entry of the
  earlier ones, at its number and with its meaning, and puts new ones
  after them.** A module that cannot keep that takes another name.
- **A program** asks for what it needs: after `memm_find`,
  `memm_version` and `memm_entries` have the module's version and how
  many entries it has, from the directory. `memm_call` does not call an
  entry the module does not have: it returns with the carry set. So a
  program made for version 2 of a module still runs with version 1, as
  far as it can do without the new entries. `examples/hello.asm` does
  that with entry 3.
- **Entry 0** of the modules here returns the module's version in A. That
  is a habit, not a rule.

## After a reset

A reset keeps the extended memory, and the loader then loads nothing
again: `ALREADY RESIDENT.` It does not take the four letters for it. It
goes through the directory, and what is resident counts only if

- the number of modules and the first free page are possible numbers,
- every module starts where the one before it ends,
- every module starts with `MX`, and has the name and the length its
  directory entry says,
- and the first free page is where the last module ends.

If not: `WHAT IS RESIDENT IS DAMAGED: LOADING IT ANEW.`

What this does not find is a changed byte inside a module. There is no
checksum, for two reasons: a module may keep variables in its code (FTPD
does), and adding up 50 KB takes BASIC 65 many seconds at every start.

## Loading anew

`RUN"RELOAD"` loads the modules from `CONFIG.SYS` again, as after
switching on: for whoever is writing a module and has a new one on the
disk. It can be run whenever no module is running, because nothing of
MEMM is active between calls. A program that has called `memm_find`
before must call it again afterwards.

The same by hand: `POKE $60000,0` and then `BOOT`. `MEMTEST` also leaves
the memory empty.

## Interrupts

A module is called with interrupts off, and they stay off until it
returns. The reason is the memory map: the 4510 does not save the map
when an interrupt comes, and it cannot be read back. A handler that needs
its own map (the KERNAL's sees its ROM and its variables that way) can
only put back the one it knows, which is the calling program's, and the
module would go on without its window. MEMM does not try to change that.

What that means for a call that takes long:

- **The KERNAL's clock stands still** (`TI`, `TI$`); the real-time clock
  does not.
- **Keys are not taken into the KERNAL's buffer.** The keyboard's own
  queue at `$D610` still fills, and a module can read it there, as FTPD
  does.
- **What a program drives by interrupts stops**: music, raster effects,
  a moving cursor. The CIAs' timers go on counting; an interrupt that
  falls due is taken once, when the call is over.
- **RESTORE is not held back by this.** Its interrupt is not one that can
  be switched off, and the KERNAL's handler would run with the module's
  window in place. What happens then has not been tried. A module that
  runs for long should take care of it: FTPD maps a page of its own with
  the interrupt vectors while it runs, so RESTORE does nothing.
- **The freeze key** is not held back either; see "Limits" in
  [README.md](README.md).

So: a call that returns within a frame or so costs nothing anyone
notices. A module that runs for seconds or longer has the machine to
itself, should say so, and should end by a key it reads itself. Running
a module while BASIC goes on, by interrupts, is not something this
interface offers.

## A module calling a module

Not in this version. The window is the obstacle: a module is at
`$4000-$7FFF` while it runs, and the module it wants to call would have
to be there too.

What works today for code that several modules need, such as a network
stack:

- **At build time.** The shared code is a source file that each module
  takes in (`!source`), as FTPD's parts are. Every module has its own
  copy; nothing is linked when it runs.
- **Through the program.** A program can call one module, then another,
  and carry what the first returned to the second in its own memory
  below `$4000`.

What a later version could do, and what it would cost: every module
would carry the same few bytes of code at the same address, which change
the map and are still there after the change because the other module
has them too. A module would then find another one in the directory and
call it through that code. That means about 60 bytes in every module, a
rule for the stack and for modules that call back, and modules made for
version 1 could take no part. It has not been built or tried.

## Finding the memory

Whether the extended memory is there is asked of the memory itself and of
nothing else: not of the coprocessor, not of the core's name or version.

- **The loader** writes two values to two bytes at the top
  (`$7FFFE`, `$7FFFF`), each the opposite of the other's, reads them
  back, and puts back what was there.
- **A program** (`memm_find`) looks for the header at `$60000`. On a
  core without the memory it finds none and reports "no manager".
- **`MEMTEST`** writes and reads at `$60000` and at `$7FFFF`.

So MEMM runs on any core that has RAM at `$60000-$7FFFF`.
