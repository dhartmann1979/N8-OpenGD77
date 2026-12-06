// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// OpenN8: the fonts of N8-GD-88 (RadioFoundry core/ui/fonts.c). Spleen 2.1.0 by Frederic Cambus (BSD-2-Clause) and,
// on color panels, JetBrains Mono Bold anti-aliased (OFL-1.1); the licenses are in the .inc files and in LICENSES/.
#include "n8gfx.h"

#define FONT_LATIN1	1
#define N8FONT(var, n, N, bpp) \
	const n8font_t var = { N##_W, N##_H, N##_ASCENT, N##_MISSING, bpp, FONT_LATIN1 && N##_LATIN1, n##_bits, n##_index }

#include "fonts/spleen_5x8.inc"
N8FONT(n8font_5x8, spleen_5x8, SPLEEN_5X8, 1);
#if defined(N8UI_COLOUR)
#include "fonts/jbmono_6x12.inc"
#include "fonts/jbmono_8x16.inc"
#include "fonts/jbmono_12x24.inc"
N8FONT(n8font_6x12, jbmono_6x12, JBMONO_6X12, JBMONO_6X12_BPP);
N8FONT(n8font_8x16, jbmono_8x16, JBMONO_8X16, JBMONO_8X16_BPP);
N8FONT(n8font_12x24, jbmono_12x24, JBMONO_12X24, JBMONO_12X24_BPP);
#else
#include "fonts/spleen_6x12.inc"
#include "fonts/spleen_8x16.inc"
N8FONT(n8font_6x12, spleen_6x12, SPLEEN_6X12, 1);
N8FONT(n8font_8x16, spleen_8x16, SPLEEN_8X16, 1);
#endif
