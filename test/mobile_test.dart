import 'dart:async';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tender_mobile/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:tender_mobile/published_filter.dart';
import 'package:tender_mobile/session.dart';
import 'package:tender_mobile/models.dart';
import 'package:tender_mobile/nt_tender_repository.dart';
import 'package:tender_mobile/websites.dart';
import 'package:tender_mobile/tender_repository.dart';

http.Response response(Map data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status,
        headers: {'content-type': 'application/json'});

Map pair(int id, String access) => {
      'result': {
        'user': {'id': id, 'name': 'Jane Doe', 'email': 'reader@example.test'},
        'access_token': access,
        'refresh_token': 'refresh-$access'
      }
    };

Map siteData() => {
      'status_code': 200,
      'message': 'OK',
      'source_counts': {
        'vendorpanel': 12,
        'nt_tenders': 7,
        'vic_tenders': 0,
        'austender': 0,
        'sa_tenders': 0,
        'wa_tenders': 0,
      },
      'tab_counts': {'opening': 19, 'favorite': 0, 'closing_soon': 3},
    };
const dailyRequest = {
  'summary_only': true,
  'source_id': 'all',
  'published_date': 'today'
};

Map row(String source, int id) {
  final nt = source == 'nt_tenders';
  return {
    'title': nt ? 'Power upgrade' : 'Panel installation',
    'source_id': source,
    'external_id': 'X$id',
    'id': id,
    'storage': nt ? 'nt' : 'shared',
    'combined_id': id * 2 + (nt ? 0 : 1),
    'status': 'open',
    'reference_no': 'TEST-$id',
    'closing_date': '2027-01-07',
    'closing_at': null,
    'categories': ['Electrical']
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  test('login uses the deployed HTTPS host without following redirects',
      () async {
    final s = Session(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(),
          'https://tenderai.ampecportal.com/api/auth/login');
      expect(request.followRedirects, isFalse);
      expect(request.headers['Content-Type'], startsWith('application/json'));
      return response(pair(1, 'test-token'));
    }));
    addTearDown(s.dispose);
    await s.login('reader@example.test', 'test-only-password');
    expect(s.user?.id, 1);
  });

  test(
      'multiple 401 responses share one refresh and retry with new credentials',
      () async {
    var refresh = 0;
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'first'));
      if (r.url.path.endsWith('refresh')) {
        refresh++;
        expect(jsonDecode(r.body)['refresh_token'], 'refresh-first');
        await Future<void>.delayed(const Duration(milliseconds: 15));
        return response(pair(1, 'second'));
      }
      if (r.headers['Authorization'] == 'Bearer first') {
        return response({}, 401);
      }
      expect(r.headers['Authorization'], 'Bearer second');
      return response({'ok': true});
    }));
    addTearDown(s.dispose);
    await s.login('r@example.test', 'example');
    final results =
        await Future.wait([s.api('/api/auth/me'), s.api('/api/auth/me')]);
    expect(results.every((x) => x['ok'] == true), true);
    expect(refresh, 1);
  });
  test('an expired grant clears authentication', () async {
    final s = Session(
        client: MockClient((r) async => r.url.path.endsWith('login')
            ? response(pair(1, 'first'))
            : response({}, 401)));
    addTearDown(s.dispose);
    await s.login('r@example.test', 'example');
    await expectLater(
        s.api('/api/auth/me'), throwsA(isA<RepositoryException>()));
    expect(s.user, isNull);
  });
  test('local favorites stay separated by source and account', () async {
    var uid = 1;
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(uid, 'access'));
      if (r.url.path.endsWith('logout')) return response({});
      return response({
        'results': [row('nt_tenders', 1), row('vendorpanel', 1)],
        'total': 2,
        'has_more': false
      });
    }));
    addTearDown(s.dispose);
    final d = WebsiteDirectory(s);
    addTearDown(d.dispose);
    await s.login('r@example.test', 'example');
    final first = NtTenderRepository(s, d);
    await first.tenders(tab: TenderTab.opening);
    await first.update(2, {'is_favorite': true, 'assigned_person': 'Anna'});
    final saved =
        await NtTenderRepository(s, d).tenders(tab: TenderTab.opening);
    expect(saved.items.first.assignedPerson, 'Anna');
    expect(saved.items.last.isFavorite, false);
    await s.logout();
    uid = 2;
    await s.login('other@example.test', 'example');
    final other =
        await NtTenderRepository(s, d).tenders(tab: TenderTab.opening);
    expect(other.items.first.isFavorite, false);
  });
  test('import preserves earlier favorites and gives current edits priority',
      () async {
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(7, 'access'));
      return response({
        'results': [row('nt_tenders', 1)],
        'total': 1,
        'has_more': false
      });
    }));
    addTearDown(s.dispose);
    SharedPreferences.setMockInitialValues({
      'nt_local_workflow_v1:${s.base}': jsonEncode({
        'nt:X1': {'is_favorite': true, 'assigned_person': 'Previous'},
      }),
    });
    final d = WebsiteDirectory(s);
    addTearDown(d.dispose);
    await s.login('reader@example.test', 'example');
    final repo = NtTenderRepository(s, d);
    final before = await repo.tenders(tab: TenderTab.opening);
    expect(before.items.single.isFavorite, isFalse);
    expect(await repo.hasLegacyEdits(), isTrue);
    await repo.update(2, {'assigned_person': 'New'});
    await repo.importLegacyEdits();
    expect(await repo.hasLegacyEdits(), isFalse);
    final after =
        await NtTenderRepository(s, d).tenders(tab: TenderTab.opening);
    expect(after.items.single.assignedPerson, 'New');
    expect(after.items.single.isFavorite, isTrue);
  });

  test('failed badge refresh retains last known numbers until a retry',
      () async {
    var requests = 0;
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      requests++;
      if (requests == 2) return response({}, 503);
      return response(siteData());
    }));
    addTearDown(s.dispose);
    final d = WebsiteDirectory(s);
    addTearDown(d.dispose);
    await s.login('reader@example.test', 'example');
    await Future.wait([d.refresh(), d.refresh()]);
    expect(requests, 1);
    expect(d.all.count, 19);
    await d.refresh();
    expect(d.error, isNotNull);
    expect(d.byId('nt_tenders').count, 7);
    await d.refresh();
    expect(d.error, isNull);
    expect(requests, 3);
  });

  testWidgets('password recovery retains the email when returning to login',
      (tester) async {
    final s = Session(client: MockClient((r) async {
      final payload = jsonDecode(r.body);
      if (r.url.path.endsWith('forgot-password')) {
        expect(payload['email'], 'reader@example.test');
      } else {
        expect(r.url.path, '/api/auth/reset-password');
        expect(payload['token'], 'test-reset-code');
        expect(payload['new_password'], 'new test password');
      }
      return response({'status_code': 200});
    }));
    addTearDown(s.dispose);
    await tester.pumpWidget(TenderDeskApp(session: s));
    await tester.pumpAndSettle();
    final email = find.byKey(const ValueKey('username'));
    await tester.enterText(email, 'reader@example.test');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('reader@example.test'), findsOneWidget);
    await tester.tap(find.text('Request reset code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'test-reset-code');
    await tester.enterText(
        find.byKey(const ValueKey('password')), 'new test password');
    await tester.ensureVisible(find.text('Save new password'));
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(find.text('Password changed. Sign in with your new password.'),
        findsOneWidget);
    expect(find.text('reader@example.test'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
      'server contract for today, a published range, search and cursor continuation',
      () async {
    final requests = <Map>[];
    final session = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      expect(r.method, 'POST');
      expect(
          r.url.toString(), 'https://tenderai.ampecportal.com/api/tenders/all');
      final body = jsonDecode(r.body) as Map;
      requests.add(body);
      if (body['summary_only'] == true) return response(siteData());
      final next = body.containsKey('cursor');
      return response({
        'results': [row('vendorpanel', next ? 2 : 1)],
        'has_more': !next,
        'next_cursor': next ? null : 'next-2',
        if (!next) 'total': 2,
      });
    }));
    addTearDown(session.dispose);
    await session.login('reader@example.test', 'example');
    final dir = WebsiteDirectory(session);
    addTearDown(dir.dispose);
    await dir.refresh();
    expect(requests.single, dailyRequest);
    expect(dir.entries.length, 6);
    expect(dir.all.count, 19);
    expect(dir.byId('vendorpanel').count, 12);
    expect(dir.byId('nt_tenders').count, 7);
    expect(dir.byId('vic_tenders').count, 0);
    final repo = NtTenderRepository(session, dir);
    final summary = await repo.dashboard();
    expect(summary.openingCount, 19);
    expect(summary.favoriteCount, 0);
    expect(summary.closingSoonCount, 3);
    expect(summary.allCount, 19);
    final range = PublishedFilter.range(
        DateTime(2026, 12, 1), DateTime(2026, 12, 17, 23, 59));
    await dir.select(range);
    const bounds = {
      'published_from': '2026-12-01',
      'published_to': '2026-12-17'
    };
    expect(
        requests.last, {'summary_only': true, 'source_id': 'all', ...bounds});
    final page = await repo.tenders(tab: TenderTab.all);
    expect(page.hasMore, isTrue);
    expect(requests.last, {'source_id': 'all', 'tab': 'all', ...bounds});
    final more = await repo.tenders(tab: TenderTab.all, page: 2);
    expect(requests.last,
        {'source_id': 'all', 'tab': 'all', ...bounds, 'cursor': 'next-2'});
    expect(more.hasMore, isFalse);
    await repo.tenders(
        tab: TenderTab.opening, website: 'vendorpanel', query: ' lighting ');
    expect(requests.last, {
      'source_id': 'vendorpanel',
      'tab': 'opening',
      ...bounds,
      'q': 'lighting'
    });
    await repo.dashboardForWebsite('vendorpanel', query: 'lighting');
    expect(requests.last, {
      'source_id': 'vendorpanel',
      'summary_only': true,
      ...bounds,
      'q': 'lighting'
    });
    await dir.select(PublishedFilter.any);
    expect(requests.last, {'source_id': 'all', 'summary_only': true});
    await expectLater(
        repo.tenders(
            tab: TenderTab.opening,
            website: 'vendorpanel',
            query: 'lighting',
            page: 2),
        throwsA(isA<RepositoryException>()));
    await repo.tenders(tab: TenderTab.all);
    expect(requests.last, {'source_id': 'all', 'tab': 'all'});
  });

  test('latest published selection wins when requests finish out of order',
      () async {
    final pending = Completer<http.Response>();
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      if (jsonDecode(r.body)['published_date'] == 'today') {
        return pending.future;
      }
      return response({
        'source_counts': {'vendorpanel': 44, 'nt_tenders': 0, 'new_website': 1}
      });
    }));
    addTearDown(s.dispose);
    await s.login('reader@example.test', 'example');
    final d = WebsiteDirectory(s);
    addTearDown(d.dispose);
    final old = d.refresh();
    await d.select(PublishedFilter.any);
    pending.complete(response(siteData()));
    await old;
    expect(d.period, PublishedFilter.any);
    expect(d.all.count, 45);
    expect(d.byId('new_website').count, 1);
    expect(d.byId('nt_tenders').count, 0);
  });

  testWidgets('calendar and original dashboard filter retain the website',
      (tester) async {
    final requests = <Map>[];
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      final data = jsonDecode(r.body) as Map;
      requests.add(data);
      if (data['summary_only'] == true) return response(siteData());
      return response({
        'results': [row('nt_tenders', 1)],
        'has_more': false,
        'total': 1
      });
    }));
    addTearDown(s.dispose);
    await s.login('reader@example.test', 'example');
    await tester.pumpWidget(TenderDeskApp(session: s));
    await tester.pumpAndSettle();
    Future<void> choose(String label) async {
      final calendar = find.byKey(const ValueKey('published-filter'));
      final sourceFilter = find.byKey(const ValueKey('source-filter'));
      await tester.tap(calendar.evaluate().isEmpty ? sourceFilter : calendar);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await choose('Custom date range');
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await tester.tap(find.text('1').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('17').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply').last);
    await tester.pumpAndSettle();
    final selected = requests[requests.length - 2];
    expect(selected.keys, containsAll(['published_from', 'published_to']));
    expect(requests.last.containsKey('published_date'), isFalse);
    final first = selected['published_from'];
    final last = selected['published_to'];
    await tester.tap(find.text('NT Tenders'));
    await tester.pumpAndSettle();
    Map listRequest() => requests.lastWhere((r) => r.containsKey('tab'));
    expect(listRequest(), {
      'source_id': 'nt_tenders',
      'tab': 'opening',
      'published_from': first,
      'published_to': last
    });
    await choose('All dates');
    expect(listRequest(), {'source_id': 'nt_tenders', 'tab': 'opening'});
    await choose('Today');
    expect(listRequest(), {
      'source_id': 'nt_tenders',
      'tab': 'opening',
      'published_date': 'today'
    });
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'opening all websites, clearing and switching sources keep the original dashboard',
      (tester) async {
    final requests = <Map>[];
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      final data = jsonDecode(r.body) as Map;
      if (data['summary_only'] == true) return response(siteData());
      requests.add(data);
      final rows = [row('nt_tenders', 1), row('vendorpanel', 1)]
          .where((r) =>
              data['source_id'] == 'all' || r['source_id'] == data['source_id'])
          .toList();
      return response(
          {'results': rows, 'total': rows.length, 'has_more': false});
    }));
    addTearDown(s.dispose);
    await s.login('reader@example.test', 'example');
    await tester.pumpWidget(TenderDeskApp(session: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VendorPanel'));
    await tester.pumpAndSettle();
    expect(requests.single['source_id'], 'vendorpanel');
    expect(find.text('1 opportunity · VendorPanel'), findsOneWidget);
    await tester.tap(find.text('Clear filter'));
    await tester.pumpAndSettle();
    expect(requests.last['source_id'], 'all');
    expect(find.text('Clear filter'), findsNothing);
    expect(find.text('2 opportunities'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'power');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(requests.last['q'], 'power');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('All websites'));
    await tester.pumpAndSettle();
    expect(requests.last,
        {'source_id': 'all', 'tab': 'opening', 'published_date': 'today'});
    expect(find.text('Power upgrade'), findsOneWidget);
    expect(find.text('Panel installation'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Victoria Tenders'), findsNothing);
    await tester.tap(find.text('NT Tenders'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('source-filter')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('VIC Tenders').last);
    await tester.tap(find.text('VIC Tenders').last);
    await tester.pumpAndSettle();
    expect(requests.last, {
      'source_id': 'vic_tenders',
      'tab': 'opening',
      'published_date': 'today'
    });
    expect(find.text('No matching opportunities'), findsOneWidget);
    expect(find.text('Panel installation'), findsNothing);
    expect(find.text('Power upgrade'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0, 768.0]) {
    testWidgets('login, badges, source filters, tabs and logout at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requests = <Map>[];
      final gate = Completer<void>();
      final s = Session(client: MockClient((r) async {
        final data = jsonDecode(r.body) as Map;
        if (r.url.path == '/api/auth/login') {
          expect(data, {'username': 'reader', 'password': 'test password'});
          return response(pair(1, 'valid'));
        }
        expect(r.headers['Authorization'], 'Bearer valid');
        if (r.url.path == '/api/auth/logout') return response({});
        expect(r.url.path, '/api/tenders/all');
        if (data['summary_only'] == true && data['source_id'] == 'all') {
          expect(
              data,
              anyOf(dailyRequest, {
                'source_id': 'all',
                'summary_only': true,
                ...WebsiteDirectory.lastTen(PublishedFilter.dhakaNow).fields
              }));
          return response(siteData());
        }
        if (data['summary_only'] == true) {
          return response({
            'tab_counts': {'opening': 1, 'favorite': 0, 'closing_soon': 0}
          });
        }
        requests.add(data);
        await gate.future;
        final items = ['opening', 'all'].contains(data['tab'])
            ? [row(data['source_id'], 1)]
            : [];
        return response(
            {'total': items.length, 'results': items, 'has_more': false});
      }));
      addTearDown(s.dispose);
      await tester.pumpWidget(TenderDeskApp(session: s));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('username')), 'reader');
      await tester.enterText(
          find.byKey(const ValueKey('password')), 'test password');
      await tester.ensureVisible(find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Tender websites'), findsOneWidget);
      expect(
          Theme.of(tester.element(find.text('Tender websites')))
              .scaffoldBackgroundColor,
          Colors.white);
      expect(find.text('19'), findsNWidgets(2));
      expect(find.text('7'), findsNWidgets(2));
      expect(find.text('0'), findsNothing);
      expect(find.text('12'), findsNWidgets(2));
      await tester.tap(find.text('NT Tenders'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Loading tenders…'), findsOneWidget);
      final center = tester.getCenter(find.byType(CircularProgressIndicator));
      expect(center.dx, closeTo(width / 2, 1));
      expect(center.dy, closeTo(380, 1));
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Power upgrade'), findsOneWidget);
      expect(find.text('All'), findsNothing);
      expect(find.text('Opening'), findsOneWidget);
      expect(find.text('Favorite'), findsOneWidget);
      expect(find.text('Closing Soon'), findsOneWidget);
      expect(find.text('1 opportunity · NT'), findsOneWidget);
      expect(find.text('Clear filter'), findsOneWidget);
      expect(find.byTooltip('About Tender Mate'), findsOneWidget);
      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
      expect(tester.getTopLeft(find.text('Opening')).dy,
          lessThan(tester.getTopLeft(find.byType(TextField)).dy));
      final theme = Theme.of(tester.element(find.text('Power upgrade')));
      expect(theme.scaffoldBackgroundColor, const Color(0xfff4f7f5));
      expect(theme.colorScheme.primary, const Color(0xff126457));
      expect(tester.widget<AppBar>(find.byType(AppBar)).toolbarHeight, 48);
      await tester.tap(find.byTooltip('Edit fields'));
      await tester.pumpAndSettle();
      expect(
          Theme.of(tester.element(find.text('Save changes')))
              .colorScheme
              .primary,
          const Color(0xff126457));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('7 Jan 2027'), findsOneWidget);
      expect(requests.last, {
        'source_id': 'nt_tenders',
        'tab': 'opening',
        'published_date': 'today'
      });
      expect(requests.last['tab'], 'opening');
      await tester.tap(find.byKey(const ValueKey('source-filter')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('VendorPanel').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('VendorPanel').last);
      await tester.pumpAndSettle();
      expect(requests.last['source_id'], 'vendorpanel');
      expect(find.text('Power upgrade'), findsNothing);
      expect(find.text('Panel installation'), findsOneWidget);
      await tester.tap(find.text('Closing Soon'));
      await tester.pumpAndSettle();
      expect(requests.last['source_id'], 'vendorpanel');
      expect(requests.last['tab'], 'closing_soon');
      await tester.tap(find.text('Favorite'));
      await tester.pumpAndSettle();
      expect(requests.last['source_id'], 'vendorpanel');
      expect(requests.last['tab'], 'favorite');
      expect(requests.every((x) => x['published_date'] == 'today'), isTrue);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Tender websites'), findsOneWidget);
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
