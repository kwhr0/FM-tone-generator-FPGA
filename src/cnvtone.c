#include <stdio.h>

int main(void) {
	FILE *fi = fopen("cnv/tone1.bin", "rb");
	if (!fi) return 1;
	printf("unsigned char gToneSet[] = {\n");
	int i, c;
	for (i = 0; (c = fgetc(fi)) != EOF; i++) {
		if (!(i & 7)) printf("\t");
		printf("0x%02x,%c", c, (i & 7) == 7 ? '\n' : ' ');
	}
	fclose(fi);
	printf("};\n");
	return 0;
}
