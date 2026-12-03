/*
 * N8-DMR-RTX – fluessiges S-Meter
 *
 * Der Empfangspegel wird alle 33 ms abgetastet und wie ein analoges
 * Zeigerinstrument gedaempft: schneller Anstieg, weicher Abfall und ein
 * Spitzenwert, der kurz stehen bleibt und dann langsam faellt. Die Anzeige
 * rechnet in 1/256 dB und mit stufenloser S-Skala statt ganzer S-Stufen.
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef N8_SMETER_H
#define N8_SMETER_H

#include <stdbool.h>
#include <stdint.h>
#include "core/datatypes.h"

#ifdef __cplusplus
extern "C" {
#endif

/** Abtastintervall des S-Meters in Millisekunden (ca. 30 Bilder/s). */
#define N8_SMETER_PERIOD_MS 33

/**
 * Neuen Messwert einspeisen. Liefert true, wenn sich die Anzeige sichtbar
 * veraendert hat und neu gezeichnet werden sollte.
 */
bool n8_smeterUpdate(rssi_t rssi, long long nowMs);

/** Sofort auf einen Wert setzen, z. B. nach Kanalwechsel oder Senden. */
void n8_smeterReset(rssi_t rssi);

/** Balkenbreite in Pixeln fuer eine Skala der Breite width. */
uint16_t n8_smeterWidth(uint16_t width);

/** Position der Spitzenwert-Marke in Pixeln (0 = keine Marke). */
uint16_t n8_smeterPeak(uint16_t width);

/** Gedaempfter Pegel in dBm, gerundet. */
rssi_t n8_smeterDbm(void);

#ifdef __cplusplus
}
#endif

#endif /* N8_SMETER_H */
