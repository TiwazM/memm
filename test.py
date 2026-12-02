"""test: MEMM in Xemu, from the disk image: the start-up chain, the example
program, a reset, the memory test (and its twin that damages what it
tests, which must say so), and the same disk on a machine without the
extended memory.

    python3 -I test.py

Builds first (build.sh). The Xemu is the mcp branch of TiwazM/xemu_ai_agent
($XEMU, or ~/Documents/GitHub/xemu-mcp's): with its option -ram512 it has
the 512K, without it it is the MEGA65 as it comes. Needs m65rs (MEGA65
Studio), which types and reads the screen.
"""
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
DISK = os.path.join(HERE, "out", "memm.d81")
M65RS = os.environ.get("M65RS", "/Applications/mega65studio/m65rs")
SOCK, PIDFILE = "/tmp/memm-xemu.sock", "/tmp/memm-xemu.pid"
XEMU = os.environ.get("XEMU", os.path.expanduser("~/Documents/GitHub/xemu-mcp/build/bin/xmega65.native"))
failed = []


def m65(*args):
    return subprocess.run([M65RS, "-l", SOCK, *args], check=True, capture_output=True, text=True).stdout


def stop():
    try:
        os.kill(int(open(PIDFILE).read()), 15)
    except (OSError, ValueError):
        pass
    for f in (PIDFILE, SOCK):
        if os.path.exists(f):
            os.remove(f)


def start(*options):
    stop()
    time.sleep(0.3)
    p = subprocess.Popen([XEMU, "-headless", "-besure", "-fastboot", "-uartmon", SOCK, "-8", DISK, *options], cwd="/tmp",
                         stdout=open("/tmp/memm-xemu.log", "w"), stderr=subprocess.STDOUT, start_new_session=True)
    open(PIDFILE, "w").write(str(p.pid))
    for _ in range(60):
        time.sleep(0.5)
        try:
            m65("info")
            return
        except (subprocess.CalledProcessError, FileNotFoundError):
            pass
    sys.exit(f"{XEMU} did not answer")


def screen():
    return [l.rstrip() for l in m65("screenshot", "--plain").splitlines() if l.strip()]


def where(line, got, i):
    """where line is in got, from i on (a compiled expression: the first line it is all of); -1 nowhere"""
    for j in range(i, len(got)):
        if line.fullmatch(got[j]) if isinstance(line, re.Pattern) else line == got[j]:
            return j
    return -1


def expect(what, want, after=None):
    """the lines of want on the screen, in order, within 30 s (after: only below the last line that starts so)"""
    t0 = time.time()
    while True:
        got = screen()
        if after:
            at = [i for i, l in enumerate(got) if l.startswith(after)]
            got = got[at[-1] + 1:] if at else []
        i, missing = 0, []
        for l in want:
            j = where(l, got, i)
            if j < 0:
                missing.append(l.pattern if isinstance(l, re.Pattern) else l)
            else:
                i = j + 1
        if not missing and got and got[-1] == "READY.":
            print(f"PASS {what}")
            return
        if time.time() - t0 > 30:
            print(f"FAIL {what}: not on the screen:")
            print("\n".join("    " + l for l in missing) or "    (no READY. at the end)")
            print("  the screen:")
            print("\n".join("    " + l for l in screen()))
            failed.append(what)
            return
        time.sleep(0.5)


def run(name):
    m65("type", f'run"{name.lower()}"~M')


def wait(text, seconds=60):
    """until a line of the screen has text in it"""
    t0 = time.time()
    while time.time() - t0 < seconds:
        if any(text in l for l in screen()):
            return
        time.sleep(0.5)


def check(what, ok, detail=""):
    print(("PASS " if ok else "FAIL ") + what + ("" if ok else f": {detail}"))
    if not ok:
        failed.append(what)


def main():
    if not os.path.exists(XEMU):
        sys.exit(f"no Xemu at {XEMU}: build the mcp branch (make in targets/mega65) or set XEMU")
    subprocess.run(["zsh", os.path.join(HERE, "build.sh")], check=True, stdout=subprocess.DEVNULL)
    try:
        start("-ram512")
        expect("start-up: the modules load, then AUTOEXEC.BAT", [
            "MEMM 1.1 - MEGA65 EXTENDED MEMORY MANAGER",
            "HELLO.MEM LOADED HIGH AT $60100, 95 BYTES",
            "128K EXTENDED MEMORY: 2 MODULES, 79K FREE",
            'TRY: RUN"HELLO" AND RUN"MEMTEST"'])
        run("HELLO")
        expect("a program calls a module, whose own memory the loader cleared", [
            "MODULE HELLO, VERSION 2", "3 + 4 = 7", "HELLO FROM EXTENDED MEMORY",
            "CALLS SINCE IT WAS LOADED: 1"], after='RUN"HELLO"')
        run("HELLO")
        expect("and that memory stays: the second call counts on", ["CALLS SINCE IT WAS LOADED: 2"], after='RUN"HELLO"')
        version, entries = [int(m65("peek", hex(0x60010 + i)).split("$")[-1], 16) for i in (12, 13)]
        check("the directory has the module's version and how many entries it has", (version, entries) == (2, 4), (version, entries))
        m65("poke", "0x6001d", "0x03")          # as if the module were its version 1, with three entries
        run("HELLO")
        expect("an entry the module does not have is not called", ["HELLO FROM EXTENDED MEMORY"], after='RUN"HELLO"')
        tail = screen()[-3:]
        check("and the program goes on without it", not any("CALLS SINCE" in l for l in tail) and tail[-1] == "READY.", tail)
        m65("poke", "0x6001d", "0x04")
        m65("reset")
        time.sleep(4)
        expect("a reset finds it resident", [
            "MEMM 1.1 - MEGA65 EXTENDED MEMORY MANAGER", "ALREADY RESIDENT.",
            "128K EXTENDED MEMORY: 2 MODULES, 79K FREE"])
        run("HELLO")
        expect("and the module's memory as it was", ["CALLS SINCE IT WAS LOADED: 3"], after='RUN"HELLO"')
        run("RELOAD")
        expect("RELOAD loads the modules anew", [
            "MEMM 1.1 - MEGA65 EXTENDED MEMORY MANAGER", "HELLO.MEM LOADED HIGH AT $60100, 95 BYTES",
            "128K EXTENDED MEMORY: 2 MODULES, 79K FREE"], after='RUN"RELOAD"')
        run("HELLO")
        expect("with their own memory cleared again", ["CALLS SINCE IT WAS LOADED: 1"], after='RUN"HELLO"')
        for what, address, value in (("a name in the directory", 0x60010, 0x58), ("the number of modules", 0x60005, 0x09),
                                     ("a module's first bytes", 0x60100, 0x00), ("a length in the directory", 0x6001A, 0x10)):
            m65("poke", hex(address), hex(value))
            m65("reset")
            time.sleep(4)
            expect(f"after a reset with {what} damaged: found out, and loaded anew", [
                "MEMM 1.1 - MEGA65 EXTENDED MEMORY MANAGER", "WHAT IS RESIDENT IS DAMAGED: LOADING IT ANEW.",
                "HELLO.MEM LOADED HIGH AT $60100, 95 BYTES", "128K EXTENDED MEMORY: 2 MODULES, 79K FREE"])
        run("MEMTEST")
        wait("GO ON (Y/N)?")
        m65("type", "y")
        wait("PASSES 2, ERRORS 0")
        m65("type", " ")
        expect("the memory test: two passes and more, no errors", [
            "MEMM IS RESIDENT THERE, AND THE TEST ERASES IT. GO ON (Y/N)? Y",
            "  PATTERNS $00 $FF $55 $AA    OK", "  OWN ADDRESS                 OK",
            "  RANDOM DATA                 OK", "  MARCH                       OK",
            "  DMA FILL                    OK", "  DMA COPY                    OK",
            "  THROUGH THE MAP             OK", "  THE LOWER 384K UNCHANGED    OK",
            "  THE VIC-IV SHOWS FROM IT    OK",
            re.compile(r"STOPPED AFTER \d+ PASSES: NO ERRORS\."), "THE EXTENDED MEMORY IS CLEARED."], after='RUN"MEMTEST"')
        m65("type", "boot~M")
        expect("after it, BOOT loads the modules again", [
            "HELLO.MEM LOADED HIGH AT $60100, 95 BYTES",
            "128K EXTENDED MEMORY: 2 MODULES, 79K FREE"], after="BOOT")
        m65("prg", "-r", os.path.join(HERE, "out", "memtest-fault.prg"))
        wait("GO ON (Y/N)?")
        m65("type", "y")
        wait("PASSES 1, ERRORS 5")
        m65("type", " ")
        expect("the memory test with faults put in: it names them", [
            "  RANDOM DATA                 2 ERRORS", re.compile(r"    \$6A123 WROTE \$.. READ \$.."),
            "  MARCH                       2 ERRORS", "    $7FFFF WROTE $FF READ $3C",
            "  THE LOWER 384K UNCHANGED    NO: IT CHANGED",
            "  4K BLOCKS WITH ERRORS, FROM $60000: ..........X....................X",
            re.compile(r"STOPPED AFTER \d+ PASSES: \d+ ERRORS\.")])
        start()
        expect("384K: the loader says so and goes on", [
            "MEMM 1.1 - MEGA65 EXTENDED MEMORY MANAGER", "NO EXTENDED MEMORY: THIS CORE HAS 384K.",
            'TRY: RUN"HELLO" AND RUN"MEMTEST"'])
        run("HELLO")
        expect("384K: a program finds no manager", [
            "NO MEMM HERE: A 384K CORE, OR MEMM.SYS HAS NOT RUN"], after='RUN"HELLO"')
        run("MEMTEST")
        expect("384K: the memory test finds none", [
            "NO EXTENDED MEMORY: THIS CORE HAS 384K."], after='RUN"MEMTEST"')
        run("RELOAD")
        expect("384K: RELOAD says the same", ["NO EXTENDED MEMORY: THIS CORE HAS 384K."], after='RUN"RELOAD"')
    finally:
        stop()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
