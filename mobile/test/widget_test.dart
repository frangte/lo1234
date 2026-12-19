import 'package:flutter_test/flutter_test.dart';
import 'package:lo1234/core/regions.dart';

void main() {
  test('34 provinces, diacritic-insensitive search', () {
    expect(regions.length, 34);
    expect(regionName('daklak'), 'Đắk Lắk');
    expect(fold('Đà Nẵng'), fold('da nang'));
  });
}
