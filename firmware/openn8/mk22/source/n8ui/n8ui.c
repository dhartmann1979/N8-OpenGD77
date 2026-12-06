// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// OpenN8: N8-GD-88's 128x64 screens (core/ui/ui_screens.c, MIT) on OpenGD77's mono panels. See n8ui.h.
#include <string.h>
#include "n8ui.h"

#define FG 1u
#define BG 0u

const n8font_t *n8ui_tiny, *n8ui_small, *n8ui_medium, *n8ui_large;

static struct {
	int w, h;
	int strip_h, hint_y, channel_y, talk_y, chips_y, sep_y, activity_y, activity_h, row_h, zone_y;
} L;

void n8ui_clear(void)
{
	n8gfx_fill(0, 0, L.w, L.h, BG);
}

// ui_layout_init for the 128 px class (h < 150): tiny = small = 5x8, medium 6x12, large 8x16
void n8ui_begin(int w, int h)
{
	n8gfx_init(w, h, 1);
	L.w = w;
	L.h = h;
	n8ui_tiny = n8ui_small = &n8font_5x8;
	n8ui_medium = &n8font_6x12;
	n8ui_large = &n8font_8x16;
	const n8font_t *s = n8ui_small;
	L.strip_h = s->h + 1;
	L.hint_y = h - s->h;
	int y = L.strip_h;
	int need = s->h + n8ui_large->h + n8ui_medium->h + s->h + 2 + s->h;
	bool zone = L.strip_h + need + s->h <= h;
	L.zone_y = zone ? y : -1;
	if (zone)
		y += s->h;
	L.channel_y = y;
	y += n8ui_large->h;
	L.talk_y = y;
	y += n8ui_medium->h;
	L.chips_y = y + s->h <= L.hint_y ? y : -1;	// the RD-5R's 48 rows: no chips row
	if (L.chips_y >= 0)
		y += s->h;
	if (L.hint_y - y >= s->h + 2) {
		L.sep_y = y;
		y += 2;
	} else {
		L.sep_y = -1;
	}
	L.activity_y = y;
	L.activity_h = L.hint_y - y;
	L.row_h = s->h + (h >= 100 ? 1 : 0);
}

int n8ui_strip_h(void) { return L.strip_h; }
int n8ui_hint_y(void) { return L.hint_y; }

void n8ui_strip_clear(void)
{
	n8gfx_fill(0, 0, L.w, L.strip_h, BG);
}

static int text_fit(const n8font_t *f, int x, int y, int max_w, const char *s, n8c_t c)
{
	char fit[48];
	n8gfx_text_fit(f, s, max_w, fit, sizeof fit);
	return n8gfx_text(f, x, y, fit, c);
}

// The title centered on the screen, moved as little as needed to stay within x .. x + max_w (ui_draw_title)
static void title_at(const n8font_t *f, int x, int y, int max_w, const char *t)
{
	char fit[48];
	n8gfx_text_fit(f, t, max_w, fit, sizeof fit);
	int tw = n8gfx_text_width(f, fit);
	int tx = (L.w - tw) / 2;
	if (tx + tw > x + max_w)
		tx = x + max_w - tw;
	if (tx < x)
		tx = x;
	n8gfx_text(f, tx, y, fit, FG);
}

// draw_top_as on a 1 bpp panel: the pill (inverse, one text cell high), the mode and one word on the left; battery %,
// battery icon, signal bars and the lock on the right. A titled screen merges its title into the strip (no right side)
int n8ui_strip(const n8ui_strip_t *s, const char *title)
{
	const n8font_t *f = n8ui_small;
	int w = L.w, ph = f->h, ty = 0;
	bool merged = title != NULL;
	const char *word = "RUHE";	// N8-GD-88 in German: RUHE, RX, TX, KEIN TX
	switch (s->state) {
	case N8UI_RX: word = "RX"; break;
	case N8UI_TX: word = "TX"; break;
	case N8UI_NOTX: word = "KEIN TX"; break;
	default: break;
	}
	n8ui_strip_clear();
	int x = 0;
	if (!merged || s->state != N8UI_IDLE)
		x = n8gfx_pill(f, 0, 0, ph, word, BG, FG) + f->w / 2;

	int rx = w;
	if (!merged) {
		if (s->battery >= 0) {
			char pct[6];
			int p = s->battery > 100 ? 100 : s->battery, n = 0;
			if (p >= 100) pct[n++] = '1';
			if (p >= 10) pct[n++] = (char)('0' + (p / 10) % 10);
			pct[n++] = (char)('0' + p % 10);
			pct[n++] = '%';
			pct[n] = 0;
			rx -= n8gfx_text_width(f, pct);
			if (s->battery_low)
				n8gfx_fill(rx - 1, 0, w - rx + 1, ph, FG);
			n8gfx_text(f, rx, ty, pct, s->battery_low ? BG : FG);
		}
		int bh = f->ascent - 2 < 5 ? 5 : f->ascent - 2;
		int bw = bh * 2;
		if (s->battery >= 0) {
			rx -= bw + 2;
			n8gfx_icon_battery(rx, ty + f->ascent - bh, bw, bh, (uint8_t)(s->battery < 0 ? 0 : s->battery), FG, FG);
		}
		int sw = bh + 4;
		rx -= sw + f->w / 2;
		if (s->bars >= 0)
			n8gfx_icon_bars(rx, ty + f->ascent - bh - 1, sw, bh + 1, 4, (uint8_t)s->bars, FG, FG);
	}
	if (s->locked) {
		int ih = f->ascent - 2 < 5 ? 5 : f->ascent - 2, iy = ty + f->ascent - ih;
		int lw = ih - ih / 4;
		rx -= lw + f->w / 2;
		n8gfx_fill(rx, iy + ih / 2, lw, ih - ih / 2, FG);
		n8gfx_rect(rx + 1, iy, lw - 2, ih / 2 + 1, FG);
	}
	if (merged) {
		title_at(f, x, ty, (rx < w ? rx - f->w / 2 : w) - x, title);
		return L.strip_h;
	}
	int lx = n8gfx_text(f, x, ty, s->mode != NULL ? s->mode : "", FG);
	if (s->word != NULL && lx + n8gfx_text_width(f, s->word) + 2 * f->w <= rx) {
		int wx = lx + f->w, ww = n8gfx_text_width(f, s->word);
		if (s->word_inverse) {
			n8gfx_fill(wx - 1, 0, ww + 1, ph, FG);
			n8gfx_text(f, wx, ty, s->word, BG);
		} else {
			n8gfx_text(f, wx, ty, s->word, FG);
		}
	}
	return L.strip_h;
}

// ui_draw_hint (not a toast): a rule at the hint row's top, the left group and the right group
void n8ui_hint(const char *left, const char *right)
{
	const n8font_t *f = n8ui_small;
	int w = L.w;
	n8gfx_fill(0, L.hint_y - 1, w, L.h - L.hint_y + 1, BG);
	// The rule one row higher than on the N8-GD-88: the 5x8 font's umlaut dots sit in the glyph's top row
	n8gfx_hline(0, L.hint_y - 1, w, FG);
	int rw = right != NULL ? n8gfx_text_width(f, right) : 0;
	int lw = left != NULL ? n8gfx_text_width(f, left) : 0;
	int margin = lw + (rw && lw ? f->w : 0) + rw <= w - 2 ? 1 : 0;
	if (rw > w / 2)
		rw = w / 2;
	if (right != NULL && right[0]) {
		char fit[32];
		n8gfx_text_fit(f, right, rw, fit, sizeof fit);
		n8gfx_text(f, w - margin - n8gfx_text_width(f, fit), L.hint_y, fit, FG);
	}
	if (left != NULL && left[0])
		text_fit(f, margin, L.hint_y, w - 2 * margin - (rw ? rw + f->w : 0), left, FG);
}

// draw_chips' power badge on a mono panel: four bars (the unlit ones left out) and the level's name
static int power_badge(const n8font_t *f, int x, int y, uint8_t lit, const char *name, bool max)
{
	int h = f->h - 2, bw = 2;
	int pw = 4 * (bw + 1) + 1 + n8gfx_text_width(f, name);
	n8c_t c = FG;
	if (max) {	// the highest level: inverse, as the TX red reads on color panels
		n8gfx_fill(x - 1, y, pw + 2, f->h, FG);
		c = BG;
	}
	for (int i = 0; i < 4; i++) {
		int bh = h * (i + 1) / 4;
		if (bh < 2)
			bh = 2;
		if (i < lit)
			n8gfx_fill(x + i * (bw + 1), y + 1 + h - bh, bw, bh, c);
	}
	n8gfx_text(f, x + 4 * (bw + 1) + 1, y, name, c);
	return x + pw + f->w;
}

void n8ui_home(const n8ui_home_t *h)
{
	const n8font_t *sm = n8ui_small, *md = n8ui_medium, *lg = n8ui_large;
	int w = L.w;
	char buf[24];
	n8gfx_fill(0, L.strip_h, w, L.hint_y - L.strip_h, BG);

	if (L.zone_y >= 0 && h->place != NULL)
		text_fit(sm, 0, L.zone_y, w, h->place, FG);

	// draw_place: the channel number (medium) and the name in the largest font it fits in, baselines aligned
	int y = L.channel_y, base = y + lg->ascent;
	if (h->vfo) {
		int x = n8gfx_text(lg, 0, y, h->name != NULL ? h->name : "", FG);
		if (x + sm->w / 2 + n8gfx_text_width(sm, "MHz") <= w)
			n8gfx_text(sm, x + sm->w / 2, base - sm->ascent, "MHz", FG);
		if (L.zone_y < 0)
			n8gfx_text(sm, w - 3 * sm->w, base - sm->ascent, "VFO", FG);
	} else {
		int x = 0;
		if (h->number > 0) {
			int n = h->number, i = 0;
			char t[8];
			do { t[i++] = (char)('0' + n % 10); n /= 10; } while (n && i < 7);
			for (int k = 0; k < i; k++)
				buf[k] = t[i - 1 - k];
			buf[i] = 0;
			x = n8gfx_text(md, 0, base - md->ascent, buf, FG) + md->w / 2;
		}
		const char *name = h->name != NULL ? h->name : "";
		int avail = w - x;
		const n8font_t *nf = lg;
		if (n8gfx_text_width(nf, name) > avail)
			nf = md;
		if (n8gfx_text_width(nf, name) > avail)
			nf = sm;
		char fit[32];
		n8gfx_text_fit(nf, name, avail, fit, sizeof fit);
		int ny = nf == lg ? y : base - nf->ascent;
		if (h->name_inverse) {
			n8gfx_fill(x - 1, ny, n8gfx_text_width(nf, fit) + 2, nf->h, FG);
			n8gfx_text(nf, x, ny, fit, BG);
		} else {
			n8gfx_text(nf, x, ny, fit, FG);
		}
	}

	// draw_talk: the arrow (dim) and the talk target, in the medium font; too wide: shorter text, never a smaller font
	if (h->talk != NULL) {
		int x = h->talk_arrow ? n8gfx_text(md, 0, L.talk_y, N8_GLYPH_ARROW, FG) : 0;
		int end = text_fit(md, x, L.talk_y, w - x - (h->talk_framed ? 2 : 0), h->talk, FG);
		if (h->talk_framed)
			n8gfx_rect(0, L.talk_y - 1, end + 2 > w ? w : end + 2, md->h + 1, FG);
	}

	// draw_chips: the channel's settings, the power badge, then the rest
	if (L.chips_y >= 0) {
		int x = 0;
		if (h->chips != NULL && h->chips[0])
			x = n8gfx_text(sm, 0, L.chips_y, h->chips, FG) + sm->w;
		if (h->power != NULL && x + 6 * sm->w <= w)
			x = power_badge(sm, x, L.chips_y, h->power_level, h->power, h->power_max);
		if (h->chips_tail != NULL && x + n8gfx_text_width(sm, h->chips_tail) <= w)
			n8gfx_text(sm, x, L.chips_y, h->chips_tail, FG);
	}
	if (L.sep_y >= 0)
		n8gfx_hline(0, L.sep_y, w, FG);

	// draw_activity: one line on the 64 px panel; the meter while receiving
	if (L.activity_h >= sm->h) {
		const n8font_t *af = L.activity_h >= md->h ? md : sm;
		int ay = L.activity_y + (L.activity_h - af->h) / 2;
		if (h->meter >= 0) {
			int mw = w - 2, fillw = mw * (h->meter > 100 ? 100 : h->meter) / 100;
			int my = L.activity_y + 1, mh = L.activity_h - 3;
			n8gfx_rect(0, my, w, mh, FG);
			n8gfx_fill(1, my + 1, fillw, mh - 2, FG);
		} else if (h->activity != NULL) {
			if (h->activity_inverse) {
				n8gfx_fill(0, L.activity_y, w, L.activity_h, FG);
				text_fit(af, 0, ay, w, h->activity, BG);
			} else {
				text_fit(af, 0, ay, w, h->activity, FG);
			}
		}
	}
	if (h->hint_left != NULL || h->hint_right != NULL)
		n8ui_hint(h->hint_left, h->hint_right);
}

// One dual watch pane at y0, h rows high (ui_screens.c dual_pane, 128x64: box 10 px wide, name in 6x12, info in 5x8)
static void dual_pane(int i, const n8ui_pane_t *p, int y0, int h)
{
	const n8font_t *sm = n8ui_small, *md = n8ui_medium;
	int w = L.w, tw = md->w + 4, x0 = tw + (sm->w + 1) / 2;
	bool fill = p->selected || p->rx;
	if (fill)
		n8gfx_round_fill(0, y0, tw, h, FG);
	else
		n8gfx_rect(0, y0, tw, h, FG);
	n8gfx_text(md, (tw - md->w + 1) / 2, y0, i ? "B" : "A", fill ? BG : FG);
	if (p->selected) {	// the marker: a small arrow under the letter
		int my = y0 + h - 5;
		for (int r = 0; r < 5; r++) {
			int len = r < 3 ? r + 1 : 5 - r;
			n8gfx_hline(3, my + r, len, BG);
		}
	}
	// The name row: number, name, and at its right the pill or the note
	int end = w;
	if (p->pill != NULL) {
		int pw = n8gfx_text_width(sm, p->pill) + 6;
		n8gfx_round_fill(w - pw, y0 + 2, pw, sm->h, FG);
		n8gfx_text(sm, w - pw + 3, y0 + 2, p->pill, BG);
		end = w - pw - sm->w / 2;
	} else if (p->note != NULL && p->note[0]) {
		int nw = n8gfx_text_width(sm, p->note);
		if (nw <= end - x0 - 6 * md->w) {
			n8gfx_text(sm, end - nw, y0 + (md->h - sm->h + 1) / 2, p->note, FG);
			end -= nw + sm->w;
		}
	}
	int x = x0;
	if (p->number != NULL)
		x = n8gfx_text(md, x, y0, p->number, FG) + md->w / 2;
	char fit[32];
	n8gfx_text_fit(md, p->name != NULL ? p->name : "", end - x, fit, sizeof fit);
	if (p->rx) {
		n8gfx_fill(x - 1, y0, n8gfx_text_width(md, fit) + 2, md->h, FG);
		n8gfx_text(md, x, y0, fit, BG);
	} else {
		n8gfx_text(md, x, y0, fit, FG);
	}
	// The info row: at its right the note (where the pill took the name row's right) or info_right
	int iy = y0 + md->h;
	const char *r = p->pill != NULL ? p->note : p->info_right;
	end = w;
	if (r != NULL && r[0]) {
		int rw = n8gfx_text_width(sm, r);
		if (rw <= w - x0 - 6 * sm->w) {
			n8gfx_text(sm, w - rw, iy, r, FG);
			end = w - rw - sm->w;
		}
	}
	if (p->info != NULL)
		text_fit(sm, x0, iy, end - x0, p->info, FG);
}

void n8ui_dual(const n8ui_pane_t *a, const n8ui_pane_t *b, const char *hint_left, const char *hint_right)
{
	int w = L.w, top = L.strip_h + 1;
	n8gfx_fill(0, L.strip_h, w, L.hint_y - L.strip_h, BG);
	int ph = n8ui_medium->h + n8ui_small->h;	// 20 on the 64 px panel
	int gap = L.hint_y - 1 - top - 2 * ph;	// the rule between them in the middle of the gap, as on the N8-GD-88
	if (gap > 4)
		gap = 4;
	if (gap < 2)
		gap = 2;
	dual_pane(0, a, top, ph);
	n8gfx_hline(0, top + ph + gap / 2, w, FG);
	if (top + 2 * ph + gap <= L.hint_y - 1)
		dual_pane(1, b, top + ph + gap, ph);
	n8ui_hint(hint_left, hint_right);
}

static int call_line(const n8font_t *f, int y, const char *t)
{
	if (t == NULL || !t[0] || y + f->h > L.hint_y)
		return y;
	text_fit(f, 0, y, L.w, t, FG);
	return y + f->h;
}

void n8ui_call(const char *caller, const char *l1, const char *l2, const char *l3, const char *hint)
{
	int w = L.w;
	int y = L.strip_h + 1;
	n8gfx_fill(0, L.strip_h, w, L.h - L.strip_h, BG);
	const n8font_t *big = n8gfx_text_width(n8ui_large, caller) <= w ? n8ui_large : n8ui_medium;
	text_fit(big, 0, y, w, caller, FG);
	y += big->h;
	y = call_line(n8ui_small, y, l1);
	y = call_line(n8ui_small, y, l2);
	y = call_line(n8ui_small, y, l3);
	if (hint != NULL)
		n8ui_hint(hint, NULL);
}

void n8ui_tx(const char *word, const char *target, const char *l1, const char *l2, const char *hint)
{
	int w = L.w;
	int y = L.strip_h + 1;
	n8gfx_fill(0, L.strip_h, w, L.h - L.strip_h, BG);
	const n8font_t *big = n8gfx_text_width(n8ui_large, word) <= w ? n8ui_large : n8ui_medium;
	text_fit(big, 0, y, w, word, FG);
	y += big->h + 2;
	y = call_line(n8ui_medium, y, target);
	y = call_line(n8ui_small, y, l1);
	y = call_line(n8ui_small, y, l2);
	if (hint != NULL)
		n8ui_hint(hint, NULL);
}

int n8ui_list_rows(void)
{
	return (L.hint_y - L.strip_h) / L.row_h;
}

// ui_draw_list's row on a 1 bpp panel: a space, the number, the label, the value right-aligned; the focused row
// a full-width inverse bar
void n8ui_list_row(int row, bool focus, int num, const char *label, const char *value)
{
	const n8font_t *f = n8ui_small;
	int w = L.w, ry = L.strip_h + row * L.row_h, pad = (L.row_h - f->h) / 2;
	n8c_t fg = focus ? BG : FG;
	n8gfx_fill(0, ry, w, L.row_h, focus ? FG : BG);
	int x = 1;
	if (!focus)
		x = n8gfx_text(f, 0, ry + pad, " ", fg);
	if (num > 0 && num < 10) {
		char n[3] = { (char)('0' + num), ' ', 0 };
		x = n8gfx_text(f, x, ry + pad, n, fg);
	}
	int vw = 0;
	char vfit[24];
	if (value != NULL && value[0]) {
		n8gfx_text_fit(f, value, (w - x) / 2, vfit, sizeof vfit);
		vw = n8gfx_text_width(f, vfit);
		n8gfx_text(f, w - 1 - vw, ry + pad, vfit, fg);
	}
	if (label != NULL)
		text_fit(f, x, ry + pad, w - x - (vw ? vw + f->w + 1 : 1), label, fg);
}

void n8ui_list_marks(bool more_above, bool more_below)
{
	int w = L.w, rows = n8ui_list_rows();
	if (more_above)
		n8gfx_fill(w - 3, L.strip_h, 3, 2, FG);
	if (more_below)
		n8gfx_fill(w - 3, L.strip_h + rows * L.row_h - 2, 3, 2, FG);
}

void n8ui_setting(const char *label, const char *value)
{
	int w = L.w, y = L.strip_h + 2;
	n8gfx_fill(0, L.strip_h, w, L.hint_y - L.strip_h, BG);
	const n8font_t *f = n8ui_medium;
	n8gfx_fill(0, y, w, f->h + 2, FG);
	char fit[32];
	n8gfx_text_fit(f, label, w - 2, fit, sizeof fit);
	n8gfx_text(f, (w - n8gfx_text_width(f, fit)) / 2, y + 1, fit, BG);
	y += f->h + 4;
	const n8font_t *vf = n8gfx_text_width(n8ui_large, value) <= w ? n8ui_large : f;
	n8gfx_text_fit(vf, value, w, fit, sizeof fit);
	n8gfx_text(vf, (w - n8gfx_text_width(vf, fit)) / 2, y, fit, FG);
}

const char *n8ui_split_entry(char *text)
{
	char *c = strchr(text, ':');
	if (c == NULL)
		return NULL;
	*c = 0;
	return c + 1;
}
