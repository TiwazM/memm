#!/bin/zsh
# Builds MEMM into out/: the loader, the modules, the programs that use
# them, the memory test, and a disk image with all of it (out/memm.d81),
# which is also kept as memm.d81 here, for whoever only wants the disk.
#   zsh build.sh
# Needs ACME 0.97 or later and Python 3. The four BASIC 65 programs
# (the loader, AUTOBOOT.C65, AUTOEXEC.BAT, RELOAD) are tokenised by m65rs (MEGA65
# Studio, github.com/TiwazM/mega65-jtag-rs) if it is there (M65RS=path/to/m65rs if it is not
# /Applications/mega65studio's), and kept in prebuilt/; without m65rs the
# ones in prebuilt/ are taken, which is right as long as no .bas file was
# changed.
set -e
here=${0:A:h}
out=$here/out
m65rs=${M65RS:-/Applications/mega65studio/m65rs}
mkdir -p $out
acme -f cbm -I $here -o $out/hello.mem $here/modules/hello.asm
acme -f cbm -I $here -o $out/hello.prg $here/examples/hello.asm
# FTPD: the pieces of its web pages first, by themselves; then the module, which learns from their
# labels where each one is; then the two put together, the pieces 48 KB behind the module's start
acme -f plain -l $out/ftpdweb.lbl -o $out/ftpdweb.bin $here/modules/ftpdweb.asm
acme -f cbm -I $here -l $out/ftpd.lbl -o $out/ftpd.code $here/modules/ftpd.asm    # (the labels: for ftptest.py)
python3 -I -c "
import sys
code, web = open(sys.argv[1], 'rb').read(), open(sys.argv[2], 'rb').read()
assert len(code) - 2 <= 0xC000, 'the module is longer than its 48 KB'
open(sys.argv[3], 'wb').write(code + bytes(2 + 0xC000 - len(code)) + web)
" $out/ftpd.code $out/ftpdweb.bin $out/ftpd.mem
acme -f cbm -I $here -o $out/ftp.prg $here/examples/ftp.asm
acme -f cbm -I $here -DWRITE=1 -o $out/ftpw.prg $here/examples/ftp.asm
acme -f cbm -I $here -o $out/memtest.prg $here/memtest.asm
acme -f cbm -I $here -DFAULT=1 -o $out/memtest-fault.prg $here/memtest.asm   # (not on the disk: for test.py)
if [[ -x $m65rs ]]; then
    $m65rs basic tokenize -o $here/prebuilt/memm.sys.prg $here/memm.bas > /dev/null
    $m65rs basic tokenize -o $here/prebuilt/autoboot.prg $here/autoboot.bas > /dev/null
    $m65rs basic tokenize -o $here/prebuilt/autoexec.prg $here/autoexec.bas > /dev/null
    $m65rs basic tokenize -o $here/prebuilt/reload.prg $here/reload.bas > /dev/null
else
    for b in memm autoboot autoexec reload; do
        if [[ $here/$b.bas -nt $here/prebuilt/${b/memm/memm.sys}.prg ]]; then
            echo "$b.bas is newer than its program in prebuilt/, and there is no m65rs to make it anew" >&2
        fi
    done
fi
python3 -I $here/tools/mkd81.py $out/memm.d81 "MEMM 1.1" \
    $here/prebuilt/autoboot.prg=AUTOBOOT.C65 $here/prebuilt/memm.sys.prg=MEMM.SYS $here/config.sys=CONFIG.SYS,S \
    $here/prebuilt/autoexec.prg=AUTOEXEC.BAT \
    $out/hello.mem=HELLO.MEM $out/ftpd.mem=FTPD.MEM \
    $out/hello.prg=HELLO $out/ftp.prg=FTP $out/ftpw.prg=FTPW $out/memtest.prg=MEMTEST $here/prebuilt/reload.prg=RELOAD
cmp -s $out/memm.d81 $here/memm.d81 || cp $out/memm.d81 $here/memm.d81
