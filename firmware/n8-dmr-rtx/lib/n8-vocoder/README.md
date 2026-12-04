# N8-Vocoder MCU

AMBE+2-Halbraten-Vocoder (DMR) als eigenständige Bibliothek für kleine Mikrocontroller (Cortex-M4F). Kein Heap,
kein OS-Bezug, schmale C-Schnittstelle (`include/n8vocoder.h`). Die Bibliothek hängt nicht von OpenGD77 ab und ist
für eine eigene Firmware auf OpenRTX-Basis (ebenfalls GPL-3.0) gedacht.

**Lizenz: GPL-3.0-or-later** (siehe `LICENSE`). Herkunft: `third_party/n8schicht-vocoder` aus N8Crosslink
(DroidStar-/halfrate-Fork), Stand `UPSTREAM_COMMIT`.

> Achtung: Nicht mit OpenGD77 (BSD-3 bzw. GPLv2 plus Klausel „keine kommerzielle Nutzung“) zusammen ausliefern.
> Die beiden Lizenzen vertragen sich nicht. Ein OpenGD77-Abbild mit dieser Bibliothek (`VOCODER=n8` in
> `firmware/build.sh`) ist nur zum Selbstbauen und darf nicht weitergegeben werden.

## Schnittstelle

| Aufruf | Zweck |
|---|---|
| `n8v_encode(pcm[160], frame9)` | 20 ms Audio (8 kHz, s16) zu 72-Bit-Luftrahmen (FEC, Interleave, 9 Byte) |
| `n8v_encode_bits(pcm[160], bits49)` | dasselbe ohne FEC, 49 Bits je ein Byte |
| `n8v_decode(frame9, pcm[160])` | Luftrahmen zu Audio, Ergebnis `N8V_VOICE`, `N8V_ERASED` oder `N8V_TONE` |
| `n8v_decode_bits(bits49, pcm[160])` | dasselbe ohne FEC |
| `n8v_pack` / `n8v_unpack` | 49 Bits und Luftrahmen ineinander umrechnen |
| `n8v_encoder_init` / `n8v_decoder_init` / `n8v_reset` | neu anfangen |
| `n8v_stack_unused`, `n8v_ram_bytes`, `n8v_version` | Diagnose |

- Der Encoder schaut 40 ms voraus: Der Rahmen, den ein Aufruf liefert, gehört zum Audio von zwei Aufrufen davor
  (`N8V_ENCODER_DELAY`).
- Encoder und Decoder teilen sich einen Zustandspuffer. Ein Funkgerät sendet und empfängt nie gleichzeitig.
- Jeder Aufruf läuft auf dem eigenen Stack der Bibliothek (Standard 12 KB). Kommt ein zweiter Aufruf aus einer anderen
  Task dazwischen, wird er abgewiesen (Rückgabe -1, Stille bzw. Nullrahmen). Aus einer Task aufrufen.
- Bitreihenfolge und Luftrahmen sind identisch mit dem, was der HR-C6000 (GD-77 & Co.) sendet und empfängt
  (mit 20.000 Zufallsrahmen gegen OpenGD77 geprüft).

Die Schnittstelle ist C. Die Implementierung ist C++17 ohne Ausnahmen, RTTI und Heap.
Bauen mit `-std=c++17 -fno-exceptions -fno-rtti -fno-threadsafe-statics -fno-tree-loop-distribute-patterns
-O2 -DN8_FIT_DECIMATE=16`.

Speicherorte lassen sich per Makro setzen: `N8V_STATE_SECTION`, `N8V_HISTORY_SECTION`, `N8V_STACK_SECTION`,
`N8V_STACK_BYTES`. `N8V_MK22` legt die Encoder-Historie in den unteren RAM-Block des MK22.

## Messwerte (gegenüber dem Original in N8Crosslink)

Gemessen mit QEMU (Cortex-M4, Befehlszählung) und PESQ-NB auf 15 Testdateien (Deutsch, Englisch, Ziffern).

| | Original | N8-Vocoder MCU |
|---|---|---|
| Flash | ca. 456 KB | ca. 103 KB |
| RAM Encoder | ca. 565 KB | 48 KB (Zustand 17,7 KB, Historie 17,9 KB, Stack 12 KB) |
| Encoder, Befehle je Rahmen | 3,66 Mio. | 1,44 Mio. (max. 1,57 Mio.) |
| Decoder, Befehle je Rahmen | 1,37 Mio. | 0,45 Mio. (max. 0,83 Mio.) |
| Stack belegt | – | Encoder ca. 9,8 KB, Decoder ca. 7,5 KB |
| PESQ-NB | 2,894 | 2,896 |

Bei 120 MHz und 1,2 bis 1,5 Takten je Befehl braucht der Decoder etwa ein Viertel der Echtzeit, der Encoder etwa
70 bis 90 %. Die echten Takte müssen auf Hardware gemessen werden.

## Was geändert wurde

- **Decoder ohne `double`**: Der M4 rechnet nur einfache Genauigkeit in Hardware. Die Umrechnungen sind bitgenau
  ersetzt (gleiche Ausgabe wie das Original).
- **Pitch-Netz**: Erste Schicht strukturell beschnitten (95 % der Eingänge entfernt, 92 behalten), int4 je Zeile,
  Skalarprodukte mit SMLAD. Statt 290 KB nur noch wenige KB.
- **Analysefenster**: Die Gewichte je Harmonischer werden zur Laufzeit gerechnet statt in 2 × 163 KB Tabellen. Eine
  gemeinsame Bin-Tabelle (`analysis_bins.cc`) reicht für beide Fenster.
- **Formbasis** wird je Harmonischenzahl bei Bedarf gebaut (statt 144 KB für alle).
- **Pitch-Tracker**: Übergänge nach Abstand (120 statt 14.400 Werte), Viterbi-Suche exakt beschnitten.
- **Fit-Kosten dezimiert** (`N8_FIT_DECIMATE=16`): gerade Pitches exakt, ungerade interpoliert, die 16 besten
  ungeraden danach exakt.
- **Tabellen**: Viertelwellen-Kosinus, gepackte inverse DCT.
- **Formsuche** mit Strahlbreite 2 (PESQ -0,01, etwa 15 % weniger Rechenzeit).

## Testen auf dem PC

```
make -C test
./test/roundtrip eingabe.raw ausgabe.raw [ausgabe.bits]
```

`eingabe.raw` ist 8 kHz, 16 Bit, mono. Der Test kodiert, prüft `n8v_pack`/`n8v_unpack` und den Bit-Pfad des
Decoders und schreibt das dekodierte Audio passend zur Eingabe.

## Werkzeuge

- `tools/mknet_fw.py <Prozent> <Bits> <Ausgabeordner>` erzeugt `n8_pitch_net.h/.cc` aus dem Original-Netz
  (`N8V_PITCH_NET_SRC=…/enc_pitch_net.cc`). Der Stand hier: `mknet_fw.py 95 4 src`.
- `tools/genbins.cc` erzeugt `analysis_bins.cc`. Es braucht die Original-`analysis.h/.cc` aus N8Crosslink, weil
  dort die Fenstertabellen noch vollständig sind.
