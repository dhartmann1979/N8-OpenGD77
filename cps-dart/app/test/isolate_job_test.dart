import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:n8_cps/io/devices.dart';

class _Holder {
  final ReceivePort unsendable = ReceivePort();
  final List<String> log = [];
  void onProgress(double f, String s) => log.add(s);
}

Future<int> _job(DeviceAccess d, void Function(double, String) p) async {
  p(1, 'fertig');
  return 42;
}

void main() {
  test('Fortschritt mit nicht sendbarem Besitzer bricht den Isolate-Job nicht ab', () async {
    final h = _Holder();
    final r = await runDeviceJob<int>(_job, h.onProgress);
    expect(r, 42);
    h.unsendable.close();
  });
}
