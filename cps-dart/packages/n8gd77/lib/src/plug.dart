/// Inhalt des Codeplugs: Kanäle, Zonen, Kontakte, RX-Gruppen, Rufzeichen und DMR-ID.
///
/// Layouts nach `firmware/opengd77/source/functions/codeplug.c`. Beim Zurückschreiben werden nur
/// die bekannten Felder geändert, alle anderen Bytes der Vorlage bleiben erhalten.
library;

import 'dart:typed_data';

import 'codeplug_layout.dart';
import 'freifunk.dart' as freifunk;

const channelsMax = 1024;
const channelSize = 56;
const channelsPerBank = 128;
const zonesMax = 68;
const zoneChannels = 80;
const contactsMax = 1024;
const rxGroupsMax = 76;
const rxGroupContacts = 32;

const _addrSettings = 0xE0;
const _addrChannelHeaderEeprom = 0x3780;
const _addrChannelEeprom = 0x3790;
const _addrChannelHeaderFlash = 0x7B1B0 - flashOffset;
const _bankStride = channelsPerBank * channelSize + 16;
const _addrZoneInuse = 0x8010;
const _zoneInuseSize = 32;
const _addrZoneList = 0x8030;
const _zoneSize = 16 + 2 * zoneChannels;
const _zoneSizeLegacy = 16 + 2 * 16;
const _addrContacts = 0x87620 - flashOffset;
const _contactSize = 24;
const _addrRxGroupLen = 0x8D620 - flashOffset;
const _addrRxGroup = 0x8D6A0 - flashOffset;
const _rxGroupSize = 80;
const _freqMaxHz = 999999990;

const powerLevels = ['50 mW', '250 mW', '500 mW', '750 mW', '1 W', '2 W', '3 W', '4 W', '5 W', '5 W+'];
const powerMw = [0, 50, 250, 500, 750, 1000, 2000, 3000, 4000, 5000, 5000];

enum Mode { fm, dmr }

enum CallType { group, private, all }

class Channel {
  int number;
  String name;
  int rxHz;
  int txHz;
  Mode mode;

  /// 0 = Grundeinstellung des Geräts, 1..10 = 50 mW .. 5 W+
  int power;
  bool wide;
  bool rxOnly;

  /// CTCSS/DCS: "" = aus, "88.5", "D023N", "D023I"
  String rxTone;
  String txTone;
  int colorCode;
  int timeslot;
  int contact;
  int rxGroup;
  int tot;
  int squelch;
  bool skipAll;
  bool skipZone;

  /// Talker Alias senden je Zeitschlitz (OpenGD77-NEXT): 0 aus, 1 APRS-Position (dAPRS in-band), 2 Text, 3 beides.
  int taTs1;
  int taTs2;

  /// Eigene DMR-ID nur für diesen Kanal (0 = die normale ID des Geräts).
  int dmrId;
  bool vox;
  bool talkaround;
  bool noBeep;
  bool noEco;

  Channel({
    this.number = 0,
    this.name = '',
    this.rxHz = 0,
    this.txHz = 0,
    this.mode = Mode.fm,
    this.power = 0,
    this.wide = false,
    this.rxOnly = false,
    this.rxTone = '',
    this.txTone = '',
    this.colorCode = 0,
    this.timeslot = 1,
    this.contact = 0,
    this.rxGroup = 0,
    this.tot = 0,
    this.squelch = 0,
    this.skipAll = false,
    this.skipZone = false,
    this.taTs1 = 0,
    this.taTs2 = 0,
    this.dmrId = 0,
    this.vox = false,
    this.talkaround = false,
    this.noBeep = false,
    this.noEco = false,
  });

  /// Talker Alias als Text.
  static const taLabels = ['aus', 'APRS-Position', 'Text', 'APRS + Text'];

  Channel copy() => Channel.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'number': number,
        'name': name,
        'rx_hz': rxHz,
        'tx_hz': txHz,
        'mode': mode.name,
        'power': power,
        'wide': wide,
        'rx_only': rxOnly,
        'rx_tone': rxTone,
        'tx_tone': txTone,
        'color_code': colorCode,
        'timeslot': timeslot,
        'contact': contact,
        'rx_group': rxGroup,
        'tot': tot,
        'squelch': squelch,
        'skip_all': skipAll,
        'skip_zone': skipZone,
        // DMR-Extras nur, wenn gesetzt (gleiches JSON wie der bisherige Kern)
        if (taTs1 != 0) 'ta_ts1': taTs1,
        if (taTs2 != 0) 'ta_ts2': taTs2,
        if (dmrId != 0) 'dmr_id': dmrId,
        if (vox) 'vox': vox,
        if (talkaround) 'talkaround': talkaround,
        if (noBeep) 'no_beep': noBeep,
        if (noEco) 'no_eco': noEco,
      };

  factory Channel.fromJson(Map<String, dynamic> j) => Channel(
        number: j['number'] ?? 0,
        name: j['name'] ?? '',
        rxHz: j['rx_hz'] ?? 0,
        txHz: j['tx_hz'] ?? 0,
        mode: j['mode'] == 'dmr' ? Mode.dmr : Mode.fm,
        power: j['power'] ?? 0,
        wide: j['wide'] ?? false,
        rxOnly: j['rx_only'] ?? false,
        rxTone: j['rx_tone'] ?? '',
        txTone: j['tx_tone'] ?? '',
        colorCode: j['color_code'] ?? 0,
        timeslot: j['timeslot'] ?? 1,
        contact: j['contact'] ?? 0,
        rxGroup: j['rx_group'] ?? 0,
        tot: j['tot'] ?? 0,
        squelch: j['squelch'] ?? 0,
        skipAll: j['skip_all'] ?? false,
        skipZone: j['skip_zone'] ?? false,
        taTs1: j['ta_ts1'] ?? 0,
        taTs2: j['ta_ts2'] ?? 0,
        dmrId: j['dmr_id'] ?? 0,
        vox: j['vox'] ?? false,
        talkaround: j['talkaround'] ?? false,
        noBeep: j['no_beep'] ?? false,
        noEco: j['no_eco'] ?? false,
      );

  @override
  bool operator ==(Object other) => other is Channel && _mapEq(other.toJson(), toJson());
  @override
  int get hashCode => Object.hashAll(toJson().values);
  @override
  String toString() => 'Channel${toJson()}';
}

bool _mapEq(Map a, Map b) => a.length == b.length && a.keys.every((k) => '${a[k]}' == '${b[k]}');

class Zone {
  String name;
  List<int> channels;
  Zone({this.name = '', List<int>? channels}) : channels = channels ?? [];
  Map<String, dynamic> toJson() => {'name': name, 'channels': channels};
  factory Zone.fromJson(Map<String, dynamic> j) =>
      Zone(name: j['name'] ?? '', channels: List<int>.from(j['channels'] ?? const []));
  @override
  bool operator ==(Object other) => other is Zone && other.name == name && '${other.channels}' == '$channels';
  @override
  int get hashCode => Object.hash(name, channels.length);
}

class Contact {
  int number;
  String name;
  int id;
  CallType callType;

  /// Zeitschlitz erzwingen: 0 = nein, 1 oder 2
  int timeslot;
  Contact({this.number = 0, this.name = '', this.id = 0, this.callType = CallType.group, this.timeslot = 0});
  Map<String, dynamic> toJson() =>
      {'number': number, 'name': name, 'id': id, 'call_type': callType.name, 'timeslot': timeslot};
  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
        number: j['number'] ?? 0,
        name: j['name'] ?? '',
        id: j['id'] ?? 0,
        callType: CallType.values.firstWhere((c) => c.name == j['call_type'], orElse: () => CallType.group),
        timeslot: j['timeslot'] ?? 0,
      );
  @override
  bool operator ==(Object other) => other is Contact && _mapEq(other.toJson(), toJson());
  @override
  int get hashCode => Object.hash(number, id);
}

class RxGroup {
  int number;
  String name;
  List<int> contacts;
  RxGroup({this.number = 0, this.name = '', List<int>? contacts}) : contacts = contacts ?? [];
  Map<String, dynamic> toJson() => {'number': number, 'name': name, 'contacts': contacts};
  factory RxGroup.fromJson(Map<String, dynamic> j) => RxGroup(
      number: j['number'] ?? 0, name: j['name'] ?? '', contacts: List<int>.from(j['contacts'] ?? const []));
  @override
  bool operator ==(Object other) => other is RxGroup && other.number == number && other.name == name && '${other.contacts}' == '$contacts';
  @override
  int get hashCode => Object.hash(number, name);
}

// ---------------------------------------------------------------- Hilfsfunktionen

int? bcdToInt(int v) {
  var out = 0, mul = 1;
  for (var i = 0; i < 8; i++) {
    final d = v & 0xF;
    if (d > 9) return null;
    out += d * mul;
    mul *= 10;
    v >>= 4;
  }
  return out;
}

int intToBcd(int v) {
  var out = 0, shift = 0;
  while (v > 0 && shift < 32) {
    out |= (v % 10) << shift;
    v ~/= 10;
    shift += 4;
  }
  return out;
}

String readName(List<int> b) {
  final s = StringBuffer();
  for (final c in b) {
    if (c == 0xFF || c == 0) break;
    s.writeCharCode(c < 0x80 ? c : 0x3F);
  }
  return s.toString().trimRight();
}

void writeName(Uint8List cp, int at, int len, String name) {
  cp.fillRange(at, at + len, 0xFF);
  var i = 0;
  for (final r in name.runes) {
    if (i >= len) break;
    if (r < 0x20 || r >= 0x7F) continue;
    cp[at + i++] = r;
  }
}

int _le16(List<int> b, int o) => b[o] | b[o + 1] << 8;
int _le32(List<int> b, int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24;
void _put16(Uint8List b, int o, int v) {
  b[o] = v & 0xFF;
  b[o + 1] = v >> 8 & 0xFF;
}

void _put32le(Uint8List b, int o, int v) {
  for (var i = 0; i < 4; i++) {
    b[o + i] = v >> (8 * i) & 0xFF;
  }
}

void _put32be(Uint8List b, int o, int v) {
  for (var i = 0; i < 4; i++) {
    b[o + i] = v >> (8 * (3 - i)) & 0xFF;
  }
}

/// Codeplug-Tonwert (BCD bzw. oktal mit DCS-Flags) als Text.
String toneToString(int raw) {
  if (raw == 0xFFFF || raw == 0) return '';
  if (raw & 0xC000 == 0) {
    final t = bcdToInt(raw);
    return t == null ? '' : '${t ~/ 10}.${t % 10}';
  }
  final digits = (raw & 0x0FFF).toRadixString(16).padLeft(3, '0');
  return 'D$digits${raw & 0x4000 != 0 ? 'I' : 'N'}';
}

/// Text als Codeplug-Tonwert. Unbekanntes ergibt "aus".
int toneFromString(String s) {
  s = s.trim().toUpperCase();
  if (s.isEmpty) return 0xFFFF;
  if (s.startsWith('D')) {
    var rest = s.substring(1);
    var inv = false;
    if (rest.endsWith('I')) {
      inv = true;
      rest = rest.substring(0, rest.length - 1);
    } else if (rest.endsWith('N')) {
      rest = rest.substring(0, rest.length - 1);
    }
    if (RegExp(r'^[0-7]{3}$').hasMatch(rest)) {
      return 0x8000 | (inv ? 0x4000 : 0) | int.parse(rest, radix: 16);
    }
    return 0xFFFF;
  }
  final f = double.tryParse(s);
  if (f != null && f >= 60 && f <= 260) return intToBcd((f * 10).round());
  return 0xFFFF;
}

// ---------------------------------------------------------------- Kanäle

int channelOffset(int index) {
  if (index < channelsPerBank) return _addrChannelEeprom + index * channelSize;
  final i = index - channelsPerBank;
  return _addrChannelHeaderFlash + (i ~/ channelsPerBank) * _bankStride + 16 + (i % channelsPerBank) * channelSize;
}

int _bankHeader(int bank) => bank == 0 ? _addrChannelHeaderEeprom : _addrChannelHeaderFlash + (bank - 1) * _bankStride;

bool _channelInUse(List<int> cp, int index) {
  final bit = index % channelsPerBank;
  return cp[_bankHeader(index ~/ channelsPerBank) + bit ~/ 8] & (1 << (bit % 8)) != 0;
}

Channel _parseChannel(List<int> b, int number) {
  final flag2 = b[49], flag4 = b[51], libre = b[38] == 0xFF ? 0 : b[38], flag1 = b[48] == 0xFF ? 0 : b[48];
  return Channel(
    number: number,
    name: readName(b.sublist(0, 16)),
    rxHz: (bcdToInt(_le32(b, 16)) ?? 0) * 10,
    txHz: (bcdToInt(_le32(b, 20)) ?? 0) * 10,
    mode: b[24] == 0 ? Mode.fm : Mode.dmr,
    power: b[25] > 10 ? 0 : b[25],
    wide: flag4 & 0x02 != 0,
    rxOnly: flag4 & 0x04 != 0,
    rxTone: toneToString(_le16(b, 32)),
    txTone: toneToString(_le16(b, 34)),
    colorCode: b[42] > 15 ? 15 : b[42],
    timeslot: flag2 & 0x40 != 0 ? 2 : 1,
    contact: _le16(b, 46),
    rxGroup: b[43],
    tot: b[27] * 15,
    squelch: b[55] > 21 ? 0 : b[55],
    skipAll: flag4 & 0x10 != 0,
    skipZone: flag4 & 0x20 != 0,
    taTs1: flag1 & 0x03,
    taTs2: flag1 >> 2 & 0x03,
    dmrId: libre & 0x80 != 0 ? b[39] << 16 | b[40] << 8 | b[41] : 0,
    vox: flag4 & 0x40 != 0,
    talkaround: flag4 & 0x08 != 0,
    noBeep: libre & 0x40 != 0,
    noEco: libre & 0x20 != 0,
  );
}

/// Gültige DMR-ID (wie OpenGD77: 1 bis 16776415).
bool validDmrId(int id) => id >= 1 && id <= 16776415;

int _min(int a, int b) => a < b ? a : b;

void _writeChannel(Uint8List cp, int o, Channel c) {
  writeName(cp, o, 16, c.name);
  _put32le(cp, o + 16, intToBcd(c.rxHz ~/ 10));
  _put32le(cp, o + 20, intToBcd(c.txHz ~/ 10));
  cp[o + 24] = c.mode == Mode.dmr ? 1 : 0;
  cp[o + 25] = _min(c.power, 10);
  cp[o + 27] = _min(c.tot ~/ 15, 33);
  _put16(cp, o + 32, toneFromString(c.rxTone));
  _put16(cp, o + 34, toneFromString(c.txTone));
  cp[o + 42] = _min(c.colorCode, 15);
  cp[o + 44] = _min(c.colorCode, 15);
  cp[o + 43] = _min(c.rxGroup, rxGroupsMax);
  _put16(cp, o + 46, c.contact);
  cp[o + 49] = c.timeslot == 2 ? cp[o + 49] | 0x40 : cp[o + 49] & ~0x40 & 0xFF;
  var f4 = cp[o + 51] & ~(0x02 | 0x04 | 0x08 | 0x10 | 0x20 | 0x40) & 0xFF;
  if (c.vox) f4 |= 0x40;
  if (c.talkaround) f4 |= 0x08;
  if (c.wide) f4 |= 0x02;
  if (c.rxOnly) f4 |= 0x04;
  if (c.skipAll) f4 |= 0x10;
  if (c.skipZone) f4 |= 0x20;
  cp[o + 51] = f4;
  cp[o + 55] = _min(c.squelch, 21);
  // Talker Alias (untere 4 Bits von flag1, je 2 Bits pro Zeitschlitz). Unbenutzte Bytes bleiben unangetastet.
  final ta = (c.taTs1 & 3) | (c.taTs2 & 3) << 2;
  final f1 = cp[o + 48] == 0xFF ? 0 : cp[o + 48];
  if (ta != (f1 & 0x0F) || cp[o + 48] == 0xFF && ta != 0) cp[o + 48] = (f1 & 0xF0) | ta;
  // LibreDMR-Flags: 0x80 eigene DMR-ID, 0x40 kein Piep, 0x20 kein Eco; übrige Bits bleiben
  final old = cp[o + 38] == 0xFF ? 0 : cp[o + 38];
  var lib = old & ~(0x80 | 0x40 | 0x20) & 0xFF;
  if (c.noBeep) lib |= 0x40;
  if (c.noEco) lib |= 0x20;
  if (validDmrId(c.dmrId)) {
    lib |= 0x80;
    cp[o + 39] = c.dmrId >> 16 & 0xFF;
    cp[o + 40] = c.dmrId >> 8 & 0xFF;
    cp[o + 41] = c.dmrId & 0xFF;
  } else if (old & 0x80 != 0) {
    cp[o + 39] = 0;
    cp[o + 40] = 0x16; // Standardwert der Firmware
    cp[o + 41] = 0;
  }
  if (lib != old) cp[o + 38] = lib;
}

void _channelTemplate(Uint8List cp, int o) {
  cp.fillRange(o, o + channelSize, 0);
  cp.fillRange(o, o + 16, 0xFF);
  cp[o + 30] = 80; // RSSI-Schwelle
  cp.fillRange(o + 32, o + 36, 0xFF); // keine Töne
  cp[o + 42] = 1;
  cp[o + 44] = 1;
}

bool _slotPreused(List<int> cp, int o) {
  var allFF = true, all0 = true;
  for (var i = o; i < o + channelSize; i++) {
    if (cp[i] != 0xFF) allFF = false;
    if (cp[i] != 0) all0 = false;
  }
  return !(allFF || all0);
}

// ---------------------------------------------------------------- Codeplug

class Codeplug {
  String callsign;
  int dmrId;
  List<Channel> channels;
  List<Zone> zones;
  List<Contact> contacts;
  List<RxGroup> rxGroups;

  Codeplug({
    this.callsign = '',
    this.dmrId = 0,
    List<Channel>? channels,
    List<Zone>? zones,
    List<Contact>? contacts,
    List<RxGroup>? rxGroups,
  })  : channels = channels ?? [],
        zones = zones ?? [],
        contacts = contacts ?? [],
        rxGroups = rxGroups ?? [];

  Map<String, dynamic> toJson() => {
        'callsign': callsign,
        'dmr_id': dmrId,
        'channels': [for (final c in channels) c.toJson()],
        'zones': [for (final z in zones) z.toJson()],
        'contacts': [for (final c in contacts) c.toJson()],
        'rx_groups': [for (final g in rxGroups) g.toJson()],
      };

  factory Codeplug.fromJson(Map<String, dynamic> j) => Codeplug(
        callsign: j['callsign'] ?? '',
        dmrId: j['dmr_id'] ?? 0,
        channels: [for (final c in (j['channels'] as List? ?? const [])) Channel.fromJson(Map<String, dynamic>.from(c))],
        zones: [for (final z in (j['zones'] as List? ?? const [])) Zone.fromJson(Map<String, dynamic>.from(z))],
        contacts: [for (final c in (j['contacts'] as List? ?? const [])) Contact.fromJson(Map<String, dynamic>.from(c))],
        rxGroups: [for (final g in (j['rx_groups'] as List? ?? const [])) RxGroup.fromJson(Map<String, dynamic>.from(g))],
      );

  Codeplug copy() => Codeplug.fromJson(toJson());

  /// Inhalt aus einem 128-KiB-Codeplug (`.g77`) lesen.
  static Codeplug? parse(List<int> cp) {
    if (cp.length != codeplugSize) return null;
    final id = identity(cp);
    if (id == null) return null;
    final channels = <Channel>[];
    for (var i = 0; i < channelsMax; i++) {
      if (_channelInUse(cp, i)) {
        final o = channelOffset(i);
        channels.add(_parseChannel(cp.sublist(o, o + channelSize), i + 1));
      }
    }
    // 80 Kanäle je Zone (OpenGD77) oder 16 (Original): Byte 0x806F ist beim alten Format 0xFF
    final zoneSize = cp[0x806F] <= 0x04 ? _zoneSize : _zoneSizeLegacy;
    final zoneMax = (0xB000 - _addrZoneList) ~/ zoneSize;
    final zones = <Zone>[];
    for (var i = 0; i < _min(zoneMax, _zoneInuseSize * 8); i++) {
      if (cp[_addrZoneInuse + i ~/ 8] & (1 << (i % 8)) == 0) continue;
      final o = _addrZoneList + i * zoneSize;
      final list = <int>[];
      for (var k = 0; k < (zoneSize - 16) ~/ 2; k++) {
        final n = _le16(cp, o + 16 + 2 * k);
        if (n == 0) break;
        if (n <= channelsMax) list.add(n);
      }
      zones.add(Zone(name: readName(cp.sublist(o, o + 16)), channels: list));
    }
    final contacts = <Contact>[];
    for (var i = 0; i < contactsMax; i++) {
      final o = _addrContacts + i * _contactSize;
      if (cp[o] == 0xFF) continue;
      final r1 = cp[o + 23];
      contacts.add(Contact(
        number: i + 1,
        name: readName(cp.sublist(o, o + 16)),
        id: bcdToInt(cp[o + 16] << 24 | cp[o + 17] << 16 | cp[o + 18] << 8 | cp[o + 19]) ?? 0,
        callType: switch (cp[o + 20]) { 1 => CallType.private, 2 => CallType.all, _ => CallType.group },
        timeslot: r1 & 0x01 == 0 ? ((r1 >> 1) & 1) + 1 : 0,
      ));
    }
    final groups = <RxGroup>[];
    for (var i = 0; i < rxGroupsMax; i++) {
      final len = cp[_addrRxGroupLen + i];
      if (len == 0 || len == 0xFF) continue;
      final o = _addrRxGroup + i * _rxGroupSize;
      final list = <int>[];
      for (var k = 0; k < rxGroupContacts; k++) {
        final n = _le16(cp, o + 16 + 2 * k);
        if (n == 0) break;
        if (n <= contactsMax) list.add(n);
      }
      groups.add(RxGroup(number: i + 1, name: readName(cp.sublist(o, o + 16)), contacts: list));
    }
    return Codeplug(callsign: id.$1, dmrId: id.$2, channels: channels, zones: zones, contacts: contacts, rxGroups: groups);
  }

  /// Prüft den Inhalt; liefert alle Fehler als Text (leer = in Ordnung).
  List<String> validate() {
    final errors = <String>[];
    final seen = <int>{};
    final contactNums = {for (final c in contacts) c.number};
    final groupNums = {for (final g in rxGroups) g.number};
    final chanNums = {for (final c in channels) c.number};
    for (final c in channels) {
      if (c.number == 0 || c.number > channelsMax || !seen.add(c.number)) {
        errors.add('Kanalnummer ${c.number} ist ungültig oder doppelt');
      }
      if (c.rxHz == 0 || c.rxHz > _freqMaxHz) errors.add('Kanal ${c.name}: Empfangsfrequenz fehlt oder ist zu groß');
      if (!c.rxOnly && (c.txHz == 0 || c.txHz > _freqMaxHz)) {
        errors.add('Kanal ${c.name}: Sendefrequenz fehlt oder ist zu groß');
      }
      if (c.contact != 0 && !contactNums.contains(c.contact)) errors.add('Kanal ${c.name}: Kontakt ${c.contact} gibt es nicht');
      if (c.rxGroup != 0 && !groupNums.contains(c.rxGroup)) errors.add('Kanal ${c.name}: RX-Gruppe ${c.rxGroup} gibt es nicht');
    }
    if (zones.length > zonesMax) errors.add('Höchstens $zonesMax Zonen möglich');
    for (final z in zones) {
      if (z.channels.length > zoneChannels) errors.add('Zone ${z.name}: höchstens $zoneChannels Kanäle');
      for (final n in z.channels) {
        if (!chanNums.contains(n)) errors.add('Zone ${z.name}: Kanal $n gibt es nicht');
      }
    }
    final seenC = <int>{};
    for (final c in contacts) {
      if (c.number == 0 || c.number > contactsMax || !seenC.add(c.number)) {
        errors.add('Kontaktnummer ${c.number} ist ungültig oder doppelt');
      }
      if (c.id > 16777215) errors.add('Kontakt ${c.name}: ID ${c.id} ist zu groß');
    }
    final seenG = <int>{};
    for (final g in rxGroups) {
      if (g.number == 0 || g.number > rxGroupsMax || !seenG.add(g.number)) {
        errors.add('RX-Gruppe ${g.number} ist ungültig oder doppelt');
      }
      if (g.contacts.length > rxGroupContacts) errors.add('RX-Gruppe ${g.name}: höchstens $rxGroupContacts Kontakte');
      for (final n in g.contacts) {
        if (!contactNums.contains(n)) errors.add('RX-Gruppe ${g.name}: Kontakt $n gibt es nicht');
      }
    }
    if (dmrId > 16777215) errors.add('DMR-ID ist zu groß');
    return errors;
  }

  /// Schreibt den Inhalt in einen vorhandenen Codeplug. Kanäle werden immer nach den
  /// Freifunk-Regeln begrenzt. Die Betriebsart (AFU/Freifunk) landet als Marker im Codeplug; im
  /// Freifunk-Modus sperrt die OpenN8-Firmware das Senden außerhalb von PMR446/Freenet selbst, so
  /// dass am Gerät jederzeit auf AFU zurückgeschaltet werden kann.
  void apply(Uint8List cp, bool freifunkMode) {
    if (cp.length != codeplugSize) throw ArgumentError('Codeplug hat die falsche Größe');
    final errors = validate();
    if (errors.isNotEmpty) throw FormatException(errors.join('\n'));

    writeName(cp, _addrSettings, 8, callsign);
    _put32be(cp, _addrSettings + 8, intToBcd(dmrId));

    const m = freifunk.markerAddr;
    cp.setRange(m, m + 2, freifunkMode ? freifunk.marker : freifunk.markerAfu);

    for (var bank = 0; bank < channelsMax ~/ channelsPerBank; bank++) {
      final h = _bankHeader(bank);
      cp.fillRange(h, h + 16, 0);
    }
    for (final raw in channels) {
      final ch = freifunk.enforce(raw, false);
      final i = ch.number - 1;
      final o = channelOffset(i);
      if (!_slotPreused(cp, o)) _channelTemplate(cp, o);
      _writeChannel(cp, o, ch);
      final bit = i % channelsPerBank;
      cp[_bankHeader(i ~/ channelsPerBank) + bit ~/ 8] |= 1 << (bit % 8);
    }

    cp.fillRange(_addrZoneInuse, _addrZoneInuse + _zoneInuseSize, 0);
    cp.fillRange(_addrZoneList, 0xB000, 0xFF);
    for (var i = 0; i < zones.length; i++) {
      final o = _addrZoneList + i * _zoneSize;
      writeName(cp, o, 16, zones[i].name);
      for (var k = 0; k < zoneChannels; k++) {
        _put16(cp, o + 16 + 2 * k, k < zones[i].channels.length ? zones[i].channels[k] : 0);
      }
      cp[_addrZoneInuse + i ~/ 8] |= 1 << (i % 8);
    }
    if (zones.isEmpty) cp[0x806F] = 0x00;

    cp.fillRange(_addrContacts, _addrContacts + contactsMax * _contactSize, 0xFF);
    for (final c in contacts) {
      final o = _addrContacts + (c.number - 1) * _contactSize;
      writeName(cp, o, 16, c.name);
      _put32be(cp, o + 16, intToBcd(c.id));
      cp[o + 20] = c.callType.index;
      cp[o + 21] = 0;
      cp[o + 22] = 0;
      cp[o + 23] = (switch (c.timeslot) { 1 => 0x00, 2 => 0x02, _ => 0x01 }) | 0xFC;
    }

    cp.fillRange(_addrRxGroupLen, _addrRxGroupLen + rxGroupsMax, 0);
    cp.fillRange(_addrRxGroup, _addrRxGroup + rxGroupsMax * _rxGroupSize, 0xFF);
    for (final g in rxGroups) {
      final i = g.number - 1;
      final o = _addrRxGroup + i * _rxGroupSize;
      writeName(cp, o, 16, g.name);
      for (var k = 0; k < rxGroupContacts; k++) {
        _put16(cp, o + 16 + 2 * k, k < g.contacts.length ? g.contacts[k] : 0);
      }
      cp[_addrRxGroupLen + i] = g.contacts.length + 1;
    }
  }
}

bool freifunkModeOf(List<int> cp) =>
    cp.length > freifunk.markerAddr + 1 &&
    cp[freifunk.markerAddr] == freifunk.marker[0] &&
    cp[freifunk.markerAddr + 1] == freifunk.marker[1];

/// Leerer Codeplug als Vorlage, wenn kein Gerät gelesen wurde.
Uint8List blankCodeplug() {
  final cp = Uint8List(codeplugSize)..fillRange(0, codeplugSize, 0xFF);
  for (var bank = 0; bank < channelsMax ~/ channelsPerBank; bank++) {
    final h = _bankHeader(bank);
    cp.fillRange(h, h + 16, 0);
  }
  cp.fillRange(_addrZoneInuse, _addrZoneInuse + _zoneInuseSize, 0);
  cp.fillRange(_addrRxGroupLen, _addrRxGroupLen + rxGroupsMax, 0);
  return cp;
}
