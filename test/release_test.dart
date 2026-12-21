import 'package:flutter/services.dart';
import 'package:tender_mobile/nt_tender_repository.dart';
import 'package:tender_mobile/sheets.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tender_mobile/main.dart';
import 'package:tender_mobile/models.dart';
import 'package:tender_mobile/saved_login.dart';
import 'package:tender_mobile/session.dart';
import 'package:tender_mobile/tender_png.dart';
import 'package:tender_mobile/websites.dart';
import 'mobile_test.dart' show response, pair, siteData, row;
import 'test_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });
  test(
      'Existing email accounts use the email API and legacy saved login is retained',
      () async {
    final s = Session(client: MockClient((r) async {
      expect(jsonDecode(r.body),
          {'email': 'reader@example.test', 'password': 'secret-test'});
      return response(pair(1, 'ok'));
    }));
    addTearDown(s.dispose);
    await s.login(' reader@example.test ', 'secret-test');
    final saved = SavedLogin(s.base);
    FlutterSecureStorage.setMockInitialValues({
      saved.key: jsonEncode(
          {'email': 'reader@example.test', 'password': 'secret-test'})
    });
    expect(await saved.read(), ('reader@example.test', 'secret-test'));
    await saved.save('reader', 'secret-test');
    expect(await saved.read(), ('reader', 'secret-test'));
  });
  testWidgets('Username remains when returning from password recovery',
      (tester) async {
    final s = Session(client: MockClient((r) async {
      expect(r.url.path, '/api/auth/forgot-password');
      expect(jsonDecode(r.body), {'email': 'reader@example.test'});
      return response({'status_code': 200});
    }));
    addTearDown(s.dispose);
    await tester.pumpWidget(TenderDeskApp(session: s));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('username')), 'reader');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('recovery-email')), 'reader@example.test');
    await tester.tap(find.text('Request reset code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Back to sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to sign in'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('username')))
            .controller!
            .text,
        'reader');
  });
  test('Ten calendar days include today across year and leap boundaries', () {
    expect(WebsiteDirectory.lastTen(DateTime.utc(2027, 1, 5)).fields,
        {'published_from': '2026-12-27', 'published_to': '2027-01-05'});
    expect(
        WebsiteDirectory.lastTen(DateTime.utc(2024, 3, 9))
            .fields['published_from'],
        '2024-02-29');
  });
  testWidgets(
      'Only active sources are displayed and ten-day badge filters the list',
      (tester) async {
    Map? list;
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      final body = jsonDecode(r.body) as Map;
      if (body['summary_only'] == true) {
        return response({
          ...siteData(),
          'source_counts': body.containsKey('published_from')
              ? {'vendorpanel': 28, 'wa_tenders': 4}
              : {'vendorpanel': 1, 'vic_tenders': 0}
        });
      }
      list = body;
      return response({'results': [], 'has_more': false, 'total': 0});
    }));
    addTearDown(s.dispose);
    await s.login('user@example.test', 'test');
    await tester.pumpWidget(TenderDeskApp(session: s));
    await tester.pumpAndSettle();
    expect(find.text('32'), findsOneWidget);
    expect(find.text('Tenders WA'), findsOneWidget);
    expect(find.text('Victoria Tenders'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('wa_tenders-2')));
    await tester.pumpAndSettle();
    expect(list, {
      'source_id': 'wa_tenders',
      'tab': 'opening',
      ...WebsiteDirectory.lastTen(
              DateTime.now().toUtc().add(const Duration(hours: 6)))
          .fields
    });
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'Remember me persists only a successful sign-in and supports removal',
      (tester) async {
    var allowed = false;
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) {
        expect(jsonDecode(r.body),
            {'username': 'reader', 'password': 'secret-test'});
        return allowed ? response(pair(1, 'ok')) : response({}, 401);
      }
      return response(siteData());
    }));
    addTearDown(s.dispose);
    final saved = SavedLogin(s.base);
    await tester.pumpWidget(TenderDeskApp(session: s));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('username')), 'reader');
    await tester.enterText(
        find.byKey(const ValueKey('password')), 'secret-test');
    await tester.tap(find.text('Remember me'));
    Future<void> login() async {
      await tester.ensureVisible(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
    }

    await login();
    expect(await saved.read(), isNull);
    allowed = true;
    await login();
    expect(await saved.read(), ('reader', 'secret-test'));
    await s.logout();
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('password')))
            .controller!
            .text,
        'secret-test');
    await tester.tap(find.text('Remember me'));
    await tester.pumpAndSettle();
    expect(await saved.read(), isNull);
  });
  test(
      'PNG includes assessment, dates, source and full scope, with multiple pages for long text',
      () async {
    final data = {
      ...exampleTender(favorite: true),
      'fit_for': ['Ampec', 'TEC'],
      'assigned_person': 'Sam',
      'distance_km': 23.5
    };
    final t = Tender.fromJson(data);
    final fields =
        Map.fromEntries(tenderFields(t).map((f) => MapEntry(f.$1, f.$2)));
    expect(fields['Fit with'], 'Ampec, TEC');
    expect(fields['Assigned person'], 'Sam');
    expect(fields['CBD distance'], '23.5 km');
    expect(fields['Tender URL'], t.sourceUrl);
    expect(fields['Scope of work'], t.description);
    final short = await TenderPng().render(t);
    expect(short.first.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final pages = await TenderPng().render(Tender.fromJson({
      ...data,
      'description': 'Electrical work, cabling and installation. 🔧\n' * 100
    }));
    expect(pages.length, greaterThan(short.length));
    for (final image in pages) {
      expect(image.buffer.asByteData().getUint32(16), 1080);
    }
  });
  testWidgets(
      'Details open a preview and send only confirmed PNG bytes to Android',
      (tester) async {
    final record = Tender.fromJson({
      ...exampleTender(favorite: true),
      'assigned_person': 'Alice',
      'fit_for': ['IoT'],
      'distance_km': 12
    });
    const channel = MethodChannel('au.com.tec.tender_mobile/png');
    MethodCall? received;
    final bridge =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bridge.setMockMethodCallHandler(channel, (method) async {
      received = method;
      return null;
    });
    addTearDown(() => bridge.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () =>
                        showTenderDetails(ctx, record, (t, _) async => t),
                    child: const Text('Open details'))))));
    await tester.tap(find.text('Open details'));
    await tester.pumpAndSettle();
    final back = find.byKey(const ValueKey('details-back'));
    final share = find.byKey(const ValueKey('details-share'));
    expect(tester.getCenter(back).dx, lessThan(tester.getCenter(share).dx));
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(share, findsNothing);
    await tester.tap(find.text('Open details'));
    await tester.pumpAndSettle();
    await tester.tap(share);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 50 && find.byType(Image).evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('PNG preview'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(received, isNull);
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump();
    expect(received?.method, 'share');
    expect(((received!.arguments as List).first as Uint8List).take(8),
        [137, 80, 78, 71, 13, 10, 26, 10]);
  });

  test('The detail response keeps workflow fields supplied with the list',
      () async {
    final record = row('vendorpanel', 1);
    final s = Session(client: MockClient((r) async {
      if (r.url.path.endsWith('login')) return response(pair(1, 'access'));
      if (r.url.path.endsWith('/all')) {
        return response({
          'results': [
            {
              ...record,
              'workflow': {
                'assigned_person': 'Sam',
                'fit_with': ['IoT'],
                'manual_distance_km': 9
              }
            }
          ],
          'total': 1,
          'has_more': false
        });
      }
      return response({'result': record});
    }));
    addTearDown(s.dispose);
    await s.login('test@example.test', 'example');
    final dir = WebsiteDirectory(s);
    addTearDown(dir.dispose);
    final repo = NtTenderRepository(s, dir);
    addTearDown(repo.close);
    final result = await repo.tenders(tab: TenderTab.opening, page: 1);
    final details = await repo.tender(result.items.first.id);
    expect(details.fitFor, ['IoT']);
    expect(details.assignedPerson, 'Sam');
    expect(details.distanceKm, 9);
  });
}
