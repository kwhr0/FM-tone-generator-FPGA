#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define N		0x10000

typedef unsigned char u8;

u8 *text, *data;
int num_text, ofs_text, num_data, ofs_data;

void write_text(int len) {
	char s[256];
	sprintf(s, "text%d.mem", num_text++);
	FILE *fo = fopen(s, "wb");
	if (!fo) {
		fprintf(stderr, "cannot write TEXT\n");
		exit(1);
	}
	for (int i = ofs_text; i < ofs_text + len; i += 4)
		fprintf(fo, "%08x\n", text[i] | text[i + 1] << 8 | text[i + 2] << 16 | text[i + 3] << 24);
	fclose(fo);
	ofs_text += len;
}

void write_data(int len) {
	for (int b = 0; b < 4; b++) {
		char s[256];
		sprintf(s, "data%d%d.mem", num_data, b);
		FILE *fo = fopen(s, "wb");
		if (!fo) {
			fprintf(stderr, "cannot write DATA\n");
			exit(1);
		}
		for (int i = b + ofs_data; i < ofs_data + len; i += 4)
			fprintf(fo, "%02x\n", data[i]);
		fclose(fo);
	}
	ofs_data += len;
	num_data++;
}

int main(int argc, char *argv[]) {
	char *prefix = argc > 1 ? argv[1] : ".";
	char path[256];
	sprintf(path, "%s/text.bin", prefix);
	FILE *fi = fopen(path, "rb");
	if (!fi) {
		fprintf(stderr, "cannot open %s\n", path);
		return 1;
	}
	fseek(fi, 0, SEEK_END);
	int len = ftell(fi);
	if (len > N) {
		fprintf(stderr, "TEXT > 64kB\n");
		return 1;
	}
	rewind(fi);
	text = calloc(1, N);
	fread(text, 1, len, fi);
	fclose(fi);
	sprintf(path, "%s/data.bin", prefix);
	fi = fopen(path, "rb");
	if (!fi) {
		fprintf(stderr, "cannot open %s\n", path);
		return 1;
	}
	fseek(fi, 0, SEEK_END);
	len = ftell(fi);
	if (len > N) {
		fprintf(stderr, "DATA > 64kB\n");
		return 1;
	}
	rewind(fi);
	data = calloc(1, N);
	fread(data, 1, len, fi);
	fclose(fi);
	//
	write_text(0x4000);
	write_text(0x800);
	write_data(0x10000);
	return 0;
}
