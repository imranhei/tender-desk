import 'package:flutter_test/flutter_test.dart';
import 'package:tender_mobile/models.dart';

import 'test_data.dart';

void main() {
  test('opening uses release date without changing its calendar date', () {
    final tender = Tender.fromJson(exampleTender());
    expect(tender.openingDateDisplay, '14 Dec 2026');
    expect(tender.openingDateLabel, 'Released');
  });

  test('missing release date falls back to added timestamp in ACST', () {
    final tender = Tender.fromJson(
      exampleTender()
        ..['release_date'] = null
        ..['added_at'] = '2026-12-13T17:00:00Z',
    );
    expect(tender.openingDateDisplay, '14 Dec 2026');
    expect(tender.openingDateLabel, 'Added');
  });

  test('closing time always uses NT ACST, independent of phone timezone', () {
    expect(
      formatAcstDateTime(DateTime.parse('2026-12-17T04:30:00Z')),
      '17 Dec 2026 · 2:00 pm ACST',
    );
  });

  test('unknown distance is not replaced with a fabricated zero', () {
    expect(Tender.fromJson(exampleTender()).distanceDisplay, 'Not set');
    expect(
      Tender.fromJson(exampleTender()..['distance_km'] = 0).distanceDisplay,
      '0 km',
    );
  });

  test('dashboard exposes counts for each tab', () {
    final summary = DashboardSummary.fromJson(exampleDashboard());
    expect(summary.countFor(TenderTab.opening), 1);
    expect(summary.countFor(TenderTab.favorite), 0);
    expect(summary.countFor(TenderTab.closingSoon), 1);
    expect(summary.closingSoonDays, 3);
  });

  test('invalid tender identifiers cannot silently enter the list', () {
    expect(
      () => Tender.fromJson({'title': 'Bad response'}),
      throwsFormatException,
    );
  });
}
