import 'package:flutter_test/flutter_test.dart';
import 'package:n8_cps/state.dart';

void main() {
  test('Frequenzen und Zahlen', () {
    expect(mhzText(145500000), '145.500');
    expect(mhzText(446006250), '446.00625');
    expect(mhzText(438412500), '438.4125');
    expect(toHz('438,4125'), 438412500);
    expect(deNum(1234567), '1.234.567');
    expect(ffChannelName(446006250), 'PMR446 Kanal 1');
    expect(ffBandName(149025000), 'Freenet');
  });
}
