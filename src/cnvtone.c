#include <stdio.h>

int main(int argc, char *argv[]) {
	if (argc != 2) return 1;
	FILE *fi = fopen(argv[1], "rb");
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
