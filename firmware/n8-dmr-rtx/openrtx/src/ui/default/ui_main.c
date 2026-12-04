/*
 * SPDX-FileCopyrightText: Copyright 2020-2026 OpenRTX Contributors
 * 
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include "interfaces/platform.h"
#include "interfaces/cps_io.h"
#include "interfaces/delays.h"
#include <stdio.h>
#include <stdint.h>
#include "ui/ui_default.h"
#include "n8/theme.h"
#include "n8/gfx_n8.h"
#include "n8/smeter.h"

// N8: Betriebsart in Akzentfarbe auf Farbdisplays
#ifdef N8_COLOR_DISPLAY
#define N8_MODE_COLOR n8_accent
#else
#define N8_MODE_COLOR color_white
#endif
#include <string.h>
#include "ui/ui_strings.h"
#include "core/utils.h"
#include "ui/utils.h"
#include "core/messages.h"

void _ui_drawMainBackground()
{
    // Print top bar line of hline_h pixel height
    // N8: Trennlinien in Akzentfarbe (Farbdisplay) bzw. grau
    gfx_drawHLine(layout.top_h, layout.hline_h, n8_line);
    // Print bottom bar line of 1 pixel height
    gfx_drawHLine(CONFIG_SCREEN_HEIGHT - layout.bottom_h - 1, layout.hline_h, n8_line);
}

void _ui_drawMainTop(ui_state_t * ui_state)
{
#ifndef N8_COLOR_DISPLAY
    // N8: Mondsichel links in der Kopfzeile
    n8_drawMoon(4, 4, 4, color_white);
#endif
#ifdef CONFIG_RTC
    // Print clock on top bar
    datetime_t local_time = utcToLocalTime(last_state.time,
                                           last_state.settings.utc_timezone);
    gfx_print(layout.top_pos, layout.top_font, TEXT_ALIGN_CENTER,
              color_white, "%02d:%02d:%02d", local_time.hour,
              local_time.minute, local_time.second);
#endif
    // If the radio has no built-in battery, print input voltage
#ifdef CONFIG_BAT_NONE
    gfx_print(layout.top_pos, layout.top_font, TEXT_ALIGN_RIGHT,
              color_white,"%u.%uV", last_state.v_bat/1000, (last_state.v_bat % 1000) /100);
#else
    if(last_state.settings.showBatteryIcon) {
        // print battery icon on top bar, use 4 px padding
        uint16_t bat_width = CONFIG_SCREEN_WIDTH / 9;
        uint16_t bat_height = layout.top_h - (layout.status_v_pad * 2);
        point_t bat_pos = {CONFIG_SCREEN_WIDTH - bat_width - layout.horizontal_pad,
                        layout.status_v_pad};
        gfx_drawBattery(bat_pos, bat_width, bat_height, last_state.charge);
    } else {
        // print the battery percentage
        point_t bat_pos = {layout.top_pos.x, layout.top_pos.y - 2};
        gfx_print(bat_pos , FONT_SIZE_6PT, TEXT_ALIGN_RIGHT,
        color_white,"%d%%", last_state.charge);
    }
#endif
    point_t icon_pos = layout.top_pos;
#ifndef N8_COLOR_DISPLAY
    icon_pos.x += 8;
#endif
    if (ui_state->input_locked == true)
      icon_pos = gfx_drawSymbol(icon_pos, layout.top_symbol_size,
                                TEXT_ALIGN_LEFT, color_white, SYMBOL_LOCK);
#ifdef CONFIG_MESSAGES
    if (messages_countUnread() > 0)
      gfx_drawSymbol(icon_pos, layout.top_symbol_size, TEXT_ALIGN_LEFT,
                     color_white, SYMBOL_MAIL);
#endif
}

void _ui_drawBankChannel()
{
    // Print Bank number, channel number and Channel name
    uint16_t b = (last_state.bank_enabled) ? last_state.bank : 0;
    gfx_print(layout.line1_pos, layout.line1_font, TEXT_ALIGN_CENTER,
              color_white, "%01d-%03d: %.12s",
              b, last_state.channel_index + 1, last_state.channel.name);
}

const char* _ui_getToneEnabledString(bool tone_tx_enable, bool tone_rx_enable,
        bool use_abbreviation)
{
    const char *strings[2][4] = {
        {
            currentLanguage->None,
            currentLanguage->Encode,
            currentLanguage->Decode,
            currentLanguage->Both,
        }, {
            "N",
            "T",
            "R",
            "B"
        }
    };


    uint8_t index = (tone_rx_enable << 1) | (tone_tx_enable);
    return strings[use_abbreviation][index];
}

void _ui_drawModeInfo(ui_state_t* ui_state)
{
    char bw_str[8] = { 0 };

    switch(last_state.channel.mode)
    {
        case OPMODE_FM:

            // Get Bandwidth string
            if(last_state.channel.bandwidth == BW_12_5)
                sniprintf(bw_str, 8, "NFM");
            else if(last_state.channel.bandwidth == BW_25)
                sniprintf(bw_str, 8, "FM");

            // Get encdec string
            bool tone_tx_enable = last_state.channel.fm.txToneEn;
            bool tone_rx_enable = last_state.channel.fm.rxToneEn;
            // Print Bandwidth, Tone and encdec info
            if (tone_tx_enable || tone_rx_enable)
            {
                uint16_t tone = ctcss_tone[last_state.channel.fm.txTone];
                gfx_print(layout.line2_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                          N8_MODE_COLOR, "%s %d.%d %s", bw_str, (tone / 10),
                          (tone % 10), _ui_getToneEnabledString(tone_tx_enable, tone_rx_enable, true));
            }
            else
            {
#ifdef N8_COLOR_DISPLAY
                gfx_print(layout.line2_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                          N8_MODE_COLOR, "%s", bw_str );
#else
                // N8: Betriebsart als invertierte Pille
                uint16_t h = gfx_getFontHeight(layout.line2_font) + 3;
                uint16_t w = n8_pillWidth(h, layout.line2_font, bw_str);
                n8_pill((CONFIG_SCREEN_WIDTH - w) / 2,
                        layout.line2_pos.y - h + 2, h, layout.line2_font,
                        color_white, color_black, bw_str);
#endif
            }
            break;

        case OPMODE_DMR:
            // Print talkgroup
            gfx_print(layout.line2_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                    N8_MODE_COLOR, "DMR TG%s", "");
            break;

        #ifdef CONFIG_M17
        case OPMODE_M17:
        {
            // Print M17 Destination ID on line 3 of 3
            rtxStatus_t rtxStatus = *rtx_getStatus();

            if(rtxStatus.lsfOk)
            {
                // Destination address
                gfx_drawSymbol(layout.line2_pos, layout.line2_symbol_size, TEXT_ALIGN_LEFT,
                               color_white, SYMBOL_CALL_RECEIVED);

                gfx_print(layout.line2_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                          color_white, "%s", rtxStatus.M17_dst);

                // Source address
                gfx_drawSymbol(layout.line1_pos, layout.line1_symbol_size, TEXT_ALIGN_LEFT,
                               color_white, SYMBOL_CALL_MADE);

                gfx_print(layout.line1_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                          color_white, "%s", rtxStatus.M17_src);

                // RF link (if present)
                if(rtxStatus.M17_link[0] != '\0')
                {
                    gfx_drawSymbol(layout.line4_pos, layout.line3_symbol_size, TEXT_ALIGN_LEFT,
                                   color_white, SYMBOL_ACCESS_POINT);

                    gfx_print(layout.line4_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                              color_white, "%s", rtxStatus.M17_link);
                }

                // Meta text (if present)
                if(rtxStatus.M17_meta_text[0] != '\0')
                {
                    char msg[14];
                    
                    // Always display current position
                    scrollTextPeek(rtxStatus.M17_meta_text, msg, sizeof(msg),
                                   ui_state->m17_meta_text_scroll_position);
                    // Only advance scroll every 100ms
                    long long now = getTick();
                    if(now - ui_state->m17_meta_text_last_scroll_tick >= 100)
                    {
                        scrollTextAdvance(rtxStatus.M17_meta_text, sizeof(msg),
                                          &ui_state->m17_meta_text_scroll_position);
                        ui_state->m17_meta_text_last_scroll_tick = now;
                    }
                    gfx_print(layout.line3_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                              color_white, "%s", msg);
                }
                // Reflector (if present)
                else if(rtxStatus.M17_refl[0] != '\0')
                {                    
                    gfx_drawSymbol(layout.line3_pos, layout.line4_symbol_size, TEXT_ALIGN_LEFT,
                                   color_white, SYMBOL_NETWORK);

                    gfx_print(layout.line3_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                              color_white, "%s", rtxStatus.M17_refl);
                }
                
                // Reset scroll position when meta text becomes empty
                if(rtxStatus.M17_meta_text[0] == '\0')
                {
                    ui_state->m17_meta_text_scroll_position = 0;
                }
            }
            else
            {
                const char *dst = NULL;
                if(ui_state->edit_mode)
                {
                    dst = ui_state->new_callsign;
                }
                else
                {
                    if(strnlen(rtxStatus.destination_address, 10) == 0)
                        dst = currentLanguage->broadcast;
                    else
                        dst = rtxStatus.destination_address;
                }

                gfx_print(layout.line2_pos, layout.line2_font, TEXT_ALIGN_CENTER,
                          color_white, "M17 #%s", dst);
            }
            break;
        }
        #endif
    }
}

void _ui_drawFrequency()
{
    freq_t freq = platform_getPttStatus() ? last_state.channel.tx_frequency
                                          : last_state.channel.rx_frequency;

    char freq_str[16] = {0};
    sniprintf(freq_str, sizeof(freq_str), "%03lu.%05lu",
              (freq / 1000000lu), (freq % 1000000lu) / 10);

    size_t len = strlen(freq_str);
    char main_str[16] = {0};
    char small_str[3] = {0};
    strncpy(main_str, freq_str, len - 2);
    strncpy(small_str, freq_str + len - 2, 2);

    fontSize_t small_font = FONT_SIZE_5PT;
    if (layout.line3_large_font > FONT_SIZE_6PT)
    {
        small_font = (fontSize_t)(layout.line3_large_font - 2);
    }

    uint16_t main_width = gfx_getTextWidth(layout.line3_large_font, main_str);
    uint16_t small_width = gfx_getTextWidth(small_font, small_str);
    uint16_t total_width = main_width + small_width;
    int16_t start_x = (CONFIG_SCREEN_WIDTH - total_width) / 2;

    point_t main_pos = { (uint16_t)start_x, layout.line3_large_pos.y };
    gfx_print(main_pos, layout.line3_large_font, TEXT_ALIGN_LEFT,
              color_white, "%s", main_str);

    point_t small_pos = { (uint16_t)(start_x + main_width), layout.line3_large_pos.y };
    gfx_print(small_pos, small_font, TEXT_ALIGN_LEFT,
              color_white, "%s", small_str);
}

void _ui_drawVFOMiddleInput(ui_state_t* ui_state)
{
    // Add inserted number to string, skipping "Rx: "/"Tx: " and "."
    uint8_t insert_pos = ui_state->input_position + 3;
    if(ui_state->input_position > 3) insert_pos += 1;
    char input_char = ui_state->input_number + '0';

    if(ui_state->input_set == SET_RX)
    {
        if(ui_state->input_position == 0)
        {
            gfx_print(layout.line2_pos, layout.input_font, TEXT_ALIGN_CENTER,
                      color_white, ">Rx:%03lu.%04lu",
                      (unsigned long)ui_state->new_rx_frequency/1000000,
                      (unsigned long)(ui_state->new_rx_frequency%1000000)/100);
        }
        else
        {
            // Replace Rx frequency with underscorses
            if(ui_state->input_position == 1)
                strcpy(ui_state->new_rx_freq_buf, ">Rx:___.____");
            ui_state->new_rx_freq_buf[insert_pos] = input_char;
            gfx_print(layout.line2_pos, layout.input_font, TEXT_ALIGN_CENTER,
                      color_white, ui_state->new_rx_freq_buf);
        }
        gfx_print(layout.line3_large_pos, layout.input_font, TEXT_ALIGN_CENTER,
                  color_white, " Tx:%03lu.%04lu",
                  (unsigned long)last_state.channel.tx_frequency/1000000,
                  (unsigned long)(last_state.channel.tx_frequency%1000000)/100);
    }
    else if(ui_state->input_set == SET_TX)
    {
        gfx_print(layout.line2_pos, layout.input_font, TEXT_ALIGN_CENTER,
                  color_white, " Rx:%03lu.%04lu",
                  (unsigned long)ui_state->new_rx_frequency/1000000,
                  (unsigned long)(ui_state->new_rx_frequency%1000000)/100);
        // Replace Rx frequency with underscorses
        if(ui_state->input_position == 0)
        {
            gfx_print(layout.line3_large_pos, layout.input_font, TEXT_ALIGN_CENTER,
                      color_white, ">Tx:%03lu.%04lu",
                      (unsigned long)ui_state->new_rx_frequency/1000000,
                      (unsigned long)(ui_state->new_rx_frequency%1000000)/100);
        }
        else
        {
            if(ui_state->input_position == 1)
                strcpy(ui_state->new_tx_freq_buf, ">Tx:___.____");
            ui_state->new_tx_freq_buf[insert_pos] = input_char;
            gfx_print(layout.line3_large_pos, layout.input_font, TEXT_ALIGN_CENTER,
                      color_white, ui_state->new_tx_freq_buf);
        }
    }
}

void _ui_drawMainBottom()
{
    // Squelch bar
    rssi_t   rssi = last_state.rssi;
    uint8_t  squelch = last_state.settings.sqlLevel;
    uint8_t  volume = last_state.volume;
    uint16_t meter_width = CONFIG_SCREEN_WIDTH - 2 * layout.horizontal_pad;
    uint16_t meter_height = layout.bottom_h;
    point_t meter_pos = { layout.horizontal_pad,
                          CONFIG_SCREEN_HEIGHT - meter_height - layout.bottom_pad};
    uint8_t mic_level = platform_getMicLevel();
    switch(last_state.channel.mode)
    {
        case OPMODE_FM:
            gfx_drawSmeter(meter_pos,
                           meter_width,
                           meter_height,
                           rssi,
                           squelch,
                           volume,
                           true,
                           yellow_fab413);
            break;
        case OPMODE_DMR:
            gfx_drawSmeterLevel(meter_pos,
                                meter_width,
                                meter_height,
                                rssi,
                                mic_level,
                                volume,
                                true);
            break;
        #ifdef CONFIG_M17
        case OPMODE_M17:
            gfx_drawSmeterLevel(meter_pos,
                                meter_width,
                                meter_height,
                                rssi,
                                mic_level,
                                volume,
                                true);
            break;
        #endif
    }
}


/*
 * N8: Hauptbild im N8-Design.
 *
 * Farbdisplay (160x128): Glas-Kopfzeile mit Mondsichel, Pillen fuer Betriebsart
 * und Kanal, Frequenz auf einer Glas-Karte und ein S-Meter mit Farbverlauf
 * (N8-Blau, Gruen ab S9, Bernstein und Rot darueber), Squelch-Marke und
 * Spitzenwert. Schwarz-Weiss (128x64): Betriebsart als invertierte Pille,
 * sonst wie gehabt.
 */
#ifdef N8_COLOR_DISPLAY
static const color_t n8_pillBlue  = { 0x5a, 0xc8, 0xfa, 70 };
static const color_t n8_pillGrey  = { 0x9f, 0xb3, 0xc8, 40 };
static const color_t n8_pillGreen = { 0x30, 0xd1, 0x58, 70 };
static const color_t n8_pillRed   = { 0xff, 0x45, 0x3a, 90 };
static const color_t n8_amber     = { 0xff, 0xd6, 0x0a, 255 };
static const color_t n8_green     = { 0x30, 0xd1, 0x58, 255 };
static const color_t n8_red       = { 0xff, 0x45, 0x3a, 255 };
static const color_t n8_dim       = { 0x9f, 0xb3, 0xc8, 255 };
#endif

static inline void n8_modeString(char *buf, size_t len)
{
    switch (last_state.channel.mode) {
        case OPMODE_FM:
            sniprintf(buf, len, "%s",
                      (last_state.channel.bandwidth == BW_12_5) ? "NFM" : "FM");
            break;
        case OPMODE_DMR:
            sniprintf(buf, len, "DMR");
            break;
        default:
            sniprintf(buf, len, "M17");
            break;
    }
}

static inline bool n8_m17Busy(void)
{
#ifdef CONFIG_M17
    rtxStatus_t status = *rtx_getStatus();
    return (status.opMode == OPMODE_M17) && status.lsfOk;
#else
    return false;
#endif
}

#ifdef N8_COLOR_DISPLAY

#define N8_W        CONFIG_SCREEN_WIDTH
#define N8_PILL_Y   20
#define N8_PILL_H   13
#define N8_NAME_Y   47
#define N8_FREQ_Y   52
#define N8_FREQ_H   32
#define N8_MTR_Y    88
#define N8_MTR_H    38

static void n8_drawTop(ui_state_t *ui_state)
{
    point_t n8pos = { 19, 12 };
    gfx_print(n8pos, FONT_SIZE_6PT, TEXT_ALIGN_LEFT, n8_accent, "N8");

#ifdef CONFIG_RTC
    datetime_t t = utcToLocalTime(last_state.time,
                                  last_state.settings.utc_timezone);
    point_t clk = { 0, 13 };
    gfx_print(clk, FONT_SIZE_8PT, TEXT_ALIGN_CENTER, color_white,
              "%02d:%02d", t.hour, t.minute);
#endif

#ifndef CONFIG_BAT_NONE
    /* Akku als kleine Pille mit Fuellstand */
    uint8_t pct = (last_state.charge > 100) ? 100 : last_state.charge;
    color_t fill = n8_green;
    if (pct < 30)
        fill = n8_red;
    else if (pct < 60)
        fill = n8_amber;
    const int16_t bx = N8_W - 30, by = 4;
    n8_drawRoundRect(bx, by, 22, 9, 3, n8_dim);
    n8_fillRoundRect(bx + 2, by + 2, (uint16_t)((18 * pct) / 100), 5, 2,
                     fill);
    point_t nub = { (int16_t)(bx + 22), (int16_t)(by + 3) };
    gfx_drawRect(nub, 2, 3, n8_dim, true);
#endif

    point_t icon = { 36, 13 };
    if (ui_state->input_locked)
        icon = gfx_drawSymbol(icon, SYMBOLS_SIZE_6PT, TEXT_ALIGN_LEFT,
                              n8_dim, SYMBOL_LOCK);
#ifdef CONFIG_MESSAGES
    if (messages_countUnread() > 0)
        gfx_drawSymbol(icon, SYMBOLS_SIZE_6PT, TEXT_ALIGN_LEFT, n8_accent,
                       SYMBOL_MAIL);
#endif
}

static void n8_drawPills(bool mem)
{
    char buf[24];
    int16_t x = 6;

    /* Senden: rote Pille, sonst Betriebsart in N8-Blau */
    bool tx = platform_getPttStatus();
    n8_modeString(buf, sizeof(buf));
    x += n8_pill(x, N8_PILL_Y, N8_PILL_H, FONT_SIZE_6PT,
                 tx ? n8_pillRed : n8_pillBlue, color_white, buf) + 4;

    if ((last_state.channel.mode == OPMODE_FM) &&
        (last_state.channel.fm.txToneEn || last_state.channel.fm.rxToneEn)) {
        uint16_t tone = ctcss_tone[last_state.channel.fm.txTone];
        sniprintf(buf, sizeof(buf), "%d.%d %s", tone / 10, tone % 10,
                  _ui_getToneEnabledString(last_state.channel.fm.txToneEn,
                                           last_state.channel.fm.rxToneEn,
                                           true));
        x += n8_pill(x, N8_PILL_Y, N8_PILL_H, FONT_SIZE_6PT, n8_pillGrey,
                     n8_dim, buf) + 4;
    }

    if (last_state.channel.mode == OPMODE_DMR) {
        sniprintf(buf, sizeof(buf), "TS%d CC%d",
                  last_state.channel.dmr.dmr_timeslot,
                  last_state.channel.dmr.rxColorCode);
        x += n8_pill(x, N8_PILL_Y, N8_PILL_H, FONT_SIZE_6PT, n8_pillGrey,
                     n8_dim, buf) + 4;
    }

    if (last_state.settings.n8_freifunk) {
        n8_pill(x, N8_PILL_Y, N8_PILL_H, FONT_SIZE_6PT, n8_pillGreen,
                color_white, "FF");
    }

    if (mem) {
        uint16_t b = (last_state.bank_enabled) ? last_state.bank : 0;
        if (b)
            sniprintf(buf, sizeof(buf), "%d-%03d", b,
                      last_state.channel_index + 1);
        else
            sniprintf(buf, sizeof(buf), "K%03d", last_state.channel_index + 1);
    } else {
        sniprintf(buf, sizeof(buf), "VFO");
    }
    uint16_t w = n8_pillWidth(N8_PILL_H, FONT_SIZE_6PT, buf);
    n8_pill(N8_W - 6 - w, N8_PILL_Y, N8_PILL_H, FONT_SIZE_6PT, n8_pillGrey,
            color_white, buf);
}

static void n8_drawName(bool mem)
{
    point_t p = { 0, N8_NAME_Y };
    if (mem)
        gfx_print(p, FONT_SIZE_8PT, TEXT_ALIGN_CENTER, color_white, "%.16s",
                  last_state.channel.name);
    else
        gfx_print(p, FONT_SIZE_6PT, TEXT_ALIGN_CENTER, n8_dim, "%s",
                  platform_getPttStatus() ? "Senden" : "Empfang");
}

static void n8_drawFreqCard(void)
{
    freq_t f = platform_getPttStatus() ? last_state.channel.tx_frequency
                                       : last_state.channel.rx_frequency;
    char big[12];
    char small[4];
    sniprintf(big, sizeof(big), "%lu.%03lu", (unsigned long)(f / 1000000lu),
              (unsigned long)((f % 1000000lu) / 1000));
    sniprintf(small, sizeof(small), "%02lu",
              (unsigned long)((f % 1000lu) / 10));

    n8_glassCard(4, N8_FREQ_Y, N8_W - 8, N8_FREQ_H, 8);

    uint16_t bw = gfx_getTextWidth(FONT_SIZE_16PT, big);
    uint16_t sw = gfx_getTextWidth(FONT_SIZE_10PT, small);
    int16_t x0 = (N8_W - (bw + sw + 2)) / 2;
    point_t bp = { x0, (int16_t)(N8_FREQ_Y + 26) };
    gfx_print(bp, FONT_SIZE_16PT, TEXT_ALIGN_LEFT, color_white, "%s", big);
    point_t sp = { (int16_t)(x0 + bw + 2), (int16_t)(N8_FREQ_Y + 26) };
    gfx_print(sp, FONT_SIZE_10PT, TEXT_ALIGN_LEFT, n8_accent, "%s", small);
    point_t mp = { (int16_t)(x0 + bw + 2), (int16_t)(N8_FREQ_Y + 12) };
    gfx_print(mp, FONT_SIZE_5PT, TEXT_ALIGN_LEFT, n8_dim, "MHz");
}

void _ui_n8DrawMeterCard(void)
{
    const int16_t tx = 12;
    const uint16_t tw = N8_W - 24;
    const int16_t ty = N8_MTR_Y + 16;
    const uint16_t th = 8;
    char buf[12];

    n8_glassCard(4, N8_MTR_Y, N8_W - 8, N8_MTR_H, 8);

    /* Kopf: S-Stufe und dBm */
    rssi_t dbm = n8_smeterDbm();
    n8_sText(buf, sizeof(buf), dbm);
    point_t sp = { tx - 2, (int16_t)(N8_MTR_Y + 10) };
    gfx_print(sp, FONT_SIZE_8PT, TEXT_ALIGN_LEFT,
              (dbm >= -73) ? n8_green : n8_accent, "%s", buf);
    sniprintf(buf, sizeof(buf), "%d dBm", (int)dbm);
    uint16_t dw = gfx_getTextWidth(FONT_SIZE_6PT, buf);
    point_t dp2 = { (int16_t)(tx + tw - dw + 2), (int16_t)(N8_MTR_Y + 10) };
    gfx_print(dp2, FONT_SIZE_6PT, TEXT_ALIGN_LEFT, n8_dim, "%s", buf);

    /* Spur */
    static const color_t track = { 255, 255, 255, 26 };
    n8_fillRoundRect(tx, ty, tw, th, th / 2, track);

    /* Fuellung mit Farbverlauf, Enden abgerundet */
    uint16_t fw = n8_smeterWidth(tw);
    for (uint16_t i = 0; i < fw; i++) {
        color_t c = n8_meterColor(i, tw);
        uint8_t inset = 0;
        if (i < 2)
            inset = 2 - i;
        if ((fw > 4) && (i >= fw - 2))
            inset = 1 + (i - (fw - 2));
        point_t a = { (int16_t)(tx + i), (int16_t)(ty + inset) };
        point_t b = { (int16_t)(tx + i), (int16_t)(ty + th - 1 - inset) };
        gfx_drawLine(a, b, c);
    }
    /* weicher Glanz oben */
    if (fw > 4) {
        static const color_t gloss = { 255, 255, 255, 60 };
        point_t a = { (int16_t)(tx + 2), (int16_t)(ty + 1) };
        point_t b = { (int16_t)(tx + fw - 3), (int16_t)(ty + 1) };
        gfx_drawLine(a, b, gloss);
    }

    /* Spitzenwert */
    uint16_t pk = n8_smeterPeak(tw);
    if (pk > 0) {
        point_t a = { (int16_t)(tx + pk), (int16_t)(ty - 1) };
        point_t b = { (int16_t)(tx + pk), (int16_t)(ty + th) };
        gfx_drawLine(a, b, color_white);
    }

    if (last_state.channel.mode == OPMODE_FM) {
        /* Squelch-Marke: kleines Dreieck ueber der Spur */
        uint8_t sql = last_state.settings.sqlLevel;
        if (sql > SLEVEL_MAX)
            sql = SLEVEL_MAX;
        int16_t sx = tx + (int16_t)((sql * (tw - 1)) / SLEVEL_MAX);
        for (int16_t r = 0; r < 3; r++) {
            point_t a = { (int16_t)(sx - r), (int16_t)(ty - 1 - r) };
            point_t b = { (int16_t)(sx + r), (int16_t)(ty - 1 - r) };
            gfx_drawLine(a, b, n8_amber);
        }
    } else {
        /* Mikrofonpegel als duenne Linie unter der Spur */
        uint16_t lw = (tw * platform_getMicLevel()) / 255;
        point_t a = { tx, (int16_t)(ty + th + 1) };
        point_t b = { (int16_t)(tx + lw), (int16_t)(ty + th + 1) };
        if (lw > 0)
            gfx_drawLine(a, b, n8_green);
    }

    /* Skala */
    static const uint8_t marks[] = { 1, 3, 5, 7, 9, 10, 11 };
    for (uint8_t i = 0; i < ARRAY_SIZE(marks); i++) {
        uint8_t m = marks[i];
        int16_t mx = tx + (int16_t)((m * (tw - 1)) / 11);
        color_t c = n8_dim;
        if (m == 9)
            c = n8_green;
        else if (m == 10)
            c = n8_amber;
        else if (m == 11)
            c = n8_red;
        point_t tk = { mx, (int16_t)(ty + th + 3) };
        gfx_setPixel(tk, c);
        if (m == 10)
            continue;
        const char *lbl = (m == 11) ? "+20" : NULL;
        char nb[4];
        if (lbl == NULL) {
            sniprintf(nb, sizeof(nb), "%d", m);
            lbl = nb;
        }
        uint16_t lw = gfx_getTextWidth(FONT_SIZE_5PT, lbl);
        point_t lp = { (int16_t)(mx - lw / 2), (int16_t)(N8_MTR_Y + N8_MTR_H - 3) };
        if (lp.x + lw > tx + tw + 2)
            lp.x = tx + tw + 2 - lw;
        gfx_print(lp, FONT_SIZE_5PT, TEXT_ALIGN_LEFT, c, "%s", lbl);
    }

    /* Lautstaerke: feine Linie am unteren Kartenrand */
    uint16_t vw = ((N8_W - 24) * last_state.volume) / 255;
    if (vw > 0) {
        static const color_t vol = { 0x5a, 0xc8, 0xfa, 110 };
        point_t a = { 12, (int16_t)(N8_MTR_Y + N8_MTR_H - 2) };
        point_t b = { (int16_t)(12 + vw), (int16_t)(N8_MTR_Y + N8_MTR_H - 2) };
        gfx_drawLine(a, b, vol);
    }
}

#ifdef CONFIG_DMR
/*
 * N8: DMR-Testanzeige. Unter den Pillen eine Diagnosezeile (Ereignis 0x82,
 * Rahmentyp 0x51, Farbcode 0x52, FEC-Fehler, Bursts, Sprachquelle), bei
 * einem Ruf statt der Frequenz eine Karte mit Ziel und Quelle.
 */
static void n8_drawDmrDiag(const rtxStatus_t *st)
{
    static const char srcSel[] = { '?', 'V', 'R' };
    point_t p = { 6, N8_NAME_Y };
    gfx_print(p, FONT_SIZE_5PT, TEXT_ALIGN_LEFT, n8_dim,
              "%02X %02X %02X %02X E%d B%u %c", st->dmrReg[0], st->dmrReg[1],
              st->dmrReg[2], st->dmrReg[3], st->dmrErr, st->dmrBursts,
              srcSel[(st->dmrSrcSel < 3) ? st->dmrSrcSel : 0]);
}

static void n8_drawDmrCall(const rtxStatus_t *st)
{
    n8_glassCard(4, N8_FREQ_Y, N8_W - 8, N8_FREQ_H, 8);

    /* gruener Punkt: Empfang laeuft */
    n8_fillRoundRect(11, N8_FREQ_Y + 7, 6, 6, 3, n8_green);

    char dst[20];
    if (st->dmrDst == 0)
        sniprintf(dst, sizeof(dst), "DMR-Sprache");
    else
        sniprintf(dst, sizeof(dst), "%s %lu", st->dmrPrivate ? "PC" : "TG",
                  (unsigned long)st->dmrDst);

    char ts[6];
    sniprintf(ts, sizeof(ts), "TS%d", st->dmrTimeslot);
    uint16_t tw = gfx_getTextWidth(FONT_SIZE_6PT, ts);

    /* Ziel in 10 pt, wenn es neben "TSx" passt, sonst kleiner */
    fontSize_t df = FONT_SIZE_10PT;
    if (gfx_getTextWidth(df, dst) > (N8_W - 12 - tw - 4 - 21))
        df = FONT_SIZE_8PT;
    point_t tp = { 21, (int16_t)(N8_FREQ_Y + 14) };
    gfx_print(tp, df, TEXT_ALIGN_LEFT, n8_accent, "%s", dst);
    point_t sp = { (int16_t)(N8_W - 12 - tw), (int16_t)(N8_FREQ_Y + 12) };
    gfx_print(sp, FONT_SIZE_6PT, TEXT_ALIGN_LEFT, n8_dim, "%s", ts);

    point_t ip = { 12, (int16_t)(N8_FREQ_Y + 27) };
    if (st->dmrSrc != 0)
        gfx_print(ip, FONT_SIZE_8PT, TEXT_ALIGN_LEFT, color_white, "von %lu",
                  (unsigned long)st->dmrSrc);
    else
        gfx_print(ip, FONT_SIZE_8PT, TEXT_ALIGN_LEFT, n8_dim, "Spaeteinstieg");
}
#endif

static void n8_drawMain(ui_state_t *ui_state, bool mem)
{
    gfx_clearScreen();
    n8_drawTop(ui_state);
    if (n8_m17Busy()) {
        _ui_drawModeInfo(ui_state);
    }
#ifdef CONFIG_DMR
    else if (last_state.channel.mode == OPMODE_DMR) {
        rtxStatus_t st = *rtx_getStatus();
        n8_drawPills(mem);
        n8_drawDmrDiag(&st);
        if (st.dmrCall && (st.opMode == OPMODE_DMR))
            n8_drawDmrCall(&st);
        else
            n8_drawFreqCard();
    }
#endif
    else {
        n8_drawPills(mem);
        n8_drawName(mem);
        n8_drawFreqCard();
    }
    _ui_n8DrawMeterCard();
}

#endif /* N8_COLOR_DISPLAY */

void _ui_drawMainVFO(ui_state_t* ui_state)
{
#ifdef N8_COLOR_DISPLAY
    n8_drawMain(ui_state, false);
    return;
#endif
    gfx_clearScreen();
    _ui_drawMainTop(ui_state);
    _ui_drawModeInfo(ui_state);

    #ifdef CONFIG_M17
    // Show VFO frequency if the OpMode is not M17 or there is no valid LSF data
    rtxStatus_t status = *rtx_getStatus();
    if((status.opMode != OPMODE_M17) || (status.lsfOk == false))
    #endif
        _ui_drawFrequency();

    _ui_drawMainBottom();
}

void _ui_drawMainVFOInput(ui_state_t* ui_state)
{
    gfx_clearScreen();
    _ui_drawMainTop(ui_state);
    _ui_drawVFOMiddleInput(ui_state);
    _ui_drawMainBottom();
}

void _ui_drawMainMEM(ui_state_t* ui_state)
{
#ifdef N8_COLOR_DISPLAY
    n8_drawMain(ui_state, true);
    return;
#endif
    gfx_clearScreen();
    _ui_drawMainTop(ui_state);
    _ui_drawModeInfo(ui_state);

    #ifdef CONFIG_M17
    // Show channel data if the OpMode is not M17 or there is no valid LSF data
    rtxStatus_t status = *rtx_getStatus();
    if((status.opMode != OPMODE_M17) || (status.lsfOk == false))
    #endif
    {
        _ui_drawBankChannel();
        _ui_drawFrequency();
    }

    _ui_drawMainBottom();
}
