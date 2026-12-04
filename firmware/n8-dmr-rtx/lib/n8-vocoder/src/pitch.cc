#include "pitch.h"

#include <cstring>
#if defined(__ARM_FEATURE_DSP)
#include <arm_acle.h>
#endif

#include "fastmath.h"
#include "numeric.h"
#include "constants.h"
#include "enc_tables.h"
#include "n8_pitch_net.h"

namespace halfrate::enc {

void tracker_reset(PitchTracker& t, int states, int depth) {
	t = PitchTracker{};
	t.state_count = states;
	t.depth = depth < kTrackerMaxDepth ? depth : kTrackerMaxDepth;
}

void tracker_push(PitchTracker& t, const float* cost, const float* transition) {
	int n = t.state_count;
	if (t.frames == 0) {
		for (int i = 0; i < n; i++) t.score[i] = cost[i];
		t.frames = 1;
		return;
	}
	if (n >= 1) {
		std::array<uint8_t, kTrackerStates>& back = t.predecessor[t.frames % (t.depth + 1)];
		float next[kTrackerStates];
		float lowest = kHuge;
		// N8: every score is at least the lowest one (smin), so a predecessor at distance d costs at least
		// floor[d] = min over d' >= d of transition[d']; search outward from j and stop once that bound reaches
		// the best path found. Exact up to ties between equal costs.
		float floor_cost[kTrackerStates];
		{
			float m = kHuge;
			for (int d = n - 1; d >= 0; d--) {
				m = transition[d] < m ? transition[d] : m;
				floor_cost[d] = m;
			}
		}
		const float* sc = t.score.data();
		float smin = kHuge;
		for (int i = 0; i < n; i++) smin = sc[i] < smin ? sc[i] : smin;
		for (int j = 0; j < n; j++) {
			float best = sc[j] + transition[0];
			int from = j;
			for (int d = 1; d < n; d++) {
				if (floor_cost[d] + smin >= best) break;
				float td = transition[d];
				int i = j - d;
				if (i >= 0) {
					float c = sc[i] + td;
					if (c < best || (c == best && i < from)) {
						best = c;
						from = i;
					}
				}
				i = j + d;
				if (i < n) {
					float c = sc[i] + td;
					if (c < best) {
						best = c;
						from = i;
					}
				}
			}
			back[j] = static_cast<uint8_t>(from);
			best = best + cost[j];
			next[j] = best;
			if (best < lowest) lowest = best;
		}
		for (int i = 0; i < n; i++) t.score[i] = next[i] - lowest;
	}
	t.frames = t.frames + 1;
}

int tracker_decide(const PitchTracker& t, int lag) {
	int state = 0;
	float best = kHuge;
	for (int i = 0; i < t.state_count; i++)
		if (t.score[i] < best) {
			best = t.score[i];
			state = i;
		}
	int stop = t.frames - lag - 1;
	for (int f = t.frames - 1; f > stop && f >= 0; f--) state = t.predecessor[f % (t.depth + 1)][state];
	return state;
}

namespace {

// Rounds half away from zero and saturates to [-127, 127].
int8_t to_int8(float x) {
	x = x + (x >= 0.0f ? 0.5f : -0.5f);
	int q = core::to_int32_sat(x);
	q = q > -127 ? q : -127;
	q = q < 127 ? q : 127;
	return static_cast<int8_t>(q);
}

}  // namespace

// N8: first layer over the pruned sparse inputs; the products of the int8 layers go two at a time (SMLAD on ARM).
namespace {
#if defined(__ARM_FEATURE_DSP)
// Own inline-asm versions: older toolchains (e.g. arm-miosix-eabi-gcc 9) lack them in arm_acle.h.
inline uint32_t n8_sxtb16(uint32_t x) {
	uint32_t r;
	__asm__("sxtb16 %0, %1" : "=r"(r) : "r"(x));
	return r;
}
inline int32_t n8_smlad(uint32_t x, uint32_t y, int32_t acc) {
	int32_t r;
	__asm__("smlad %0, %1, %2, %3" : "=r"(r) : "r"(x), "r"(y), "r"(acc));
	return r;
}
#endif

inline int32_t dot_s8(const int8_t* a, const int8_t* b, int n) {
	int32_t acc = 0;
	int i = 0;
#if defined(__ARM_FEATURE_DSP)
	for (; i + 4 <= n; i += 4) {
		uint32_t x, y;
		std::memcpy(&x, a + i, 4);
		std::memcpy(&y, b + i, 4);
		acc = n8_smlad(n8_sxtb16(x), n8_sxtb16(y), acc);
		acc = n8_smlad(n8_sxtb16((x >> 8) | (x << 24)), n8_sxtb16((y >> 8) | (y << 24)), acc);
	}
#endif
	for (; i < n; i++) acc += a[i] * b[i];
	return acc;
}
}  // namespace

void pitch_net_forward(const float* const* frames, float* out) {
	using namespace tables;
	int8_t used[kNetFrames][kNetUsedFeatures];
	for (int f = 0; f < kNetFrames; f++)
		for (int u = 0; u < kNetUsedFeatures; u++)
			used[f][u] = frames[f] ? to_int8((frames[f][u] - kNetUsedMean[u]) * kNetUsedInvStd[u] * kNetInputScale)
			                       : to_int8((0.0f - kNetUsedMean[u]) * kNetUsedInvStd[u] * kNetInputScale);
	int8_t input[kNetSparseInputs], hidden1_q[160], hidden2_q[96];
	float hidden1[160], hidden2[96];
	for (int k = 0; k < kNetSparseInputs; k++) input[k] = used[kNetInputFrame[k]][kNetInputSlot[k]];
	for (int o = 0; o < 160; o++) {
		int32_t acc = dot_s8(input, &kNetW1[o * kNetSparseInputs], kNetSparseInputs);
		float y = kNetBias1[o] + (kNetScale1[o] * kNetLayer1Scale) * static_cast<float>(acc);
		hidden1[o] = y < 0.0f ? 0.0f : y;
	}
	for (int o = 0; o < 160; o++) hidden1_q[o] = to_int8(hidden1[o] * kNetHidden1Scale);
	for (int o = 0; o < 96; o++) {
		int32_t acc = dot_s8(hidden1_q, &kPitchNetWeights2[o * 160], 160);
		float y = kPitchNetBias2[o] + (kPitchNetScale2[o] * kNetLayer2Scale) * static_cast<float>(acc);
		hidden2[o] = y < 0.0f ? 0.0f : y;
	}
	for (int o = 0; o < 96; o++) hidden2_q[o] = to_int8(hidden2[o] * kNetHidden2Scale);
	for (int o = 0; o < kNetOutputs; o++) {
		int32_t acc = dot_s8(hidden2_q, &kPitchNetWeights3[o * 96], 96);
		out[o] = kPitchNetBias3[o] + (kPitchNetScale3[o] * kNetLayer3Scale) * static_cast<float>(acc);
	}
	// log2 softmax
	float top = kMinusHuge;
	for (int o = 0; o < kNetOutputs; o++) top = out[o] > top ? out[o] : top;
	float sum = 0.0f;
	for (int o = 0; o < kNetOutputs; o++) sum = sum + core::fast_exp2((out[o] - top) * kLog2E);
	float offset = top + core::fast_log2(sum) * kLn2;
	for (int o = 0; o < kNetOutputs; o++) out[o] = out[o] - offset;
}

}  // namespace halfrate::enc
