#include <stdio.h>
#include <math.h>

#define FS		93750

int main(void) {
	int i;
	printf("#include \"types.h\"\nu32 gDeltaTable[] = {\n");
	for (i = 0; i < 256; i++) {
		if (!(i & 3)) printf("\t");
		printf("0x%06x,%c",
			(int)((1 << 22) * 440.0 * pow(2.0, (i - 2 * 69) / 24.0) / FS),
			(i & 3) == 3 ? '\n' : ' ');
	}
	printf("};\n");
	return 0;
}
