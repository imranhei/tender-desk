import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'demo_tenders.dart';
import 'models.dart';

class RepositoryException implements Exception {
  const RepositoryException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

/// The screens depend on this interface, so a backend adapter can be added later.
abstract interface class TenderRepository {
  Future<DashboardSummary> dashboard();
  Future<TenderPage> tenders({
    required TenderTab tab,
    String query = '',
    String fitFor = '',
    int page = 1,
  });
  Future<Tender> tender(int id);
  Future<Tender> update(int id, Map<String, dynamic> changes);
  Future<void> resetDemoData();
  void close();
}

/// Entirely local sample data. No HTTP, credentials, database or scheduled jobs.
/// Samples and edits remain on this device until Reset demo data is selected.
class DemoTenderRepository implements TenderRepository {
  DemoTenderRepository({
    SharedPreferences? preferences,
    DateTime Function()? now,
  })  : _preferences = preferences,
        _now = now ?? DateTime.now;

  static const storageKey = 'tender_desk_ui_demo_v1';
  static const cacheVersion = 1;
  static const pageSize = 6;
  final DateTime Function() _now;
  SharedPreferences? _preferences;
  List<Map<String, dynamic>>? _rows;
  Future<void> _queue = Future<void>.value();

  // Serialize reads and writes so simultaneous card edits cannot lose changes.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        result.complete(await action());
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  Future<SharedPreferences> _prefs() async {
    try {
      return _preferences ??= await SharedPreferences.getInstance();
    } catch (_) {
      throw const RepositoryException(
        'Local storage is unavailable. Reopen the app and try again.',
      );
    }
  }

  Future<void> _persist(List<Map<String, dynamic>> rows) async {
    final prefs = await _prefs();
    try {
      final saved = await prefs.setString(
        storageKey,
        jsonEncode({'version': cacheVersion, 'items': rows}),
      );
      if (!saved) throw const FormatException('Storage write failed');
    } catch (_) {
      throw const RepositoryException(
        'Could not save demo changes on this device. Please try again.',
      );
    }
  }

  Future<void> _load() async {
    if (_rows != null) return;
    final prefs = await _prefs();
    final saved = prefs.getString(storageKey);
    if (saved == null) {
      final seed = createDemoTenders(_now());
      await _persist(seed);
      _rows = seed;
      return;
    }
    try {
      final raw = jsonDecode(saved);
      if (raw is! Map ||
          raw['version'] != cacheVersion ||
          raw['items'] is! List) {
        throw const FormatException('Unsupported demo cache');
      }
      final rows = (raw['items'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final ids = <int>{};
      for (final row in rows) {
        final tender = Tender.fromJson(row);
        if (!ids.add(tender.id) ||
            row['is_favorite'] is! bool ||
            row['fit_for'] is! List ||
            tender.addedAt == null) {
          throw const FormatException('Invalid demo record');
        }
      }
      _rows = rows;
    } catch (_) {
      throw const RepositoryException(
        'Saved demo data could not be read. Open Demo options and reset the examples.',
      );
    }
  }

  bool _isOpen(Map<String, dynamic> row, DateTime now) {
    final status = '${row['source_status']}'.trim().toLowerCase();
    final closing = DateTime.tryParse('${row['closing_at']}');
    return const {'current', 'open', 'opening', 'published'}.contains(status) &&
        (closing == null || closing.isAfter(now));
  }

  Tender _tender(Map<String, dynamic> row, DateTime now) =>
      Tender.fromJson({...row, 'is_open': _isOpen(row, now)});

  bool _inTab(Map<String, dynamic> row, TenderTab tab, DateTime now) {
    if (tab == TenderTab.favorite) return row['is_favorite'] == true;
    if (!_isOpen(row, now)) return false;
    if (tab == TenderTab.opening) return true;
    final closing = DateTime.tryParse('${row['closing_at']}');
    return closing != null &&
        !closing.isAfter(now.add(const Duration(days: 3)));
  }

  DateTime _opening(Map<String, dynamic> row) =>
      DateTime.tryParse('${row['release_date']}') ??
      DateTime.tryParse('${row['added_at']}') ??
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  @override
  Future<DashboardSummary> dashboard() => _serial(() async {
        await _load();
        final now = _now().toUtc();
        int count(TenderTab tab) =>
            _rows!.where((row) => _inTab(row, tab, now)).length;
        return DashboardSummary(
          openingCount: count(TenderTab.opening),
          favoriteCount: count(TenderTab.favorite),
          closingSoonCount: count(TenderTab.closingSoon),
          closingSoonDays: 3,
          retentionDays: 10,
          scheduleTimezone: 'Asia/Dhaka',
          syncHour: 14,
          syncMinute: 0,
          cbdName: 'CBD',
          retentionIncludesFavorites: false,
        );
      });

  @override
  Future<TenderPage> tenders({
    required TenderTab tab,
    String query = '',
    String fitFor = '',
    int page = 1,
  }) =>
      _serial(() async {
        await _load();
        if (page < 1) {
          throw const RepositoryException('Page must be at least 1.');
        }
        final now = _now().toUtc();
        final term = query.trim().toLowerCase();
        final rows = _rows!.where((row) {
          if (!_inTab(row, tab, now)) return false;
          if (fitFor.isNotEmpty && !(row['fit_for'] as List).contains(fitFor)) {
            return false;
          }
          if (term.isEmpty) return true;
          return [
            'title',
            'reference',
            'source',
            'description',
            'agency',
            'work_type',
            'location',
          ]
              .map((key) => '${row[key] ?? ''}')
              .join(' ')
              .toLowerCase()
              .contains(term);
        }).toList();
        rows.sort((a, b) {
          final int order;
          if (tab == TenderTab.closingSoon) {
            order = DateTime.parse(a['closing_at'] as String)
                .compareTo(DateTime.parse(b['closing_at'] as String));
          } else if (tab == TenderTab.favorite) {
            order = DateTime.parse(b['updated_at'] as String)
                .compareTo(DateTime.parse(a['updated_at'] as String));
          } else {
            order = _opening(b).compareTo(_opening(a));
          }
          return order != 0
              ? order
              : (a['id'] as int).compareTo(b['id'] as int);
        });
        return TenderPage(
          items: rows
              .skip((page - 1) * pageSize)
              .take(pageSize)
              .map((row) => _tender(row, now))
              .toList(),
          total: rows.length,
          page: page,
          pageSize: pageSize,
          hasMore: page * pageSize < rows.length,
        );
      });

  @override
  Future<Tender> tender(int id) => _serial(() async {
        await _load();
        final index = _rows!.indexWhere((row) => row['id'] == id);
        if (index < 0) {
          throw const RepositoryException(
            'This sample tender was not found.',
            statusCode: 404,
          );
        }
        return _tender(_rows![index], _now().toUtc());
      });

  @override
  Future<Tender> update(int id, Map<String, dynamic> changes) => _serial(
        () async {
          await _load();
          final index = _rows!.indexWhere((row) => row['id'] == id);
          if (index < 0) {
            throw const RepositoryException(
              'This sample tender was not found.',
              statusCode: 404,
            );
          }
          const allowed = {
            'fit_for',
            'assigned_person',
            'is_favorite',
            'distance_km',
          };
          if (changes.keys.any((key) => !allowed.contains(key))) {
            throw const RepositoryException(
                'That sample field cannot be edited.');
          }
          final next = Map<String, dynamic>.from(_rows![index]);
          if (changes.containsKey('fit_for')) {
            final fits = changes['fit_for'];
            if (fits is! List ||
                fits.any(
                    (fit) => fit is! String || !companyFits.contains(fit))) {
              throw const RepositoryException('Choose Ampec, TEC or IoT.');
            }
            next['fit_for'] = companyFits.where(fits.contains).toList();
          }
          if (changes.containsKey('assigned_person')) {
            final person = changes['assigned_person'];
            if (person != null && (person is! String || person.length > 150)) {
              throw const RepositoryException(
                  'Enter a name up to 150 characters.');
            }
            final value = (person as String?)?.trim();
            next['assigned_person'] =
                value == null || value.isEmpty ? null : value;
          }
          if (changes.containsKey('is_favorite')) {
            if (changes['is_favorite'] is! bool) {
              throw const RepositoryException('Favorite must be on or off.');
            }
            next['is_favorite'] = changes['is_favorite'];
          }
          if (changes.containsKey('distance_km')) {
            final distance = changes['distance_km'];
            if (distance != null &&
                (distance is! num ||
                    !distance.isFinite ||
                    distance < 0 ||
                    distance > 100000)) {
              throw const RepositoryException(
                'Enter a distance from 0 to 100,000 km, or leave it blank.',
              );
            }
            next['distance_km'] = distance;
            next['distance_method'] = distance == null ? null : 'manual';
          }
          final now = _now().toUtc();
          if (changes.isNotEmpty) next['updated_at'] = now.toIso8601String();
          final updatedRows = List<Map<String, dynamic>>.of(_rows!);
          updatedRows[index] = next;
          await _persist(updatedRows);
          _rows = updatedRows;
          return _tender(next, now);
        },
      );

  @override
  Future<void> resetDemoData() => _serial(() async {
        final seed = createDemoTenders(_now());
        await _persist(seed);
        _rows = seed;
      });

  @override
  void close() {
    // No network client or background task exists in this implementation.
  }
}
