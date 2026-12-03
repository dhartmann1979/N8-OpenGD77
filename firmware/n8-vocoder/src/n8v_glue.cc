// N8-Vocoder MCU interface (include/n8vocoder.h): static memory, own stack, no heap. GPL-3.0-or-later.
#include "n8vocoder.h"

#include <cstddef>
#include <cstring>
#include <new>

#include "decoder.h"
#include "encoder.h"
#include "halfrate.h"

#ifdef N8V_MK22
// OpenGD77 on the MK22: the encoder history goes to the lower 64 KB RAM block, state and stack to the upper one.
#define N8V_HISTORY_SECTION __attribute__((section(".bss.$RAM2")))
#endif
#ifndef N8V_STATE_SECTION
#define N8V_STATE_SECTION
#endif
#ifndef N8V_HISTORY_SECTION
#define N8V_HISTORY_SECTION
#endif
#ifndef N8V_STACK_SECTION
#define N8V_STACK_SECTION
#endif
#ifndef N8V_STACK_BYTES
#define N8V_STACK_BYTES 12288
#endif

#define N8V_VERSION_TEXT "N8-Vocoder MCU 1.0.0"

namespace {

constexpr size_t round8(size_t n) { return (n + 7u) & ~size_t{7u}; }
constexpr size_t max_size(size_t a, size_t b) { return a > b ? a : b; }
// hr_encoder / hr_decoder wrap one Encoder / Decoder and a pointer; checked at run time against hr_*_size().
constexpr size_t kStateBytes = round8(max_size(sizeof(halfrate::enc::Encoder), sizeof(halfrate::dec::Decoder)) + 16);
constexpr size_t kHistoryBytes = round8(sizeof(halfrate::enc::SignalHistory));

alignas(8) N8V_STATE_SECTION uint8_t g_state[kStateBytes];
alignas(8) N8V_HISTORY_SECTION uint8_t g_history[kHistoryBytes];
alignas(8) N8V_STACK_SECTION uint32_t g_stack[N8V_STACK_BYTES / 4];
constexpr uint32_t kPaint = 0xA5C3E1F7u;

enum Mode { kNone, kEncoder, kDecoder };
Mode g_mode = kNone;
volatile int g_busy = 0;
bool g_painted = false;
hr_encoder* g_encoder = nullptr;
hr_decoder* g_decoder = nullptr;

// Our decoder tuning (the same as ambe2_decoder_new in the N8 Crosslink library, see docs).
const struct {
	const char* name;
	double value;
} kDecoderTuning[] = {
    {"output_gain", 2.07},        {"high_band_tilt", 0.5},     {"high_band_start", 0.66},
    {"silence_gain", 0.26},       {"enhance_strength", 0.61},  {"enhance_min_weight", 0.39},
    {"enhance_max_weight", 1.24}, {"enhance_power_high", 0.72}, {"enhance_power_low", 0.2},
    {"enhance_split_frequency", 0.057}, {"mixed_voiced_share", 1.0}, {"repeat_high_gain", 1.78},
};
// Encoder settings for the MCU: a narrower shape search (PESQ -0.01 on the test set, about 15 % less work).
const struct {
	const char* name;
	double value;
} kEncoderTuning[] = {
    {"shape_search_beam", 2.0},
};

void paint() {
	if (g_painted) return;
	for (auto& w : g_stack) w = kPaint;
	g_painted = true;
}

enum JobKind { kDecodeAir, kDecodeBits, kEncodeAir, kEncodeBits, kInitDecoder, kInitEncoder };

struct Job {
	JobKind kind;
	const uint8_t* in_bytes;
	uint8_t* out_bytes;
	const int16_t* pcm_in;
	int16_t* pcm_out;
	int result;
};

int decoded_kind(int hr) { return hr == HR_ERASURE ? N8V_ERASED : (hr == HR_TONE ? N8V_TONE : N8V_VOICE); }

void run_job(void* p) {
	Job& j = *static_cast<Job*>(p);
	switch (j.kind) {
	case kDecodeAir:
		j.result = decoded_kind(hr_decode_air(g_decoder, j.in_bytes, j.pcm_out));
		break;
	case kDecodeBits: {
		uint8_t frame[HR_FRAME_BYTES];
		uint8_t b[HR_BITS];
		for (int i = 0; i < HR_BITS; i++) b[i] = j.in_bytes[i] & 1u;
		hr_frame_from_bits(b, frame);
		j.result = decoded_kind(hr_decode(g_decoder, frame, j.pcm_out));
		break;
	}
	case kEncodeAir:
	case kEncodeBits: {
		uint8_t frame[HR_FRAME_BYTES];
		hr_encode(g_encoder, j.pcm_in, frame);
		if (j.kind == kEncodeAir)
			hr_fec_encode(frame, j.out_bytes);
		else
			hr_bits_from_frame(frame, j.out_bytes);
		j.result = 0;
		break;
	}
	case kInitDecoder:
		g_decoder = hr_decoder_init_at(g_state);
		for (const auto& t : kDecoderTuning) hr_decoder_set(g_decoder, t.name, t.value);
		g_encoder = nullptr;
		j.result = 0;
		break;
	case kInitEncoder:
		g_encoder = hr_encoder_init_at(g_state, g_history);
		for (const auto& t : kEncoderTuning) hr_encoder_set(g_encoder, t.name, t.value);
		g_decoder = nullptr;
		j.result = 0;
		break;
	}
}

#if defined(__arm__) && defined(__thumb2__)
// Calls fn(arg) with sp = top (8-byte aligned) and returns on the caller's stack. Interrupts keep using their own
// stack (MSP); a task switch in between saves the context on this stack, which is fine.
__attribute__((naked, noinline)) void call_on_stack(void (*fn)(void*), void* arg, void* top) {
	__asm volatile(
	    "push {r4, lr}\n"
	    "mov r4, sp\n"
	    "mov sp, r2\n"
	    "mov r3, r0\n"
	    "mov r0, r1\n"
	    "blx r3\n"
	    "mov sp, r4\n"
	    "pop {r4, pc}\n");
}
#else
void call_on_stack(void (*fn)(void*), void* arg, void*) { fn(arg); }
#endif

int run(Job& j) {
	if (g_busy) return -1;
	g_busy = 1;
	paint();
	call_on_stack(run_job, &j, reinterpret_cast<uint8_t*>(g_stack) + sizeof(g_stack));
	g_busy = 0;
	return j.result;
}

bool ensure(Mode m) {
	if (g_mode == m) return true;
	if (m == kDecoder)
		n8v_decoder_init();
	else
		n8v_encoder_init();
	return g_mode == m;
}

}  // namespace

extern "C" {

void n8v_decoder_init(void) {
	if (hr_decoder_size() > sizeof(g_state)) return;
	Job j{kInitDecoder, nullptr, nullptr, nullptr, nullptr, -1};
	if (run(j) == 0) g_mode = kDecoder;
}

int n8v_decode(const uint8_t* frame9, int16_t* pcm) {
	Job j{kDecodeAir, frame9, nullptr, nullptr, pcm, -1};
	int r = ensure(kDecoder) ? run(j) : -1;
	if (r < 0) std::memset(pcm, 0, N8V_SAMPLES * sizeof(int16_t));
	return r;
}

int n8v_decode_bits(const uint8_t* bits49, int16_t* pcm) {
	Job j{kDecodeBits, bits49, nullptr, nullptr, pcm, -1};
	int r = ensure(kDecoder) ? run(j) : -1;
	if (r < 0) std::memset(pcm, 0, N8V_SAMPLES * sizeof(int16_t));
	return r;
}

void n8v_encoder_init(void) {
	if (hr_encoder_size() > sizeof(g_state) || hr_history_size() > sizeof(g_history)) return;
	Job j{kInitEncoder, nullptr, nullptr, nullptr, nullptr, -1};
	if (run(j) == 0) g_mode = kEncoder;
}

int n8v_encode(const int16_t* pcm, uint8_t* frame9) {
	Job j{kEncodeAir, nullptr, frame9, pcm, nullptr, -1};
	int r = ensure(kEncoder) ? run(j) : -1;
	if (r < 0) std::memset(frame9, 0, N8V_FRAME_BYTES);
	return r;
}

int n8v_encode_bits(const int16_t* pcm, uint8_t* bits49) {
	Job j{kEncodeBits, nullptr, bits49, pcm, nullptr, -1};
	int r = ensure(kEncoder) ? run(j) : -1;
	if (r < 0) std::memset(bits49, 0, N8V_BITS);
	return r;
}

void n8v_pack(const uint8_t* bits49, uint8_t* frame9) {
	uint8_t frame[HR_FRAME_BYTES], b[HR_BITS];
	for (int i = 0; i < HR_BITS; i++) b[i] = bits49[i] & 1u;
	hr_frame_from_bits(b, frame);
	hr_fec_encode(frame, frame9);
}

int n8v_unpack(const uint8_t* frame9, uint8_t* bits49) {
	uint8_t frame[HR_FRAME_BYTES];
	int errors = hr_fec_decode(frame9, frame);
	hr_bits_from_frame(frame, bits49);
	return errors;
}

void n8v_reset(void) {
	if (!g_busy) g_mode = kNone;
}

void n8v_stack_repaint(void) {
	if (g_busy) return;
	g_painted = false;
	paint();
}

uint32_t n8v_stack_unused(void) {
	uint32_t n = 0;
	while (n < sizeof(g_stack) / 4 && g_stack[n] == kPaint) n++;
	return n * 4;
}

uint32_t n8v_ram_bytes(void) { return static_cast<uint32_t>(sizeof(g_state) + sizeof(g_history) + sizeof(g_stack)); }

const char* n8v_version(void) { return N8V_VERSION_TEXT; }

}  // extern "C"
