TONE = cnv/tone1.bin
SPINIT = 50000

CCKPDIR = $(HOME)/cckp
CC = $(HOME)/Library/Developer/Xcode/DerivedData/cckp-*/Build/Products/Release/cckp
CFLAGS = -D__KLIBC__ -s $(SPINIT) -I$(CCKPDIR)/klibc/usr/include -I$(CCKPDIR)/klibc/usr/include/bits32
LDFLAGS = -L$(CCKPDIR) -lklibc

SRCS = main.c base.c file.c midi.c snd.c delta.c tone.c

all: mkmem $(SRCS)
	$(CC) $(CFLAGS) $(LDFLAGS) $(SRCS)
	./mkmem .

mkmem: mkmem.c
	cc $< -o $@

delta.c: mkdelta.c
	cc mkdelta.c -o mkdelta
	./mkdelta > $@

tone.c: $(TONE) cnvtone.c
	cc cnvtone.c -o cnvtone
	./cnvtone $< > $@

clean:
	rm -f *.{bin,lst,mem,o} a.{adr,map,srec}
	rm -f mkdelta mkmem cnvtone delta.c tone.c
