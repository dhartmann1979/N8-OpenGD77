# Roadmap

| Phase | Inhalt | Status |
|---|---|---|
| 1 | Repo-Struktur, Firmware-Import, CI-Builds für GD-77, GD-77S, DM-1801, RD-5R | erledigt (v0.1.0) |
| 2 | N8-CPS (Tauri/Rust) für Windows, macOS, Linux auf x64 und arm64: Codeplug lesen/schreiben, Firmware flashen mit lokalem Codec-Einbau | erledigt (v0.1.0), Codeplug-Editor folgt |
| 3 | Firmware-Releases je Gerät, STM32-Geräte mit OpenRTX | erledigt (v0.1.0), TYT-Flashen im CPS folgt |
| 4 | Fehlerbehebung: Compiler-Warnungen (erledigt in v0.1.1), statische Analyse, bekannte Upstream-Bugs | in Arbeit |
| 5 | N8-Design: Splash/Boot-Logo, Farben und Glas-Look im CPS | geplant |

## N8-DMR-RTX (eigene N8-Firmware, ab v0.4.0)

Neue Firmware auf OpenRTX-Basis (GPL-3.0) ohne OpenGD77-Code, mit dem freien N8-Vocoder für DMR.
Fahrplan und Stand: [firmware/N8-DMR-RTX.md](../firmware/N8-DMR-RTX.md).

1. ✓ Fundament: N8-Design, deutsche Menüs, flüssiges S-Meter, Freifunk-Sperre, CI (v0.4.0, nur FM)
   ✓ Retevis RT3S (MD-UV380/390) mit GPS und N8-Farbdesign (v0.4.2, nur FM)
2. Weitere Geräte: DM-1801A, RD-5R, GD-77S
3. DMR-Empfang mit N8-Vocoder-Decoder
4. DMR-Senden mit N8-Vocoder-Encoder, DMR-APRS inband (Embedded-LC) und an TG/Privatruf
5. Kompakter Codeplug und volle CPS-Unterstützung
6. STM32-Geräte mit DMR
