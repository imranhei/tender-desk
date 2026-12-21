import 'dart:async';

import 'package:flutter/foundation.dart';

import 'session.dart';
import 'published_filter.dart';
import 'tender_repository.dart';

class Website {
  const Website(this.id, this.name, this.shortName, this.count,
      [this.tenDays = 0]);
  final String id, name, shortName;
  final int count, tenDays;
  static const labels = <String, (String, String)>{
    'nt_tenders': ('NT Tenders', 'NT'),
    'vendorpanel': ('VendorPanel', 'VP'),
    'vic_tenders': ('Victoria Tenders', 'VIC'),
    'austender': ('AusTender', 'AUS'),
    'sa_tenders': ('SA Tenders', 'SA'),
    'wa_tenders': ('Tenders WA', 'WA'),
    'qld_tenders': ('QTenders', 'QLD'),
    'tas_tenders': ('Tasmanian Tenders', 'TAS'),
    'providers360': ('360 Providers', '360'),
    'sl360': ('SL360', 'SL360'),
    'tenderlink_tamworth': ('TenderLink Tamworth', 'TL'),
    'nsw_tenders': ('NSW Tenders', 'NSW'),
  };
  static const empty = Website('all', 'All websites', 'All', 0);
}

/// The summary contract is shared with the paged list. Website totals
/// are independent of page length and of the overlapping workflow tabs.
class WebsiteDirectory extends ChangeNotifier {
  WebsiteDirectory(this.session, {this.compare = false});
  final bool compare;
  PublishedFilter? recent;
  static PublishedFilter lastTen(DateTime day) => PublishedFilter.range(
      DateTime.utc(day.year, day.month, day.day - 9), day);
  void openPeriod(PublishedFilter next) {
    if (loading) return;
    period = next;
  }

  final Session session;
  List<Website> entries = const [];
  Website all = Website.empty;
  PublishedFilter period = PublishedFilter.today;
  DateTime? date;
  String? error;
  bool loading = false;
  bool _closed = false;
  int _sequence = 0;
  Timer? _midnight;
  Future<void>? _flight;
  PublishedFilter? _requested;

  Website byId(String id) => entries.firstWhere(
        (x) => x.id == id,
        orElse: () {
          if (id == 'all') return all;
          final labels = Website.labels[id];
          return Website(id, labels?.$1 ?? id, labels?.$2 ?? id, 0);
        },
      );

  Future<void> refresh() => _request(_requested ?? period);

  Future<void> select(PublishedFilter value) => _request(value);

  Future<void> _request(PublishedFilter value) {
    if (_closed) return Future.value();
    if (_flight != null && value == _requested) return _flight!;
    final request = ++_sequence;
    _requested = value;
    return _flight = _fetch(value, request).whenComplete(() {
      if (request == _sequence) {
        _requested = null;
        _flight = null;
      }
    });
  }

  Future<void> _fetch(PublishedFilter requested, int request) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final day = PublishedFilter.dhakaNow;
      final ten = lastTen(day);
      Future<Map<String, int>> counts(PublishedFilter filter) async {
        final data = await session.api('/api/tenders/all', body: {
          'summary_only': true,
          'source_id': 'all',
          ...filter.fields,
        });
        final raw = data['source_counts'];
        if (raw is! Map) {
          throw const RepositoryException(
              'Website counts are missing. Please retry.');
        }
        final result = <String, int>{};
        for (final e in raw.entries) {
          final key = e.key, value = e.value;
          if (key is! String ||
              key.trim().isEmpty ||
              value is! int ||
              value < 0) {
            throw const FormatException();
          }
          if (key != 'manual' && key != 'all') result[key] = value;
        }
        return result;
      }

      final results = await Future.wait(
          [counts(requested), if (compare && requested != ten) counts(ten)]);
      if (_closed || request != _sequence) return;
      final first = results.first, second = results.last;
      final list = <Website>[];
      for (final id in {...first.keys, ...second.keys}) {
        final labels = Website.labels[id];
        final name = labels?.$1 ?? id.replaceAll('_', ' ');
        list.add(Website(
            id, name, labels?.$2 ?? name, first[id] ?? 0, second[id] ?? 0));
      }
      recent = ten;
      final order = Website.labels.keys.toList();
      int rank(Website item) =>
          order.contains(item.id) ? order.indexOf(item.id) : order.length;
      list.sort((a, b) {
        final delta = rank(a).compareTo(rank(b));
        return delta != 0 ? delta : a.name.compareTo(b.name);
      });
      entries = List.unmodifiable(list);
      period = requested;
      date = day;
      all = Website(
          'all',
          'All websites',
          'All',
          list.fold<int>(0, (n, item) => n + item.count),
          list.fold<int>(0, (n, item) => n + item.tenDays));
      _midnight?.cancel();
      if (period.isToday || compare) {
        final now = PublishedFilter.dhakaNow;
        final next = DateTime.utc(day.year, day.month, day.day + 1);
        _midnight =
            Timer(next.difference(now) + const Duration(seconds: 1), refresh);
      }
    } catch (e) {
      if (!_closed && request == _sequence) {
        error = e is RepositoryException
            ? e.message
            : 'Invalid website data. Please retry.';
        if ((compare || period.isToday) &&
            date != null &&
            _midnight?.isActive != true) {
          _midnight = Timer(const Duration(minutes: 5), refresh);
        }
      }
    } finally {
      if (!_closed && request == _sequence) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _closed = true;
    _midnight?.cancel();
    super.dispose();
  }
}
