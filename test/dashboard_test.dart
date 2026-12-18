// Keep this compatibility import for Flutter 3.24–3.50 projects.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tender_mobile/dashboard_page.dart';
import 'package:tender_mobile/models.dart';
import 'package:tender_mobile/tender_repository.dart';

import 'test_data.dart';

class _TestRepository implements TenderRepository {
  _TestRepository({bool favorite = false})
      : record = exampleTender(favorite: favorite)..['source_url'] = '';

  Map<String, dynamic> record;
  final requestedTabs = <TenderTab>[];

  @override
  Future<DashboardSummary> dashboard() async => DashboardSummary.fromJson(
        exampleDashboard(favorite: record['is_favorite'] == true),
      );

  @override
  Future<TenderPage> tenders({
    required TenderTab tab,
    String query = '',
    String fitFor = '',
    int page = 1,
  }) async {
    requestedTabs.add(tab);
    final current = Tender.fromJson(record);
    final include = (tab != TenderTab.favorite || current.isFavorite) &&
        (query.isEmpty ||
            current.title.toLowerCase().contains(query.toLowerCase())) &&
        (fitFor.isEmpty || current.fitFor.contains(fitFor));
    return TenderPage.fromJson({
      'items': include ? [record] : [],
      'total': include ? 1 : 0,
      'page': 1,
      'page_size': 25,
      'has_more': false,
    });
  }

  @override
  Future<Tender> tender(int id) async => Tender.fromJson(record);

  @override
  Future<Tender> update(int id, Map<String, dynamic> changes) async {
    record.addAll(changes);
    return Tender.fromJson(record);
  }

  @override
  void close() {}
}

class _PagedTestRepository extends _TestRepository {
  final records = List.generate(
    6,
    (index) => exampleTender(favorite: true)
      ..['id'] = index + 1
      ..['title'] = 'Paged sample ${index + 1}'
      ..['reference'] = 'DEMO-${index + 1}'
      ..['source_url'] = '',
  );

  @override
  Future<DashboardSummary> dashboard() async => DashboardSummary.fromJson(
        exampleDashboard()
          ..['opening_count'] = records.length
          ..['favorite_count'] =
              records.where((row) => row['is_favorite'] == true).length,
      );

  @override
  Future<TenderPage> tenders({
    required TenderTab tab,
    String query = '',
    String fitFor = '',
    int page = 1,
  }) async {
    const pageSize = 4;
    final rows = records
        .where(
          (row) => tab != TenderTab.favorite || row['is_favorite'] == true,
        )
        .toList();
    return TenderPage.fromJson({
      'items': rows.skip((page - 1) * pageSize).take(pageSize).toList(),
      'total': rows.length,
      'page': page,
      'page_size': pageSize,
      'has_more': page * pageSize < rows.length,
    });
  }

  @override
  Future<Tender> update(int id, Map<String, dynamic> changes) async {
    final row = records.firstWhere((row) => row['id'] == id);
    row.addAll(changes);
    return Tender.fromJson(row);
  }
}

Future<void> _mount(WidgetTester tester, _TestRepository repository) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: TenderDashboard(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('discard does not skip the next favorite at a page boundary',
      (tester) async {
    final repository = _PagedTestRepository();
    await _mount(tester, repository);
    await tester.tap(find.text('Favorite').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Discard').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Discard').first);
    await tester.pumpAndSettle();
    expect(repository.records.first['is_favorite'], isFalse);
    await tester.scrollUntilVisible(
      find.text('Paged sample 5'),
      250,
      scrollable: find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      ),
      maxScrolls: 20,
    );
    await tester.pumpAndSettle();
    expect(find.text('Paged sample 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard loads all three tabs without demo controls', (
    tester,
  ) async {
    await _mount(tester, _TestRepository());
    expect(find.text('Opening'), findsOneWidget);
    expect(find.text('Closing Soon'), findsOneWidget);
    expect(find.text('Favorite'), findsWidgets);
    expect(find.text('Example switchboard maintenance'), findsOneWidget);
    expect(find.text('Opening · released'), findsOneWidget);
    expect(find.text('14 Dec 2026'), findsOneWidget);
    expect(find.textContaining('CBD: Not set', findRichText: true),
        findsOneWidget);
    expect(find.text('UI demo'), findsNothing);
    expect(find.text('Sample tenders · on this device'), findsNothing);
    expect(find.byTooltip('Connection settings'), findsNothing);
    expect(find.byTooltip('Collect new tenders'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('favorite toggle saves and switches to the favorite list', (
    tester,
  ) async {
    final repository = _TestRepository();
    await _mount(tester, repository);
    final favoriteButton = find.byTooltip('Add to Favorite').first;
    await tester.ensureVisible(favoriteButton);
    await tester.pumpAndSettle();
    await tester.tap(favoriteButton);
    await tester.pumpAndSettle();
    expect(repository.record['is_favorite'], isTrue);
    await tester.tap(find.text('Favorite').first);
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Assigned:', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Discard'), findsOneWidget);
    expect(repository.requestedTabs, contains(TenderTab.favorite));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'favorite editor saves an assignee and discard preserves tender',
    (tester) async {
      final repository = _TestRepository(favorite: true);
      await _mount(tester, repository);
      await tester.tap(find.text('Favorite').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Edit fields').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit fields').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'Ayesha');
      await tester.ensureVisible(find.text('Save changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(repository.record['assigned_person'], 'Ayesha');
      expect(find.textContaining('Ayesha', findRichText: true), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Discard'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Discard'));
      await tester.pumpAndSettle();
      expect(repository.record['is_favorite'], isFalse);
      expect(repository.record['title'], 'Example switchboard maintenance');
      expect(repository.record['assigned_person'], 'Ayesha');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search clears and restores results', (tester) async {
    await _mount(tester, _TestRepository());
    await tester.enterText(find.byType(TextField), 'no results here');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No matching opportunities'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Example switchboard maintenance'), findsOneWidget);
    expect(find.text('Reset demo data'), findsNothing);
  });

  testWidgets('card opens live detail sheet', (tester) async {
    await _mount(tester, _TestRepository());
    await tester.tap(find.text('Example switchboard maintenance').first);
    await tester.pumpAndSettle();
    expect(find.text('Key dates'), findsOneWidget);
    expect(find.text('Sample tender · for UI testing only'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
