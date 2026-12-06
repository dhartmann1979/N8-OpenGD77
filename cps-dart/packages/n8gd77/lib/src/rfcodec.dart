// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// Codec-Einbau für die N8-GD-88-Firmware (RadioFoundry) auf DM-1701 und RT3S/MD-UV380: Port von
// N8-GD-88 tools/rfoundry/rfoundry/stockfw.py (extract, place, descriptor, merge) und codecmap.py (move_code,
// move_branches, move_window). Der AMBE+2-Codec kommt aus der Original-Firmware des Nutzers und wird nur lokal
// eingesetzt; weder Repository noch Release enthalten ihn. Jeder verschobene Block wird gegen die Hashes des Profils
// geprüft, ein falscher Port oder eine falsche Datei kann also nichts Kaputtes erzeugen.
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'bytes.dart';
import 'data.g.dart' as data;
import 'errors.dart';
import 'rfcodec_data.g.dart';

const rfAppBase = 0x0800C000;
const rfFlashEnd = 0x08100000;
const _headerLen = 0x100;
const _keyLen = 1024;
const _codecSig = 0x4FF0E92D;
final _magic = ascii.encode('OutSecurityBin');

/// Ist das ein N8-GD-88/RadioFoundry-Image (statt OpenGD77)?
bool isRfImage(List<int> image) => indexOfBytes(image, ascii.encode('RadioFoundry')) >= 0;

/// Board-Kennung in N8-GD-88 für ein STM32-Gerät des Flashers.
String rfBoardFor(String radioId) => switch (radioId) {
      'DM1701' => 'dm1701',
      'MDUV380' => 'mduv380',
      _ => throw ProtocolException('N8-GD-88-Firmware gibt es nicht für $radioId'),
    };

class RfCodecData {
  final Map<String, dynamic> desc;
  final List<Map<String, dynamic>> profiles;
  final Map<String, dynamic> maps;
  RfCodecData(Map<String, dynamic> j)
      : desc = j['desc'] as Map<String, dynamic>,
        profiles = (j['profiles'] as List).cast<Map<String, dynamic>>(),
        maps = j['maps'] as Map<String, dynamic>;

  static RfCodecData? _shipped;
  static RfCodecData get shipped => _shipped ??= RfCodecData(jsonDecode(rfCodecJson) as Map<String, dynamic>);

  /// Profil einer Spenderdatei für ein Board (nach SHA-256), oder null.
  Map<String, dynamic>? find(String sha, String board) {
    for (final p in profiles) {
      if (p['sha256'] == sha && p['board'] == board) return p;
    }
    return null;
  }

  /// Alle Spenderdateien für ein Board (für die Hilfe im Flasher).
  List<String> donorNames(String board) =>
      [for (final p in profiles) if (p['board'] == board) '${p['name']}'];
}

/// Die Spenderdatei passt (für die Anzeige im Flasher): Name oder null.
String? rfDonorName(List<int> stock, String board, {RfCodecData? db}) {
  final p = (db ?? RfCodecData.shipped).find(sha256.convert(stock).toString(), board);
  return p == null ? null : '${p['name']}';
}

Uint8List _keyFor(String keySha) {
  for (final k in [data.tytKeyDm1701, data.tytKeyUv3x0, data.tytKeyMd9600, data.tytKeyMd380]) {
    if (sha256.convert(k).toString() == keySha) return k;
  }
  throw const ProtocolException('Kein passender Schlüssel für diese Spenderdatei');
}

String _sha(List<int> d) => sha256.convert(d).toString();

final _crcTable = () {
  final t = Uint32List(256);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = c & 1 != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    t[n] = c;
  }
  return t;
}();

/// CRC-32 wie zlib.crc32.
int crc32(List<int> d) {
  var c = 0xFFFFFFFF;
  for (final b in d) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

int _n(Object? v) => v is int ? v : int.parse('$v');

List<(int, int)> _segments(Uint8List stock) {
  if (stock.length < _headerLen || !startsWith(stock, _magic)) {
    throw const ProtocolException('Keine Original-Firmware (kein "OutSecurityBin"-Kopf)');
  }
  var count = u32le(stock, 0x7C);
  if (count == 0xFFFFFFFF) count = 1;
  if (count < 1 || count > 15) throw ProtocolException('Unplausible Segmentzahl $count');
  return [for (var i = 0; i < count; i++) (u32le(stock, 0x80 + 8 * i), u32le(stock, 0x84 + 8 * i))];
}

int _fileOffset(List<(int, int)> segs, int addr) {
  var off = _headerLen;
  for (final (base, len) in segs) {
    if (base <= addr && addr < base + len) return off + addr - base;
    off += len;
  }
  throw ProtocolException('Adresse 0x${addr.toRadixString(16)} liegt in keinem Segment');
}

Uint8List _decrypt(Uint8List stock, int off, int len, Uint8List key) {
  if (off < _headerLen || off + len > stock.length) throw const ProtocolException('Codec-Fenster außerhalb der Datei');
  final out = Uint8List(len);
  for (var i = 0; i < len; i++) {
    out[i] = stock[off + i] ^ key[(off + i - _headerLen) % _keyLen];
  }
  return out;
}

// --- Codec-Karte (codecmap.py) ---------------------------------------------------------------------------------

int _half(List<int> b, int off) => b[off] | b[off + 1] << 8;
void _putHalf(Uint8List b, int off, int v) {
  b[off] = v & 0xFF;
  b[off + 1] = v >> 8 & 0xFF;
}

void _putWord(Uint8List b, int off, int v) {
  v &= 0xFFFFFFFF;
  b[off] = v & 0xFF;
  b[off + 1] = v >> 8 & 0xFF;
  b[off + 2] = v >> 16 & 0xFF;
  b[off + 3] = v >> 24 & 0xFF;
}

const _movw = 0xF240, _movt = 0xF2C0;

int? _imm16(List<int> b, int off, int op) {
  final h1 = _half(b, off), h2 = _half(b, off + 2);
  if (h1 & 0xFBF0 != op || h2 & 0x8000 != 0) return null;
  return (h1 & 0xF) << 12 | (h1 >> 10 & 1) << 11 | (h2 >> 12 & 7) << 8 | (h2 & 0xFF);
}

void _putImm16(Uint8List b, int off, int v) {
  var h1 = _half(b, off), h2 = _half(b, off + 2);
  h1 = (h1 & 0xFBF0) | (v >> 12 & 0xF) | (v >> 11 & 1) << 10;
  h2 = (h2 & 0x8F00) | (v >> 8 & 7) << 12 | (v & 0xFF);
  _putHalf(b, off, h1);
  _putHalf(b, off + 2, h2);
}

/// Ziel des Thumb-2-BL an b[off] (Adresse at), oder null.
int? blTarget(List<int> b, int off, int at) {
  final h1 = _half(b, off), h2 = _half(b, off + 2);
  if (h1 & 0xF800 != 0xF000 || h2 & 0xD000 != 0xD000) return null;
  final s = h1 >> 10 & 1;
  final i1 = 1 - ((h2 >> 13 & 1) ^ s), i2 = 1 - ((h2 >> 11 & 1) ^ s);
  var imm = s << 24 | i1 << 23 | i2 << 22 | (h1 & 0x3FF) << 12 | (h2 & 0x7FF) << 1;
  if (s != 0) imm -= 1 << 25;
  return at + 4 + imm;
}

void putBl(Uint8List b, int off, int at, int target) {
  var imm = target - (at + 4);
  if (imm % 2 != 0 || imm < -(1 << 24) || imm >= (1 << 24)) {
    throw ProtocolException('BL bei 0x${at.toRadixString(16)} erreicht 0x${target.toRadixString(16)} nicht');
  }
  imm &= 0x1FFFFFF;
  final s = imm >> 24, i1 = imm >> 23 & 1, i2 = imm >> 22 & 1;
  final j1 = (1 - i1) ^ s, j2 = (1 - i2) ^ s;
  _putHalf(b, off, 0xF000 | s << 10 | (imm >> 12 & 0x3FF));
  _putHalf(b, off + 2, 0xD000 | j1 << 13 | j2 << 11 | (imm >> 1 & 0x7FF));
}

bool _isPair(Map r) => (r['kind'] ?? 'word') == 'movw_movt';

int? _read(Uint8List b, Map r) {
  final off = _n(r['off']);
  if (!_isPair(r)) return u32le(b, off);
  final lo = _imm16(b, off, _movw), hi = _imm16(b, _n(r['off2']), _movt);
  return lo == null || hi == null ? null : hi << 16 | lo;
}

void _write(Uint8List b, Map r, int v) {
  v &= 0xFFFFFFFF;
  if (!_isPair(r)) {
    _putWord(b, _n(r['off']), v);
  } else {
    _putImm16(b, _n(r['off']), v & 0xFFFF);
    _putImm16(b, _n(r['off2']), v >> 16);
  }
}

Never _mapError(Map m, String what) => throw ProtocolException('Codec-Karte ${m['profile']}: $what');

List<Map> _list(Map m, String k) => ((m[k] as List?) ?? const []).cast<Map>();

Uint8List _moveCode(Uint8List code, Map m, int newRun) {
  final c = m['code'] as Map;
  final run = _n(c['run']);
  if (code.length != _n(c['len'])) _mapError(m, 'Codelänge ${code.length}');
  if (c['sha256'] != null && _sha(code) != c['sha256']) _mapError(m, 'der Code passt nicht zur Karte');
  if ((newRun - run) % _n(c['align'] ?? 4) != 0) _mapError(m, 'Verschiebung bricht die Ausrichtung');
  final delta = newRun - run;
  final out = Uint8List.fromList(code);
  for (final r in [..._list(m, 'self_refs'), ..._list(m, 'island_ptrs')]) {
    final want = _n(r['value'] ?? r['target']);
    if (_read(out, r) != want) _mapError(m, 'Stelle +0x${_n(r['off']).toRadixString(16)} stimmt nicht');
  }
  for (final r in _list(m, 'self_refs')) {
    _write(out, r, _n(r['value']) + delta);
  }
  return out;
}

Uint8List _moveBranches(int addr, Uint8List data, Map m, int newRun) {
  final out = Uint8List.fromList(data);
  final delta = newRun - _n((m['code'] as Map)['run']);
  for (final b in _list(m, 'branches')) {
    final at = _n(b['at']), target = _n(b['target']);
    if (at < addr || at > addr + data.length - 4) continue;
    if (blTarget(out, at - addr, at) != target) _mapError(m, 'kein BL bei 0x${at.toRadixString(16)}');
    putBl(out, at - addr, at, target + delta);
  }
  return out;
}

int _branchesIn(Map m, int addr, int len) =>
    _list(m, 'branches').where((b) => addr <= _n(b['at']) && _n(b['at']) < addr + len).length;

(Uint8List, Uint8List) _moveWindow(Uint8List code, Uint8List tables, Map m, int codeRun, int tablesRun) {
  final tw = (m['table_window'] as Map?) ?? const {};
  if (tw['min_len'] == null) _mapError(m, 'kein Tabellenfenster');
  final lo = _n(tw['min_start'] ?? tw['run']), n = _n(tw['min_len']);
  for (final a in ((m['inside'] as List?) ?? const [])) {
    final x = _n(a);
    if (x < lo || x >= lo + n) _mapError(m, 'Verweis außerhalb des Tabellenfensters');
  }
  if (tables.length != n) _mapError(m, 'Tabellen ${tables.length} B, Karte $n B');
  if ((tablesRun - lo) % 4 != 0) _mapError(m, 'Tabellenverschiebung bricht die Ausrichtung');
  final moved = _moveCode(code, m, codeRun);
  final dc = codeRun - _n((m['code'] as Map)['run']), dt = tablesRun - lo;
  for (final r in _list(m, 'table_refs')) {
    if (_read(moved, r) != _n(r['target'])) _mapError(m, 'Tabellenverweis +0x${_n(r['off']).toRadixString(16)}');
  }
  for (final r in [..._list(m, 'island_ptrs'), ..._list(m, 'table_refs')]) {
    _write(moved, r, _n(r['target']) + dt);
  }
  final tab = Uint8List.fromList(tables);
  for (final r in _list(m, 'island_refs')) {
    final at = _n(r['at']), target = _n(r['target']);
    if (u32le(tab, at - lo) != target) _mapError(m, 'Inselverweis 0x${at.toRadixString(16)}');
    _putWord(tab, at - lo, target + dt);
  }
  for (final b in _list(m, 'branches')) {
    final at = _n(b['at']), target = _n(b['target']);
    if (blTarget(tab, at - lo, at) != target) _mapError(m, 'kein BL bei 0x${at.toRadixString(16)}');
    putBl(tab, at - lo, at + dt, target + dc);
  }
  return (moved, tab);
}

// --- Profil, Platzierung, Deskriptor (stockfw.py) ----------------------------------------------------------------

Uint8List _descriptor(Map<String, dynamic> desc, Map p) {
  final pl = p['placement'] as Map, pd = p['placed'] as Map;
  final code = p['code'] as List, tab = p['tables'] as List;
  final wins = [
    (_n(pl['code']), _n(code[1]), _n((pd['code'] as List)[0])),
    (_n(pl['tables'] ?? tab[0]), _n(pl['tables_len'] ?? tab[1]), _n((pd['tables'] as List)[0])),
  ];
  final words = <int>[_n(desc['magic']), _n(desc['version']), _n(pl['tag']), wins[0].$1, wins[0].$2, wins[0].$3,
      wins.length - 1];
  for (var i = 0; i < _n(desc['windows']); i++) {
    if (i + 1 < wins.length) {
      words.addAll([wins[i + 1].$1, wins[i + 1].$2, wins[i + 1].$3]);
    } else {
      words.addAll([0, 0, 0]);
    }
  }
  final len = _n(desc['len']);
  final out = Uint8List(len);
  for (var i = 0; i < words.length; i++) {
    _putWord(out, 4 * i, words[i]);
  }
  _putWord(out, len - 4, crc32(out.sublist(0, len - 4)));
  return out;
}

/// Entschlüsselt, prüft und platziert den Codec einer Spenderdatei: [(Adresse, Bytes)] inkl. Deskriptor.
List<(int, Uint8List)> rfExtract(Uint8List stock, String board, {RfCodecData? db, Uint8List? key}) {
  db ??= RfCodecData.shipped;
  final sha = _sha(stock);
  final p = db.find(sha, board);
  if (p == null) {
    final other = db.profiles.where((q) => q['sha256'] == sha).map((q) => q['board']).toSet();
    if (other.isNotEmpty) {
      throw ProtocolException('Diese Original-Firmware gehört zu ${other.join('/')}, nicht zu $board');
    }
    throw ProtocolException('Unbekannte Spenderdatei (SHA-256 ${sha.substring(0, 16)}…). Passend sind z. B.: '
        '${db.donorNames(board).take(6).join(', ')}');
  }
  if (stock.length != _n(p['size'])) throw const ProtocolException('Spenderdatei hat die falsche Größe');
  final segs = _segments(stock);
  final want = [for (final s in p['segments'] as List) ((_n((s as List)[0])), _n(s[1]))];
  if (segs.length != want.length || [for (var i = 0; i < segs.length; i++) segs[i] == want[i]].contains(false)) {
    throw const ProtocolException('Segmenttabelle der Spenderdatei passt nicht');
  }
  key ??= _keyFor('${p['key_sha256']}');
  final parts = <Uint8List>[];
  for (final (i, w) in [(0, p['code'] as List), (1, p['tables'] as List)]) {
    final addr = _n(w[0]), len = _n(w[1]);
    final plain = _decrypt(stock, _fileOffset(segs, addr), len, key);
    if (_sha(plain) != w[2]) {
      throw ProtocolException('Codec-${i == 0 ? 'Code' : 'Tabellen'} nach dem Entschlüsseln falsch (Schlüssel?)');
    }
    parts.add(plain);
  }
  if (u32le(parts[0], 0) != _codecSig) throw const ProtocolException('Codec beginnt nicht mit 0x4FF0E92D');

  final pl = p['placement'] as Map, pd = p['placed'] as Map;
  final m = db.maps['${p['map']}'] as Map?;
  if (m == null) throw ProtocolException('Keine Codec-Karte für ${p['name']}');
  final codeAt = _n(pl['code']);
  Uint8List moved, tab;
  int tabAddr = _n((p['tables'] as List)[0]);
  if (pl.containsKey('tables')) {
    (moved, tab) = _moveWindow(parts[0], parts[1], m, codeAt, _n(pl['tables']));
    tabAddr = _n(pl['tables']);
  } else {
    final tl = pl.containsKey('tables_len') ? _n(pl['tables_len']) : parts[1].length;
    moved = _moveCode(parts[0], m, codeAt);
    tab = _moveBranches(tabAddr, parts[1].sublist(0, tl), m, codeAt);
    if (_branchesIn(m, tabAddr, tab.length) != _list(m, 'branches').length) {
      throw const ProtocolException('Ein Sprung in den Codec liegt außerhalb der behaltenen Tabellen');
    }
  }
  for (final (got, w, what) in [(moved, pd['code'] as List, 'Code'), (tab, pd['tables'] as List, 'Tabellen')]) {
    final ok = w[1] != null ? _sha(got) == w[1] : crc32(got) == _n(w[0]);
    if (!ok) throw ProtocolException('Verschobener Codec ($what) passt nicht zum Profil');
  }
  return [(codeAt, moved), (tabAddr, tab), (_n(db.desc['addr']), _descriptor(db.desc, p))];
}

/// N8-GD-88-Image (ab 0x0800C000, ohne Codec) + Codec aus der Spenderdatei = ein zusammenhängendes Image.
Uint8List rfMerge(List<int> image, Uint8List stock, String board, {RfCodecData? db, Uint8List? key}) {
  if (startsWith(image, _magic)) throw const ProtocolException('Das ist eine Original-Firmware, kein OpenN8-Image');
  final segs = rfExtract(stock, board, db: db, key: key);
  final first = segs.map((s) => s.$1).reduce((a, b) => a < b ? a : b);
  if (rfAppBase + image.length > first) {
    throw const ProtocolException('Das Image reicht in den Codec-Bereich (schon mit Codec?)');
  }
  final end = segs.map((s) => s.$1 + s.$2.length).reduce((a, b) => a > b ? a : b);
  if (end > rfFlashEnd) throw const ProtocolException('Image wäre größer als der Flash');
  final out = Uint8List(end - rfAppBase)..fillRange(0, end - rfAppBase, 0xFF);
  out.setRange(0, image.length, image);
  for (final (a, d) in segs) {
    out.setRange(a - rfAppBase, a - rfAppBase + d.length, d);
  }
  return out;
}
