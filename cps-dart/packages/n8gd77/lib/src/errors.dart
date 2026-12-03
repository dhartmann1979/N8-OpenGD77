/// Gemeinsamer Fehlertyp des N8-Kerns. Die Meldungen sind für Nutzer gedacht (deutsch).
class N8Exception implements Exception {
  final String message;
  const N8Exception(this.message);
  @override
  String toString() => message;
}

class NotSglException extends N8Exception {
  const NotSglException() : super("Datei ist kein SGL-Container (Kennung 'SGL!' fehlt)");
}

class BadSglException extends N8Exception {
  const BadSglException(String why) : super('SGL-Container ist beschädigt: $why');
}

class BadImageSizeException extends N8Exception {
  BadImageSizeException(int size)
      : super('Firmware-Image hat unerwartete Größe: 0x${size.toRadixString(16)} Bytes');
}

class WrongOfficialFirmwareException extends N8Exception {
  const WrongOfficialFirmwareException(String why) : super('Offizielle Firmware passt nicht: $why');
}

class CodecAlreadyPresentException extends N8Exception {
  const CodecAlreadyPresentException()
      : super('Codec-Bereiche im Image sind nicht leer – Image wurde bereits gepatcht oder ist fremd');
}

class ProtocolException extends N8Exception {
  const ProtocolException(String why) : super('Gerät antwortet nicht wie erwartet: $why');
}

class NotFoundException extends N8Exception {
  const NotFoundException(String what) : super('Kein Gerät gefunden: $what');
}

/// Fortschritt 0.0 … 1.0 mit Meldung.
typedef Progress = void Function(double fraction, String message);

void noProgress(double _, String __) {}

/// Drosselt Fortschrittsmeldungen auf höchstens eine je Prozent bzw. Textwechsel.
Progress throttled(Progress p) {
  var last = -1;
  var lastMsg = '';
  return (f, m) {
    final pct = (f * 100).floor();
    if (pct != last || m != lastMsg || f >= 1.0) {
      last = pct;
      lastMsg = m;
      p(f, m);
    }
  };
}
