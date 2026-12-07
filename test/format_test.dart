import 'package:devious/src/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatCount arrondit à la française', () {
    expect(formatCount(0), '0');
    expect(formatCount(7), '7');
    expect(formatCount(999), '999');
    expect(formatCount(1200), '1,2 k');
    expect(formatCount(1000), '1 k');
    expect(formatCount(94321), '94 k');
  });

  test('formatPublishedTime reste lisible', () {
    expect(formatPublishedTime('2026-12-07T10:00:00.000Z'), contains('décembre 2026'));
    expect(formatPublishedTime(null), '');
    expect(formatPublishedTime('pas une date'), '');
  });

  test('formatClock ajoute les zéros manquants', () {
    expect(formatClock(DateTime(2026, 1, 1, 9, 5)), '09:05');
    expect(formatClock(DateTime(2026, 1, 1, 21, 40)), '21:40');
  });
}
