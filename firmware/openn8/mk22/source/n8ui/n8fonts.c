// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// OpenN8: the fonts of N8-GD-88 (RadioFoundry core/ui/fonts.c). Spleen 2.1.0 by Frederic Cambus (BSD-2-Clause);
// the licenses are in the .inc files and in LICENSES/.
#include "n8gfx.h"

#define FONT_LATIN1	1
#define N8FONT(var, n, N, bpp) \
	const n8font_t var = { N##_W, N##_H, N##_ASCENT, N##_MISSING, bpp, FONT_LATIN1 && N##_LATIN1, n##_bits, n##_index }

#include "fonts/spleen_5x8.inc"
N8FONT(n8font_5x8, spleen_5x8, SPLEEN_5X8, 1);
#include "fonts/spleen_6x12.inc"
#include "fonts/spleen_8x16.inc"
N8FONT(n8font_6x12, spleen_6x12, SPLEEN_6X12, 1);
N8FONT(n8font_8x16, spleen_8x16, SPLEEN_8X16, 1);
