import 'dart:typed_data';

int u32le(List<int> b, int at) => b[at] | b[at + 1] << 8 | b[at + 2] << 16 | b[at + 3] << 24;
int u16le(List<int> b, int at) => b[at] | b[at + 1] << 8;
int u16be(List<int> b, int at) => b[at] << 8 | b[at + 1];

Uint8List be32(int v) => Uint8List.fromList([v >> 24 & 0xFF, v >> 16 & 0xFF, v >> 8 & 0xFF, v & 0xFF]);
Uint8List be16(int v) => Uint8List.fromList([v >> 8 & 0xFF, v & 0xFF]);
Uint8List le32(int v) => Uint8List.fromList([v & 0xFF, v >> 8 & 0xFF, v >> 16 & 0xFF, v >> 24 & 0xFF]);

bool bytesEqual(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool startsWith(List<int> data, List<int> prefix) =>
    data.length >= prefix.length && bytesEqual(data.sublist(0, prefix.length), prefix);

/// Sucht [needle] in [hay]; -1 wenn nicht enthalten.
int indexOfBytes(List<int> hay, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= hay.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) continue outer;
    }
    return i;
  }
  return -1;
}
