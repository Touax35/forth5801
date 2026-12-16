# forthsh on the PC-1500 (cam5801 camel58px) in the Sail emulator
TOP     := $(abspath ../..)
CAMEL   := $(TOP)/forth5801/cam5801
SAILEMU := $(TOP)/sail5801
SIM     ?= $(TOP)/ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801
SRCS    := $(wildcard src/*.fs)

all: forthsh.img

# The kernel images, rebuilt when a cam5801 source changes
camel:
	@$(MAKE) -s -C $(CAMEL) pc1500x

# forthsh compiled on ucsim (about 1.5 min): the kernel + dictionary for
# 0000H, and the boot line for 8000H
forthsh.img: $(SRCS) tools/pc1500img.py $(CAMEL)/camel58px.bin $(CAMEL)/camel58pxb.ihx
	python3 tools/pc1500img.py $(CAMEL) $(SIM) forthsh.img forthsh.boot
forthsh.boot: forthsh.img

image: camel
	@$(MAKE) -s forthsh.img

# sail -- forthsh on the real ROM in the Sail PC-1500 emulator, with the
# extended RAM (--xram).  Then: ON (F12), DEL, and type  CALL &0  in BASIC.
sail: image
	$(MAKE) -C $(SAILEMU) run XRAM=1 LOAD="0x0000,$(abspath forthsh.img) 0x8000,$(abspath forthsh.boot)"

# test-pc1500 -- the image on ucsim with the fake ROM: keys from
# tests/pc1500.keys, LCD lines compared with tests/pc1500.expected
test-pc1500: image
	@python3 tools/pc1500run.py $(CAMEL) $(SIM) forthsh.img forthsh.boot tests/pc1500.keys > tests/pc1500.out
	@diff -u tests/pc1500.expected tests/pc1500.out && echo "PASS  pc1500 (forthsh image on fake ROM)"

clean:
	rm -f forthsh.img forthsh.boot forthsh.log tests/pc1500.out

.PHONY: all camel image sail test-pc1500 clean
