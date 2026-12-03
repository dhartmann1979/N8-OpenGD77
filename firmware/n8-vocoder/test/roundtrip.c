/* Host test for the N8-Vocoder C API: encodes a raw 8 kHz s16le file, decodes it again and writes the result.
 *   roundtrip in.raw out.raw [out.bits]  -> prints frames, a checksum over all 49-bit frames and pack/unpack checks.
 * The encoder delay is flushed with silence, so out.raw lines up with in.raw; out.bits holds 49 bytes per frame.
 * GPL-3.0-or-later. */
#include <stdio.h>
#include <string.h>
#include "n8vocoder.h"

int main(int argc, char **argv) {
	if (argc < 3) { fprintf(stderr, "usage: %s in.raw out.raw\n", argv[0]); return 2; }
	FILE *in = fopen(argv[1], "rb"), *out = fopen(argv[2], "wb");
	if (!in || !out) { perror("open"); return 2; }
	int16_t pcm[N8V_SAMPLES], dec[N8V_SAMPLES];
	uint8_t frames[4096][N8V_FRAME_BYTES];
	uint8_t bits[N8V_BITS], bits2[N8V_BITS], frame2[N8V_FRAME_BYTES];
	unsigned long sum = 0;
	int n = 0, bad = 0;
	FILE *bf = argc > 3 ? fopen(argv[3], "wb") : NULL;
	int read = 0, t = 0;
	for (;; t++) {
		if (read >= 0 && fread(pcm, sizeof(int16_t), N8V_SAMPLES, in) == N8V_SAMPLES)
			read++;
		else if (read >= 0)
			read = -read;
		if (read < 0) {
			if (t >= -read + N8V_ENCODER_DELAY || n >= 4096) break;
			memset(pcm, 0, sizeof pcm);
		}
		uint8_t f9[N8V_FRAME_BYTES];
		if (n8v_encode(pcm, f9) != 0) { fprintf(stderr, "encode failed\n"); return 1; }
		if (t < N8V_ENCODER_DELAY) continue;
		memcpy(frames[n], f9, N8V_FRAME_BYTES);
		/* frame9 -> bits49 -> frame9 must give the same frame back */
		if (n8v_unpack(frames[n], bits) != 0) bad++;
		n8v_pack(bits, frame2);
		if (memcmp(frame2, frames[n], N8V_FRAME_BYTES)) bad++;
		for (int i = 0; i < N8V_BITS; i++) sum = sum * 31u + bits[i];
		if (bf) fwrite(bits, 1, N8V_BITS, bf);
		n++;
	}
	for (int i = 0; i < n; i++) {
		int r = n8v_decode(frames[i], dec);
		if (r < 0) { fprintf(stderr, "decode failed\n"); return 1; }
		fwrite(dec, sizeof(int16_t), N8V_SAMPLES, out);
	}
	/* bits path gives the same audio as the frame path */
	n8v_decoder_init();
	int16_t a[N8V_SAMPLES];
	n8v_unpack(frames[n / 2], bits2);
	n8v_decode_bits(bits2, a);
	n8v_decoder_init();
	n8v_decode(frames[n / 2], dec);
	if (memcmp(a, dec, sizeof a)) bad++;
	printf("%s: %d frames, checksum %08lx, %d errors, stack unused %u of %u bytes RAM total\n", n8v_version(), n,
	       sum & 0xffffffffu, bad, n8v_stack_unused(), n8v_ram_bytes());
	fclose(in);
	fclose(out);
	if (bf) fclose(bf);
	return bad ? 1 : 0;
}
