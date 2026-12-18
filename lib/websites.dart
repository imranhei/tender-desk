import 'dart:async';

import 'package:flutter/foundation.dart';

import 'session.dart';
import 'published_filter.dart';
import 'tender_repository.dart';

class Website {
  const Website(this.id, this.name, this.shortName, this.count);
  final String id, name, shortName;
  final int count;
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
  WebsiteDirectory(this.session);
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
      final data = await session.api(
        '/api/tenders/all',
        body: {
          'summary_only': true,
          'source_id': 'all',
          ...requested.fields,
        },
      );
      if (_closed || request != _sequence) return;
      final raw = data['source_counts'];
      if (raw is! Map) {
        throw const RepositoryException(
            'Website counts are missing. Please retry.');
      }
      final list = <Website>[];
      for (final entry in raw.entries) {
        final id = entry.key;
        final count = entry.value;
        if (id is! String || id.trim().isEmpty || count is! int || count < 0) {
          throw const FormatException();
        }
        if (id == 'all' || id == 'manual') continue;
        final labels = Website.labels[id];
        final name = labels?.$1 ?? id.replaceAll('_', ' ');
        list.add(Website(id, name, labels?.$2 ?? name, count));
      }
      final order = Website.labels.keys.toList();
      int rank(Website item) =>
          order.contains(item.id) ? order.indexOf(item.id) : order.length;
      list.sort((a, b) {
        final delta = rank(a).compareTo(rank(b));
        return delta != 0 ? delta : a.name.compareTo(b.name);
      });
      entries = List.unmodifiable(list);
      period = requested;
      date = PublishedFilter.dhakaNow;
      all = Website('all', 'All websites', 'All',
          list.fold<int>(0, (n, item) => n + item.count));
      _midnight?.cancel();
      if (period.isToday) {
        final now = date!;
        final next = DateTime.utc(now.year, now.month, now.day + 1);
        _midnight =
            Timer(next.difference(now) + const Duration(seconds: 1), refresh);
      }
    } catch (e) {
      if (!_closed && request == _sequence) {
        error = e is RepositoryException
            ? e.message
            : 'Invalid website data. Please retry.';
        if (period.isToday && date != null && _midnight?.isActive != true) {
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
