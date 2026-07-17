.SUFFIXES: .asm

MPU = 6800
AS = as$(MPU)
CC = chibicc
LD = ld$(MPU)
ASFLAGS = 
CFLAGS = -DINT2 -O -S
LDFLAGS = -b -C0x100 -m a.map
LIBS = /opt/chibicc/lib/clibs.a /opt/chibicc/lib/libc.a

OBJS = crt0-chibi.o main.o base.o file.o midi.o snd.o delta.o tone.o

all: a.bin

a.bin: ram $(OBJS)
	$(LD) $(LDFLAGS) -o $@ $(OBJS) $(LIBS)
	f9dasm -$(MPU) a.bin > a.lst
	./ram $@
	./mkadr.pl nm6800 > a.adr

ram: ram.c
	cc $< -o $@

tone.c: cnvtone.c
	cc cnvtone.c -o cnvtone
	./cnvtone > $@

delta.c: mkdelta.c
	cc $< -o mkdelta
	./mkdelta > $@

.asm.o:
	$(AS) $(ASFLAGS) -l$(<:.asm=.lst) -o $@ $(<:.c=.s)

.c.o:
	$(CC) $(CFLAGS) $<
	$(AS) $(ASFLAGS) -l$(<:.c=.lst) -o $@ $(<:.c=.s)

clean:
	rm -f *.{lst,o,s} a.{adr,bin,map,out}
	rm -f mkdelta delta.c cnvtone tone.c ram

