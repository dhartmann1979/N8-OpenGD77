// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// OpenN8: the screens of N8-GD-88 on the 128x64 (and RD-5R 128x48) mono panels of the GD-77 family. Layout, metrics
// and drawing follow N8-GD-88 core/ui/ui_screens.c (ui_layout_init, draw_top_as, draw_place, draw_talk, draw_chips,
// draw_dmr_call, ui_draw_list, ui_draw_hint) for the 128x64 class: status strip 9 px, Spleen 5x8 for strip, chips,
// lists and hints, 6x12 for the talk line, 8x16 for the channel name. OpenGD77 fills the data; n8ui draws it.
#ifndef N8UI_H
#define N8UI_H

#include "n8gfx.h"

enum { N8UI_IDLE, N8UI_RX, N8UI_TX, N8UI_NOTX };

typedef struct {
	uint8_t state;		// N8UI_IDLE ...
	const char *mode;	// "DMR", "FM", "FMN"
	const char *word;	// one word after the mode (SCAN, MON, DW), or NULL
	bool word_inverse;	// the word blinks inverse (scan)
	int8_t bars;		// signal bars 0..4, -1: none
	int8_t battery;		// percent, -1: none
	bool battery_low;
	bool locked;
} n8ui_strip_t;

typedef struct {
	int number;		// channel number, 0: none (VFO)
	const char *name;	// channel name, or the frequency in the VFO
	bool vfo;		// name is a frequency: "MHz" after it
	bool name_inverse;	// reverse repeater: the name inverse
	const char *place;	// zone line (only where it fits), NULL
	const char *talk;	// "TG 3100 USA", "147.060 MHz +600k"
	bool talk_arrow;	// the arrow before the talk line
	bool talk_framed;	// an override (TG set by hand): a frame around the line
	const char *chips;	// "TS1 CC1", "T100.0 25k"
	uint8_t power_level;	// 0..4 bars of the power badge
	const char *power;	// "1W", NULL: no badge
	bool power_max;		// highest level: the badge inverse
	const char *chips_tail;	// after the power badge: "SQ5", NULL
	const char *activity;	// the activity row
	bool activity_inverse;
	int8_t meter;		// 0..100: an S-meter bar instead of the activity text, -1: none
	const char *hint_left, *hint_right;
} n8ui_home_t;

extern const n8font_t *n8ui_tiny, *n8ui_small, *n8ui_medium, *n8ui_large;

void n8ui_begin(int w, int h);		// layout for the panel
void n8ui_clear(void);
int n8ui_strip_h(void);
int n8ui_hint_y(void);

// The status strip; title != NULL: a titled screen, its title merged into the strip (the 64 px class has no room
// for a title row). Returns the first free row
int n8ui_strip(const n8ui_strip_t *s, const char *title);
void n8ui_strip_clear(void);

void n8ui_home(const n8ui_home_t *h);
void n8ui_hint(const char *left, const char *right);

// A call heard: the caller large, then up to three small lines; hint at the bottom
void n8ui_call(const char *caller, const char *l1, const char *l2, const char *l3, const char *hint);
// Transmitting: the word large (TALKING), the target medium, two small lines
void n8ui_tx(const char *word, const char *target, const char *l1, const char *l2, const char *hint);

// Lists: rows of the small font from the strip to the hint row
int n8ui_list_rows(void);
void n8ui_list_row(int row, bool focus, int num, const char *label, const char *value);
void n8ui_list_marks(bool more_above, bool more_below);
// A value being set (OpenGD77 QuickKeys): label on the inverse bar, value under it
void n8ui_setting(const char *label, const char *value);

// Dual watch (N8-GD-88 ui_draw_home_dual, 128 px class): two panes, A above B, each a letter box (filled on the
// selected pane, an outline on the other, a marker under the selected letter), the name in the medium font with a pill
// or a note at its right, then a row in the small font with a note at its right; a rule between the panes
typedef struct {
	const char *number;	// "3" before the name, NULL: none
	const char *name;	// channel name, or the frequency
	const char *pill;	// "PTT", "RX", NULL
	const char *note;	// right of the name where no pill is ("8s her"), else right of the info row
	const char *info;	// "TG 3100 USA", "T100.0 25k"
	const char *info_right;	// right of the info row ("444.500"), NULL
	bool selected;
	bool rx;		// a call comes in here: the box filled, the name inverse
} n8ui_pane_t;
void n8ui_dual(const n8ui_pane_t *a, const n8ui_pane_t *b, const char *hint_left, const char *hint_right);
// Split OpenGD77's "Label:Value" entry text into its two parts (in place)
const char *n8ui_split_entry(char *text);

#endif
