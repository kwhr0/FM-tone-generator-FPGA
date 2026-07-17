.SUFFIXES: .cs

TONEDIR = ~/fmtone
SRCS = binary.cs base.cs cnv.cs

all: $(SRCS)
	mcs -out:cnv.exe $(SRCS)
	mono cnv.exe $(TONEDIR)/tone1.dat tone1.bin

clean:; rm -f cnv.exe tone1.bin
