# CamelForth for the LH5801 -- build and test on ucsim_lh5801
# The sibling repositories of the PC1500 workspace (override on the command line)
TOP   := $(abspath ../..)
AS    = $(TOP)/sdcc-pc1500/sdcc/bin/sdaslh5801
LD    = $(TOP)/sdcc-pc1500/sdcc/bin/sdld
SIM   ?= $(TOP)/ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801

SRCS  := camel58.asm camel58i.asm camel58d.asm camel58h.asm

all: camel58.ihx camel58c.ihx

%.ihx: %.rel
	$(LD) -n -i $@ $< >/dev/null

camel58.rel: $(SRCS)
	$(AS) -plosgff camel58.asm

camel58c.rel: camel58c.asm $(SRCS)
	$(AS) -plosgff camel58c.asm

camel58pc.rel: camel58pc.asm camel58p.asm $(SRCS)
	$(AS) -plosgff camel58pc.asm

camel58pt.rel: camel58pt.asm camel58pc.asm camel58p.asm tests/pcstub.asm $(SRCS)
	$(AS) -plosgff camel58pt.asm

camel58px.rel: camel58px.asm camel58pc.asm camel58p.asm $(SRCS)
	$(AS) -plosgff camel58px.asm

camel58pxt.rel: camel58pxt.asm camel58px.asm camel58pc.asm camel58p.asm tests/pcstub.asm tests/autoload.asm $(SRCS)
	$(AS) -plosgff camel58pxt.asm

camel58pxb.rel: camel58pxb.asm camel58px.asm camel58pc.asm camel58p.asm tests/pcstub.asm $(SRCS)
	$(AS) -plosgff camel58pxb.asm

cameltst58.rel: cameltst58.asm cameltsw.asm $(SRCS)
	$(AS) -plosgff cameltst58.asm

# run IN=file.fth  -- feed a Forth script through simif, print the output
IN ?= /dev/null
run: camel58.ihx
	@./tools/runforth.sh $(SIM) camel58.ihx $(IN)

# pc1500 -- PC-1500 image (keyboard + LCD via the ROM) as .ihx and raw .bin
pc1500: camel58pc.ihx
	@python3 tools/ihx2bin.py camel58pc.ihx camel58pc.bin

# pc1500x -- PC-1500 image for a large RAM (Sail --xram): load at 0000H,
# CALL &0; COLD interprets the source text at 8000H.  camel58pxb is the
# same kernel on the fake ROM (simif at A000H): forth5801/forthsh compiles on
# it with ucsim to build a ready image for camel58px.
pc1500x: camel58px.bin camel58pxb.ihx

camel58px.bin: camel58px.ihx
	@python3 tools/ihx2bin.py camel58px.ihx camel58px.bin

# sail -- run the PC-1500 image on the real ROM in the Sail PC-1500 emulator
# (sail5801), with a CE-155 module whose RAM holds camel58pc.bin from the
# start.  Then: ON (F12), DEL, and type  CALL &3800  in BASIC.
SAILEMU := $(TOP)/sail5801
sail: pc1500
	$(MAKE) -C $(SAILEMU) run CE155=1 LOAD=0x3800,$(abspath camel58pc.bin)

# manual -- the PDF manual, from the pages of doc/
manual:
	@python3 tools/mkmanual.py doc/manual/camel58-manual.pdf

# console -- interactive session in this terminal (leave with BYE)
console: camel58c.ihx
	@./tools/console.sh $(SIM) camel58c.ihx

size: camel58.ihx
	@python3 -c 'import sys; print(sum(int(l[1:3],16) for l in open(sys.argv[1]) if l.startswith(":")) - 2, "bytes (without reset vector)")' camel58.ihx

# test: full regression (~10 min, ucsim is slow); quick: smoke + sanity + pc1500
test: camel58.ihx cameltst58.ihx camel58pt.ihx camel58pxt.ihx pc1500 camel58px.bin
	@./tools/runtests.sh $(SIM)

quick: camel58.ihx cameltst58.ihx camel58pt.ihx camel58pxt.ihx
	@QUICK=1 ./tools/runtests.sh $(SIM)

# sailtest -- tests/sail on the real PC-1500 ROM in the Sail emulator (about 6 min)
sailtest: pc1500 pc1500x
	@./tools/sailtest.py

# nanotest -- the same cases on the Tang Nano 20K (kvm1500d.py must run, bitstream with camel58px.bin)
nanotest:
	@./tools/sailtest.py --nano

clean:
	rm -rf doc/manual/camel58-manual.pdf doc/manual/camel58-manual.tex.d *.rel *.lst *.sym *.ihx *.bin *.map *.hlr *.rst tests/out

.PHONY: all manual run console pc1500 pc1500x sail sailtest nanotest size test quick clean
