import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'tender_repository.dart';

/// Reads a unified backend list; details remain source-specific.
/// The historical class name is retained for dashboard compatibility.
/// Workflow edits remain local and are namespaced by source.
class NtTenderRepository implements TenderRepository {
  NtTenderRepository({http.Client? client}) : _client = client ?? http.Client();

  static const _base = String.fromEnvironment('API_BASE_URL',
      defaultValue: 'http://10.0.2.2:8080');
  static const _token = String.fromEnvironment('API_READ_KEY');
  static const _accessToken = String.fromEnvironment('API_ACCESS_TOKEN');
  String get _credential =>
      _accessToken.trim().isNotEmpty ? _accessToken.trim() : _token.trim();
  static const _pageSize = 50;
  static const _closingDays = 3;
  final http.Client _client;
  final Map<int, Map<String, dynamic>> _rows = {};
  Map<String, dynamic> _edits = {};
  SharedPreferences? _prefs;
  final Map<String, String> _sources = {
    'NT': 'nt_tenders',
    'VendorPanel': 'vendorpanel',
  };
  final Map<int, String> _cursors = {};
  String? _pageQuery;
  int _total = 0;
  Future<void> _queue = Future<void>.value();

  String get _storageKey =>
      'nt_local_workflow_v1:${_base.replaceAll(RegExp(r'/+$'), '')}';

  /// The dashboard calls this before an explicit refresh or app resume.
  void invalidate() {
    // Page 1 always resets its cursor; retain displayed rows until replaced.
  }

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        result.complete(await work());
      } catch (e, stack) {
        result.completeError(e, stack);
      }
    });
    return result.future;
  }

  Future<Map<String, dynamic>> _get(String path,
      [Map<String, String>? params, Map<String, dynamic>? payload]) async {
    final root = _base.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$root$path').replace(queryParameters: params);
    if (_credential.isEmpty) {
      throw const RepositoryException(
          'Authentication is not configured. Supply a development read key or a user access token.');
    }
    final timer = Stopwatch()..start();
    final headers = {
      'Accept': 'application/json',
      'Authorization': 'Bearer $_credential',
      'Connection': 'close',
      if (payload != null) 'Content-Type': 'application/json',
    };
    Future<http.Response> send() => (payload == null
            ? _client.get(uri, headers: headers)
            : _client.post(uri, headers: headers, body: jsonEncode(payload)))
        .timeout(const Duration(seconds: 90));
    late http.Response response;
    try {
      // Both methods here are read-only; retry a dropped connection once.
      try {
        response = await send();
      } on http.ClientException {
        response = await send();
      }
    } catch (error) {
      throw RepositoryException(
          'TenderAI request failed: $uri\n${error.runtimeType}: $error');
    } finally {
      timer.stop();
      print(
          'TenderAI ${payload == null ? 'GET' : 'POST'} $uri: ${timer.elapsedMilliseconds} ms');
    }
    print(
        'TenderAI HTTP ${response.statusCode}, ${response.bodyBytes.length} bytes');
    if (response.statusCode == 401) {
      throw const RepositoryException(
        'Authentication failed. Check your API read key, legacy-key setting, or access token.',
        statusCode: 401,
      );
    }
    if (response.statusCode == 403) {
      throw const RepositoryException(
        'Access denied. Your account needs permission to read tenders.',
        statusCode: 403,
      );
    }
    if (response.statusCode != 200) {
      throw RepositoryException(
          'TenderAI returned HTTP ${response.statusCode} for $path.',
          statusCode: response.statusCode);
    }
    try {
      return decodeObject(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const RepositoryException('TenderAI returned invalid JSON.');
    }
  }

  static DateTime? _utc(Object? value) {
    if (value is! String || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    // The API serializes UTC; if its timestamp has no offset, treat it as UTC.
    return parsed.isUtc
        ? parsed
        : DateTime.utc(
            parsed.year,
            parsed.month,
            parsed.day,
            parsed.hour,
            parsed.minute,
            parsed.second,
            parsed.millisecond,
            parsed.microsecond);
  }

  static String? _release(Object? value, {required bool nt}) {
    if (value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return value;
    }
    final date = _utc(value);
    if (date == null) return null;
    return (nt ? inAcst(date) : date.toUtc())
        .toIso8601String()
        .substring(0, 10);
  }

  static String _websiteLabel(String sourceId) => switch (sourceId) {
        'nt_tenders' => 'NT',
        'vendorpanel' => 'VendorPanel',
        'nsw_tenders' => 'NSW Tenders',
        'vic_tenders' => 'VIC Tenders',
        'sa_tenders' => 'SA Tenders',
        'wa_tenders' => 'WA Tenders',
        'qld_tenders' => 'QLD Tenders',
        'tas_tenders' => 'TAS Tenders',
        'providers360' => 'Providers360',
        'sl360' => 'SL360',
        'tenderlink_tamworth' => 'TenderLink Tamworth',
        'manual' => 'Manual',
        _ => sourceId,
      };

  /// Includes websites found in the complete loaded snapshot, not only the
  /// current page. NT and VendorPanel stay selectable even if empty.
  List<String> get websiteOptions {
    final labels = _sources.keys.toList();
    labels.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return List.unmodifiable(labels);
  }

  String _sourceId(String website) =>
      website.isEmpty ? 'all' : (_sources[website] ?? website);

  static Map<String, dynamic> _map(Map<String, dynamic> row,
      {required bool nt}) {
    final rawId = int.tryParse('${row['id']}');
    if (rawId == null || rawId <= 0 || rawId > 4503599627370495) {
      throw const RepositoryException('Invalid tender database ID.');
    }
    final sourceId = '${row['source_id'] ?? ''}'.trim();
    if (sourceId.isEmpty || (nt != (sourceId == 'nt_tenders'))) {
      throw RepositoryException('Unexpected tender source: $sourceId.');
    }
    final categories = row['categories'];
    final closing = _utc(row['closing_at']);
    final status = '${row['status'] ?? ''}';
    return {
      'id': rawId * 2 + (nt ? 0 : 1),
      'database_id': rawId,
      'source_id': sourceId,
      'title': row['title'],
      'source': _websiteLabel(sourceId),
      'external_id': '${row['external_id'] ?? ''}',
      'reference': row['reference_no'],
      'source_url': row['tender_url'],
      'description': row['description'],
      'agency': row['organisation'],
      'work_type':
          categories is List ? categories.join(' / ') : '${categories ?? ''}',
      'release_date': _release(row['published_at'], nt: nt),
      'added_at': _utc(row['first_seen_at'])?.toIso8601String(),
      'updated_at': _utc(row['updated_at'])?.toIso8601String(),
      'closing_at': closing?.toIso8601String(),
      'expires_at': _utc(row['expires_at'])?.toIso8601String(),
      'source_status': status,
      'location': row['location'],
      'region': row['state'],
      'distance_km': row['distance_km'],
      'distance_method':
          row['distance_method'] is String ? row['distance_method'] : null,
      'cbd_name': 'CBD',
      'fit_for': <String>[],
      'assigned_person': null,
      'is_favorite': false,
      // Show all stored open records, not only the latest collection.
      'is_open': status == 'open',
    };
  }

  String _editKey(Map<String, dynamic> row) {
    final external = '${row['external_id'] ?? ''}';
    final nt = row['source_id'] == 'nt_tenders';
    final rawId = row['database_id'];
    // Preserve the original NT storage keys, including old ID-only favorites.
    if (nt) return external.isEmpty ? 'id:$rawId' : 'nt:$external';
    final sourceId = row['source_id'];
    return external.isEmpty
        ? '$sourceId:id:$rawId'
        : '$sourceId:external:$external';
  }

  Tender _model(Map<String, dynamic> row, DateTime now) {
    final expires = _utc(row['expires_at']) ?? _utc(row['closing_at']);
    final edit = _edits[_editKey(row)];
    return Tender.fromJson({
      ...row,
      if (edit is Map) ...Map<String, dynamic>.from(edit),
      'is_open':
          row['is_open'] == true && (expires == null || expires.isAfter(now)),
    });
  }

  Future<void> _load() async {
    if (_prefs != null) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);
    _edits = saved == null ? {} : decodeObject(saved);
    _prefs = prefs;
  }

  List<String> get _favoriteKeys => _edits.entries
      .where(
          (entry) => entry.value is Map && entry.value['is_favorite'] == true)
      .map((entry) => entry.key)
      .toList();

  List<String> _fitKeys(String fit) => _edits.entries
      .where((entry) =>
          entry.value is Map &&
          entry.value['fit_for'] is List &&
          (entry.value['fit_for'] as List).contains(fit))
      .map((entry) => entry.key)
      .toList();

  @override
  Future<DashboardSummary> dashboard() => dashboardForWebsite('');

  Future<DashboardSummary> dashboardForWebsite(String website) =>
      _serial(() async {
        await _load();
        final body = await _get('/api/tenders/all', null, {
          'summary_only': true,
          'source_id': _sourceId(website),
          'favorite_keys': _favoriteKeys,
        });
        final counts = body['tab_counts'];
        final sources = body['source_counts'];
        if (counts is! Map || sources is! Map) {
          throw const RepositoryException('Invalid tender summary response.');
        }
        for (final source in sources.keys) {
          final id = '$source';
          _sources[_websiteLabel(id)] = id;
        }
        int count(String name) => int.tryParse('${counts[name]}') ?? 0;
        return DashboardSummary(
          openingCount: count('opening'),
          favoriteCount: count('favorite'),
          closingSoonCount: count('closing_soon'),
          closingSoonDays: _closingDays,
          retentionDays: 10,
          scheduleTimezone: 'Asia/Dhaka',
          syncHour: 14,
          syncMinute: 0,
          cbdName: 'CBD',
          retentionIncludesFavorites: false,
        );
      });

  @override
  Future<TenderPage> tenders(
          {required TenderTab tab,
          String query = '',
          String fitFor = '',
          String website = '',
          int page = 1}) =>
      _serial(() async {
        await _load();
        if (page < 1) throw const RepositoryException('Invalid page.');
        final tabName = switch (tab) {
          TenderTab.opening => 'opening',
          TenderTab.favorite => 'favorite',
          TenderTab.closingSoon => 'closing_soon',
        };
        final source = _sourceId(website);
        final term = query.trim();
        final signature = jsonEncode([tabName, source, term, fitFor]);
        if (page == 1) {
          _cursors.clear();
          _pageQuery = signature;
        } else if (_pageQuery != signature || !_cursors.containsKey(page)) {
          throw const RepositoryException('List changed. Refresh to continue.');
        }
        final cursor = _cursors[page];
        final body = await _get('/api/tenders/all', null, {
          'limit': _pageSize,
          'tab': tabName,
          'source_id': source,
          'q': term,
          if (tab == TenderTab.favorite) 'favorite_keys': _favoriteKeys,
          if (fitFor.isNotEmpty) 'fit_keys': _fitKeys(fitFor),
          if (cursor != null) 'cursor': cursor,
        });
        final results = body['results'];
        final more = body['has_more'];
        final nextCursor = body['next_cursor'];
        if (results is! List ||
            more is! bool ||
            (more && (nextCursor is! String || nextCursor == cursor))) {
          throw const RepositoryException('Invalid tender page response.');
        }
        final now = DateTime.now().toUtc();
        final rows = <int, Map<String, dynamic>>{};
        final items = <Tender>[];
        for (final item in results) {
          if (item is! Map ||
              (item['storage'] != 'nt' && item['storage'] != 'shared')) {
            throw const RepositoryException('Invalid tender record.');
          }
          final row = _map(Map<String, dynamic>.from(item),
              nt: item['storage'] == 'nt');
          final tender = _model(row, now);
          if (item['combined_id'] != tender.id || rows.containsKey(tender.id)) {
            throw const RepositoryException('Invalid combined tender ID.');
          }
          rows[tender.id] = row;
          items.add(tender);
          _sources[tender.source] = '${row['source_id']}';
        }
        if (page == 1) {
          final total = body['total'];
          if (total is! int)
            throw const RepositoryException('Missing total tender count.');
          _total = total;
        }
        _rows.addAll(rows);
        if (more) _cursors[page + 1] = nextCursor as String;
        return TenderPage(
            items: items,
            total: _total,
            page: page,
            pageSize: _pageSize,
            hasMore: more);
      });

  @override
  Future<Tender> tender(int id) => _serial(() async {
        await _load();
        final previous = _rows[id];
        if (previous == null) {
          throw const RepositoryException('Tender not found.', statusCode: 404);
        }
        final nt = previous['source_id'] == 'nt_tenders';
        final rawId = previous['database_id'];
        final path = nt ? '/api/nt/tenders/$rawId' : '/api/tenders/$rawId';
        final result = (await _get(path))['result'];
        if (result is! Map)
          throw const RepositoryException('Invalid tender details.');
        final row = _map(Map<String, dynamic>.from(result), nt: nt);
        final model = _model(row, DateTime.now().toUtc());
        if (model.id != id)
          throw const RepositoryException('Tender details ID mismatch.');
        _rows[id] = row;
        return model;
      });

  @override
  Future<Tender> update(int id, Map<String, dynamic> changes) =>
      _serial(() async {
        await _load();
        final row = _rows[id];
        if (row == null)
          throw const RepositoryException('Tender not found.', statusCode: 404);
        const allowed = {
          'fit_for',
          'assigned_person',
          'is_favorite',
          'distance_km'
        };
        if (changes.keys.any((key) => !allowed.contains(key))) {
          throw const RepositoryException('This field cannot be edited.');
        }
        final key = _editKey(row);
        final previous = _edits[key];
        final edit = <String, dynamic>{
          if (previous is Map) ...Map<String, dynamic>.from(previous)
        };
        if (changes.containsKey('fit_for')) {
          final fits = changes['fit_for'];
          if (fits is! List ||
              fits.any((f) => f is! String || !companyFits.contains(f))) {
            throw const RepositoryException('Choose Ampec, TEC or IoT.');
          }
          edit['fit_for'] = companyFits.where(fits.contains).toList();
        }
        if (changes.containsKey('assigned_person')) {
          final person = changes['assigned_person'];
          if (person != null && (person is! String || person.length > 150)) {
            throw const RepositoryException(
                'Enter a name up to 150 characters.');
          }
          edit['assigned_person'] = (person as String?)?.trim();
        }
        if (changes.containsKey('is_favorite')) {
          if (changes['is_favorite'] is! bool)
            throw const RepositoryException('Invalid favorite value.');
          edit['is_favorite'] = changes['is_favorite'];
        }
        if (changes.containsKey('distance_km')) {
          final distance = changes['distance_km'];
          if (distance != null &&
              (distance is! num ||
                  !distance.isFinite ||
                  distance < 0 ||
                  distance > 100000)) {
            throw const RepositoryException(
                'Enter a distance between 0 and 100,000 km.');
          }
          edit['distance_km'] = distance;
          edit['distance_method'] = distance == null ? null : 'manual';
        }
        edit['updated_at'] = DateTime.now().toUtc().toIso8601String();
        final next = {..._edits, key: edit};
        if (!await _prefs!.setString(_storageKey, jsonEncode(next))) {
          throw const RepositoryException('Could not save local edits.');
        }
        _edits = next;
        return _model(row, DateTime.now().toUtc());
      });

  @override
  Future<void> resetDemoData() => _serial(() async {
        // Compatibility with the old interface; never clears SQL or loads samples.
        invalidate();
        await _load();
      });

  @override
  void close() => _client.close();
}
