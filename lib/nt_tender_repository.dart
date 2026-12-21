import 'dart:async';
import 'dart:convert';

import 'session.dart';
import 'websites.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'tender_repository.dart';

/// Reads a unified backend list; details remain source-specific.
/// The historical class name is retained for dashboard compatibility.
/// Workflow edits remain local and are namespaced by source.
class NtTenderRepository implements TenderRepository {
  NtTenderRepository(this.session, this.directory)
      : _memberId = session.user!.id;
  final Session session;
  final WebsiteDirectory directory;
  final int _memberId;
  static const int _pageSize = 50;
  final Map<int, Map<String, dynamic>> _rows = {};
  Map<String, dynamic> _edits = {};
  SharedPreferences? _prefs;
  Future<void>? _initial;
  final Map<int, String> _cursors = {};
  String? _pageQuery;
  int _total = 0, _generation = 0;
  Future<void> _queue = Future<void>.value();

  String get _storageKey => 'nt_local_workflow_v2:${session.base}:$_memberId';

  // Preferences saved before login had no account identifier. Only transfer
  // these after a deliberate, one-time confirmation on the original device.
  String get _legacyKey => 'nt_local_workflow_v1:${session.base}';
  Future<bool> hasLegacyEdits() async {
    await _load();
    return _prefs!.containsKey(_legacyKey);
  }

  Future<void> importLegacyEdits() => _serial(() async {
        await _load();
        final data = _prefs!.getString(_legacyKey);
        if (data == null) return;
        final merged = decodeObject(data);
        for (final entry in _edits.entries) {
          final old = merged[entry.key];
          final current = entry.value;
          merged[entry.key] =
              old is Map && current is Map ? {...old, ...current} : current;
        }
        if (!await _prefs!.setString(_storageKey, jsonEncode(merged))) {
          throw const RepositoryException('Could not save edits.');
        }
        _edits = merged;
        if (!await _prefs!.remove(_legacyKey)) {
          throw const RepositoryException(
            'Edits imported. The old copy could not be removed.',
          );
        }
      });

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
            parsed.microsecond,
          );
  }

  static String? _release(Object? value, {required bool nt}) {
    if (value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return value;
    }
    final date = _utc(value);
    if (date == null) return null;
    return (nt ? inAcst(date) : date.toUtc()).toIso8601String().substring(
          0,
          10,
        );
  }

  static String websiteLabel(String sourceId) => switch (sourceId) {
        'nt_tenders' => 'NT',
        'vendorpanel' => 'VendorPanel',
        'nsw_tenders' => 'NSW Tenders',
        'vic_tenders' => 'VIC Tenders',
        'austender' => 'AusTender',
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

  static Map<String, dynamic> _map(
    Map<String, dynamic> row, {
    required bool nt,
  }) {
    final rawId = int.tryParse('${row['id']}');
    if (rawId == null || rawId <= 0 || rawId > 4503599627370495) {
      throw const RepositoryException('Invalid tender database ID.');
    }
    final sourceId = '${row['source_id'] ?? ''}'.trim();
    if (sourceId.isEmpty || (nt != (sourceId == 'nt_tenders'))) {
      throw RepositoryException('Unexpected tender source: $sourceId.');
    }
    final categories = row['categories'];
    final workflow = row['workflow'];
    final info = {...row, if (workflow is Map) ...workflow};
    final fits = info['fit_for'] ?? info['fit_with'];
    final manual = info['manual_distance_km'] ?? info['distance_from_cbd'];
    final person = info['assigned_person'];
    final closing = _utc(row['closing_at']);
    final status = '${row['status'] ?? ''}';
    return {
      'id': rawId * 2 + (nt ? 0 : 1),
      'database_id': rawId,
      'source_id': sourceId,
      'title': row['title'],
      'source': websiteLabel(sourceId),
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
      'closing_date': row['closing_date'],
      'expires_at': _utc(row['expires_at'])?.toIso8601String(),
      'source_status': status,
      'location': row['location'],
      'region': row['state'],
      'distance_km': manual ?? row['distance_km'],
      'distance_method': manual != null
          ? 'manual'
          : row['distance_method'] is String
              ? row['distance_method']
              : null,
      'cbd_name': manual != null || row['distance_method'] == 'manual'
          ? 'CBD'
          : row['cbd_name'] ?? (row['distance_km'] == null ? 'CBD' : 'Office'),
      'fit_for': fits is List
          ? fits
          : fits is String
              ? fits.split(',').map((e) => e.trim()).toList()
              : <String>[],
      'assigned_person': person is String ? person : null,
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
      if (edit is Map && edit.containsKey('distance_km')) 'cbd_name': 'CBD',
      'is_open':
          row['is_open'] == true && (expires == null || expires.isAfter(now)),
    });
  }

  Future<void> _load() =>
      _initial ??= _loadLocal().whenComplete(() => _initial = null);
  Future<void> _loadLocal() async {
    if (_prefs != null) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);
    _edits = saved == null ? {} : decodeObject(saved);
    _prefs = prefs;
  }

  List<String> get _favoriteKeys => _edits.entries
      .where(
        (entry) => entry.value is Map && entry.value['is_favorite'] == true,
      )
      .map((entry) => entry.key)
      .toList();

  List<String> _fitKeys(String fit) => _edits.entries
      .where(
        (entry) =>
            entry.value is Map &&
            entry.value['fit_for'] is List &&
            (entry.value['fit_for'] as List).contains(fit),
      )
      .map((entry) => entry.key)
      .toList();

  @override
  Future<DashboardSummary> dashboard() => dashboardForWebsite('all');

  Future<DashboardSummary> dashboardForWebsite(
    String website, {
    String query = '',
  }) async {
    final period = directory.period;
    await _load();
    final favorites = _favoriteKeys;
    final data = await session.api(
      '/api/tenders/all',
      body: {
        'summary_only': true,
        'source_id': website,
        ...period.fields,
        if (favorites.isNotEmpty) 'favorite_keys': favorites,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final counts = data['tab_counts'];
    if (counts is! Map ||
        TenderTab.values.any(
            (tab) => tab != TenderTab.all && counts[tab.apiValue] is! int)) {
      throw const RepositoryException('Invalid tender totals. Please retry.');
    }
    final sources = data['source_counts'];
    int? total;
    if (sources is Map && query.trim().isEmpty) {
      if (website == 'all') {
        total = sources.entries
            .where((entry) => entry.key != 'all' && entry.key != 'manual')
            .map((entry) => entry.value)
            .whereType<int>()
            .fold<int>(0, (a, b) => a + b);
      } else if (sources[website] is int) {
        total = sources[website] as int;
      }
    }
    return DashboardSummary.fromJson({
      'all_count': total,
      'opening_count': counts['opening'],
      'favorite_count': counts['favorite'],
      'closing_soon_count': counts['closing_soon'],
    });
  }

  @override
  Future<TenderPage> tenders({
    required TenderTab tab,
    String query = '',
    String fitFor = '',
    String website = 'all',
    int page = 1,
  }) async {
    final generation = page == 1 ? ++_generation : _generation;
    final period = directory.period;
    await _load();
    if (generation != _generation || directory.period != period) {
      throw const RepositoryException('Filters changed. Refresh to continue.');
    }
    if (page < 1) throw const RepositoryException('Invalid page.');
    final tabName = tab.apiValue;
    final source = website;
    final term = query.trim();
    final signature =
        jsonEncode([tabName, source, term, fitFor, period.fields]);
    if (page == 1) {
      _cursors.clear();
      _pageQuery = signature;
    } else if (_pageQuery != signature || !_cursors.containsKey(page)) {
      throw const RepositoryException('List changed. Refresh to continue.');
    }
    final cursor = _cursors[page];
    final body = await session.api(
      '/api/tenders/all',
      body: {
        'source_id': source,
        'tab': tabName,
        ...period.fields,
        if (term.isNotEmpty) 'q': term,
        if (tab == TenderTab.favorite) 'favorite_keys': _favoriteKeys,
        if (fitFor.isNotEmpty) 'fit_keys': _fitKeys(fitFor),
        if (cursor != null) 'cursor': cursor,
      },
    );
    if (generation != _generation || directory.period != period) {
      throw const RepositoryException('List changed. Refresh to continue.');
    }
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
      final row = _map(
        Map<String, dynamic>.from(item),
        nt: item['storage'] == 'nt',
      );
      final tender = _model(row, now);
      if (source != 'all' && row['source_id'] != source) {
        throw const RepositoryException(
            'Unexpected website in results. Refresh to try again.');
      }
      if (item['combined_id'] != tender.id || rows.containsKey(tender.id)) {
        throw const RepositoryException('Invalid combined tender ID.');
      }
      rows[tender.id] = row;
      items.add(tender);
    }
    if (page == 1) {
      final total = body['total'];
      if (total is! int) {
        throw const RepositoryException('Missing total tender count.');
      }
      _total = total;
      _rows.clear();
    }
    _rows.addAll(rows);
    if (more) _cursors[page + 1] = nextCursor as String;
    return TenderPage(
      items: items,
      total: _total,
      page: page,
      pageSize: _pageSize,
      hasMore: more,
    );
  }

  @override
  Future<Tender> tender(int id) async {
    await _load();
    final previous = _rows[id];
    if (previous == null) {
      throw const RepositoryException('Tender not found.', statusCode: 404);
    }
    final nt = previous['source_id'] == 'nt_tenders';
    final rawId = previous['database_id'];
    final path = nt ? '/api/nt/tenders/$rawId' : '/api/tenders/$rawId';
    final result = (await session.api(path))['result'];
    if (result is! Map) {
      throw const RepositoryException('Invalid tender details.');
    }
    final row = _map(Map<String, dynamic>.from(result), nt: nt);
    // Keep the workflow snapshot if the source-specific detail endpoint omits it.
    final details = {
      ...result,
      if (result['workflow'] is Map) ...result['workflow'] as Map
    };
    if (!details.containsKey('fit_with') && !details.containsKey('fit_for')) {
      row['fit_for'] = previous['fit_for'];
    }
    if (!details.containsKey('assigned_person')) {
      row['assigned_person'] = previous['assigned_person'];
    }
    if (row['distance_km'] == null && previous['distance_km'] != null) {
      for (final key in ['distance_km', 'distance_method', 'cbd_name']) {
        row[key] = previous[key];
      }
    }
    final model = _model(row, DateTime.now().toUtc());
    if (model.id != id) {
      throw const RepositoryException('Tender details ID mismatch.');
    }
    _rows[id] = row;
    return model;
  }

  @override
  Future<Tender> update(int id, Map<String, dynamic> changes) => _serial(
        () async {
          await _load();
          final row = _rows[id];
          if (row == null) {
            throw const RepositoryException('Tender not found.',
                statusCode: 404);
          }
          const allowed = {
            'fit_for',
            'assigned_person',
            'is_favorite',
            'distance_km',
          };
          if (changes.keys.any((key) => !allowed.contains(key))) {
            throw const RepositoryException('This field cannot be edited.');
          }
          final key = _editKey(row);
          final previous = _edits[key];
          final edit = <String, dynamic>{
            if (previous is Map) ...Map<String, dynamic>.from(previous),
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
            if (changes['is_favorite'] is! bool) {
              throw const RepositoryException('Invalid favorite value.');
            }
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
                'Enter a distance between 0 and 100,000 km.',
              );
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
        },
      );

  @override
  void close() {
    _generation++;
    _rows.clear();
  }
}
