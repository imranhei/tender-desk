import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tender_mobile/models.dart';
import 'package:tender_mobile/tender_repository.dart';

import 'support/demo_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final firstLaunch = DateTime.utc(2026, 12, 14, 8);
  late DateTime now;
  late DemoTenderRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = firstLaunch;
    repository = DemoTenderRepository(now: () => now);
  });

  tearDown(() => repository.close());

  test(
    'first launch supplies all tabs and paginates the local examples',
    () async {
      final summary = await repository.dashboard();
      expect(summary.openingCount, 11);
      expect(summary.favoriteCount, 3);
      expect(summary.closingSoonCount, 4);
      expect(summary.lastSync, isNull);
      expect(summary.nextSyncAt, isNull);

      final first = await repository.tenders(tab: TenderTab.opening);
      final second = await repository.tenders(tab: TenderTab.opening, page: 2);
      expect(first.items, hasLength(6));
      expect(first.hasMore, isTrue);
      expect(second.items, hasLength(5));
      expect(second.hasMore, isFalse);
      expect(first.total, 11);
      expect(second.total, 11);
      final all = [...first.items, ...second.items];
      expect(all.map((item) => item.id).toSet(), hasLength(11));
      for (final item in all) {
        expect(item.source, 'NT');
        expect(item.reference, startsWith('DEMO-'));
        expect(item.description, contains('Fictional sample tender'));
        expect(item.sourceUrl, isEmpty);
        expect(item.workType, 'Electrical/Mechanical');
      }
    },
  );

  test('query and company filters intersect within the selected tab', () async {
    final byReference = await repository.tenders(
      tab: TenderTab.opening,
      query: '  demo-003  ',
      fitFor: 'IoT',
    );
    expect(byReference.items.map((item) => item.id), [3]);
    final excluded = await repository.tenders(
      tab: TenderTab.opening,
      query: 'demo-003',
      fitFor: 'Ampec',
    );
    expect(excluded.total, 0);
    expect(excluded.items, isEmpty);

    final savedIot = await repository.tenders(
      tab: TenderTab.favorite,
      fitFor: 'IoT',
    );
    expect(savedIot.items.map((item) => item.id).toSet(), {6, 11});
  });

  test(
    'closing soon excludes closed tenders and orders the nearest first',
    () async {
      final page = await repository.tenders(tab: TenderTab.closingSoon);
      expect(page.items.map((item) => item.id), [2, 3, 1, 8]);
      expect(page.items.every((item) => item.isOpen), isTrue);

      now = firstLaunch.add(const Duration(days: 2));
      final later = await repository.tenders(tab: TenderTab.closingSoon);
      expect(later.items.map((item) => item.id), [8, 12, 4]);
      expect((await repository.tender(1)).isOpen, isFalse);
    },
  );

  test(
    'missing release date uses the added date; unknown distance stays empty',
    () async {
      final missingRelease = await repository.tender(9);
      expect(missingRelease.releaseDate, isNull);
      expect(missingRelease.openingDateLabel, 'Added');
      expect(missingRelease.openingDateDisplay, '13 Dec 2026');
      final unknownDistance = await repository.tender(3);
      expect(unknownDistance.distanceKm, isNull);
      expect(unknownDistance.distanceMethod, isNull);
      expect(unknownDistance.distanceDisplay, 'Not set');
    },
  );

  test(
    'edited favorite, company fit, assignee and distance survive reload',
    () async {
      await repository.update(1, {
        'is_favorite': true,
        'fit_for': ['IoT', 'Ampec', 'IoT'],
        'assigned_person': '  Project owner  ',
        'distance_km': 18.25,
      });
      final reloaded = DemoTenderRepository(now: () => now);
      addTearDown(reloaded.close);
      final saved = await reloaded.tender(1);
      expect(saved.isFavorite, isTrue);
      expect(saved.fitFor, ['Ampec', 'IoT']);
      expect(saved.assignedPerson, 'Project owner');
      expect(saved.distanceKm, 18.25);
      expect(saved.distanceMethod, 'manual');
      expect((await reloaded.dashboard()).favoriteCount, 4);
    },
  );

  test(
    'simultaneous changes on one card do not overwrite each other',
    () async {
      await Future.wait([
        repository.update(1, {
          'fit_for': ['IoT'],
        }),
        repository.update(1, {'distance_km': 11.5}),
        repository.update(1, {'is_favorite': true}),
      ]);
      final saved = await repository.tender(1);
      expect(saved.fitFor, ['IoT']);
      expect(saved.distanceKm, 11.5);
      expect(saved.isFavorite, isTrue);
    },
  );

  test(
    'discard removes a favorite while retaining the tender and edits',
    () async {
      await repository.update(2, {'is_favorite': false});
      final favorites = await repository.tenders(tab: TenderTab.favorite);
      expect(favorites.items.map((item) => item.id), isNot(contains(2)));
      final tender = await repository.tender(2);
      expect(tender.isFavorite, isFalse);
      expect(tender.assignedPerson, 'Alex · demo');
      expect(tender.distanceKm, 24.5);
      expect((await repository.dashboard()).openingCount, 11);
    },
  );

  test('old and closed favorites remain available in Favorite', () async {
    final tender = await repository.tender(11);
    expect(tender.isOpen, isFalse);
    expect(tender.isFavorite, isTrue);
    expect(now.difference(tender.addedAt!).inDays, greaterThan(10));
    final favorites = await repository.tenders(tab: TenderTab.favorite);
    expect(favorites.items.map((item) => item.id), contains(11));
    final opening = await repository.tenders(
      tab: TenderTab.opening,
      query: 'DEMO-011',
    );
    expect(opening.items, isEmpty);
  });

  test(
    'blank assignee and distance can be cleared without a fake zero',
    () async {
      final cleared = await repository.update(2, {
        'assigned_person': '   ',
        'distance_km': null,
        'fit_for': <String>[],
      });
      expect(cleared.assignedPerson, isNull);
      expect(cleared.distanceKm, isNull);
      expect(cleared.distanceMethod, isNull);
      expect(cleared.fitFor, isEmpty);
      final zero = await repository.update(2, {'distance_km': 0});
      expect(zero.distanceKm, 0);
      expect(zero.distanceDisplay, '0 km');
    },
  );

  test(
    'invalid edits fail atomically and the write queue keeps working',
    () async {
      await expectLater(
        repository.update(1, {
          'fit_for': ['IoT'],
          'distance_km': -2,
        }),
        throwsA(isA<RepositoryException>()),
      );
      expect((await repository.tender(1)).fitFor, ['TEC']);
      for (final change in <Map<String, dynamic>>[
        {'distance_km': double.nan},
        {'distance_km': double.infinity},
        {'distance_km': '20'},
        {
          'fit_for': ['Unknown'],
        },
        {'is_favorite': 'true'},
        {'source_url': 'https://example.com'},
        {'assigned_person': 42},
      ]) {
        await expectLater(
          repository.update(1, change),
          throwsA(isA<RepositoryException>()),
        );
      }
      final recovered = await repository.update(1, {'distance_km': 20});
      expect(recovered.distanceKm, 20);
    },
  );

  test('unknown samples and invalid pages produce actionable errors', () async {
    final missing = isA<RepositoryException>().having(
      (error) => error.statusCode,
      'status code',
      404,
    );
    await expectLater(repository.tender(999), throwsA(missing));
    await expectLater(
      repository.update(999, {'is_favorite': true}),
      throwsA(missing),
    );
    await expectLater(
      repository.tenders(tab: TenderTab.opening, page: 0),
      throwsA(isA<RepositoryException>()),
    );
  });

  test(
    'reopening preserves dates; reset refreshes samples and only its own key',
    () async {
      final original = await repository.tender(1);
      await repository.update(1, {'distance_km': 123});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('unrelated_setting', 'keep me');
      now = firstLaunch.add(const Duration(days: 20));
      final reloaded = DemoTenderRepository(now: () => now);
      addTearDown(reloaded.close);
      final retained = await reloaded.tender(1);
      expect(retained.addedAt, original.addedAt);
      expect(retained.closingAt, original.closingAt);
      expect(retained.distanceKm, 123);
      expect((await reloaded.dashboard()).favoriteCount, 3);

      await reloaded.resetDemoData();
      final fresh = await reloaded.tender(1);
      expect(fresh.addedAt, now);
      expect(fresh.distanceKm, 8.5);
      expect(fresh.isFavorite, isFalse);
      expect((await reloaded.dashboard()).openingCount, 11);
      expect(prefs.getString('unrelated_setting'), 'keep me');
    },
  );

  test('unsupported cache is preserved until explicitly reset', () async {
    final prefs = await SharedPreferences.getInstance();
    final unsupported = jsonEncode({'version': 999, 'items': []});
    await prefs.setString(DemoTenderRepository.storageKey, unsupported);
    await expectLater(
      repository.dashboard(),
      throwsA(isA<RepositoryException>()),
    );
    expect(prefs.getString(DemoTenderRepository.storageKey), unsupported);
    await repository.resetDemoData();
    expect((await repository.dashboard()).openingCount, 11);
    final cache = jsonDecode(prefs.getString(DemoTenderRepository.storageKey)!);
    expect(cache['version'], DemoTenderRepository.cacheVersion);
  });

  test(
    'malformed cache is reported instead of silently losing local edits',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(DemoTenderRepository.storageKey, 'not valid JSON');
      await expectLater(
        repository.tenders(tab: TenderTab.opening),
        throwsA(isA<RepositoryException>()),
      );
      expect(
        prefs.getString(DemoTenderRepository.storageKey),
        'not valid JSON',
      );
    },
  );
}
