import 'dart:convert';

enum TenderTab {
  opening('opening', 'Opening'),
  favorite('favorite', 'Favorite'),
  closingSoon('closing_soon', 'Closing Soon');

  const TenderTab(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

const companyFits = ['Ampec', 'TEC', 'IoT'];

DateTime? _date(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

int _integer(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

String _text(Object? value) => value is String ? value : '';

class Tender {
  const Tender({
    required this.id,
    required this.title,
    required this.source,
    required this.externalId,
    required this.reference,
    required this.sourceUrl,
    required this.addedAt,
    required this.updatedAt,
    required this.isFavorite,
    required this.isOpen,
    this.description = '',
    this.agency = '',
    this.workType = '',
    this.releaseDate,
    this.closingAt,
    this.sourceStatus = '',
    this.location = '',
    this.region = '',
    this.distanceKm,
    this.distanceMethod,
    this.cbdName = 'CBD',
    this.fitFor = const [],
    this.assignedPerson,
  });

  final int id;
  final String title;
  final String source;
  final String externalId;
  final String reference;
  final String sourceUrl;
  final String description;
  final String agency;
  final String workType;
  final DateTime? releaseDate;
  final DateTime? addedAt;
  final DateTime? updatedAt;
  final DateTime? closingAt;
  final String sourceStatus;
  final String location;
  final String region;
  final double? distanceKm;
  final String? distanceMethod;
  final String cbdName;
  final List<String> fitFor;
  final String? assignedPerson;
  final bool isFavorite;
  final bool isOpen;

  factory Tender.fromJson(Map<String, dynamic> json) {
    final id = _integer(json['id']);
    if (id <= 0 || json['title'] is! String) {
      throw const FormatException('This tender contains invalid data.');
    }
    final rawFits = json['fit_for'];
    final fits = rawFits is List
        ? rawFits.whereType<String>().where(companyFits.contains).toList()
        : <String>[];
    final rawDistance = json['distance_km'];
    final distance = rawDistance is num
        ? rawDistance.toDouble()
        : double.tryParse('$rawDistance');
    return Tender(
      id: id,
      title: _text(json['title']),
      source: _text(json['source']),
      externalId: _text(json['external_id']),
      reference: _text(json['reference']),
      sourceUrl: _text(json['source_url']),
      description: _text(json['description']),
      agency: _text(json['agency']),
      workType: _text(json['work_type']),
      releaseDate: _date(json['release_date']),
      addedAt: _date(json['added_at']),
      updatedAt: _date(json['updated_at']),
      closingAt: _date(json['closing_at']),
      sourceStatus: _text(json['source_status']),
      location: _text(json['location']),
      region: _text(json['region']),
      distanceKm: distance != null && distance.isFinite && distance >= 0
          ? distance
          : null,
      distanceMethod: json['distance_method'] as String?,
      cbdName:
          _text(json['cbd_name']).isEmpty ? 'CBD' : _text(json['cbd_name']),
      fitFor: List.unmodifiable(fits),
      assignedPerson: json['assigned_person'] as String?,
      isFavorite: json['is_favorite'] == true,
      isOpen: json['is_open'] == true,
    );
  }

  bool get hasReleaseDate => releaseDate != null;
  DateTime? get openingDate => releaseDate ?? addedAt;
  String get openingDateLabel => hasReleaseDate ? 'Released' : 'Added';
  String get openingDateDisplay => hasReleaseDate
      ? formatDate(releaseDate)
      : formatTenderDate(addedAt, source: source);
  String get distanceDisplay => distanceKm == null
      ? 'Not set'
      : '${distanceKm == distanceKm!.roundToDouble() ? distanceKm!.toStringAsFixed(0) : distanceKm!.toStringAsFixed(1)} km';
}

class TenderPage {
  const TenderPage({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.hasMore,
  });
  final List<Tender> items;
  final int total;
  final int page;
  final int pageSize;
  final bool hasMore;

  factory TenderPage.fromJson(Map<String, dynamic> json) {
    final items = json['items'];
    if (items is! List) {
      throw const FormatException('This tender list contains invalid data.');
    }
    return TenderPage(
      items: items
          .map(
            (item) => Tender.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      total: _integer(json['total']),
      page: _integer(json['page'], 1),
      pageSize: _integer(json['page_size'], 25),
      hasMore: json['has_more'] == true,
    );
  }
}

class SyncRun {
  const SyncRun({
    required this.id,
    required this.status,
    this.startedAt,
    this.finishedAt,
    this.scanned = 0,
    this.created = 0,
    this.updated = 0,
    this.skipped = 0,
    this.deleted = 0,
    this.message = '',
  });
  final int id;
  final String status;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final int scanned;
  final int created;
  final int updated;
  final int skipped;
  final int deleted;
  final String message;
  bool get isRunning => status == 'running';

  factory SyncRun.fromJson(Map<String, dynamic> json) => SyncRun(
        id: _integer(json['id']),
        status: _text(json['status']),
        startedAt: _date(json['started_at']),
        finishedAt: _date(json['finished_at']),
        scanned: _integer(json['scanned']),
        created: _integer(json['created']),
        updated: _integer(json['updated']),
        skipped: _integer(json['skipped']),
        deleted: _integer(json['deleted']),
        message: _text(json['message']),
      );
}

class DashboardSummary {
  const DashboardSummary({
    required this.openingCount,
    required this.favoriteCount,
    required this.closingSoonCount,
    required this.closingSoonDays,
    required this.retentionDays,
    required this.scheduleTimezone,
    required this.syncHour,
    required this.syncMinute,
    required this.cbdName,
    required this.retentionIncludesFavorites,
    this.nextSyncAt,
    this.lastSync,
  });
  final int openingCount;
  final int favoriteCount;
  final int closingSoonCount;
  final int closingSoonDays;
  final int retentionDays;
  final String scheduleTimezone;
  final int syncHour;
  final int syncMinute;
  final DateTime? nextSyncAt;
  final SyncRun? lastSync;
  final String cbdName;
  final bool retentionIncludesFavorites;

  factory DashboardSummary.fromJson(
    Map<String, dynamic> json,
  ) =>
      DashboardSummary(
        openingCount: _integer(json['opening_count']),
        favoriteCount: _integer(json['favorite_count']),
        closingSoonCount: _integer(json['closing_soon_count']),
        closingSoonDays: _integer(json['closing_soon_days'], 3),
        retentionDays: _integer(json['retention_days'], 10),
        scheduleTimezone: _text(json['schedule_timezone']).isEmpty
            ? 'Asia/Dhaka'
            : _text(json['schedule_timezone']),
        syncHour: _integer(json['sync_hour'], 14),
        syncMinute: _integer(json['sync_minute']),
        nextSyncAt: _date(json['next_sync_at']),
        lastSync: json['last_sync'] is Map
            ? SyncRun.fromJson(
                Map<String, dynamic>.from(json['last_sync'] as Map))
            : null,
        cbdName: _text(json['cbd_name']),
        retentionIncludesFavorites:
            json['retention_includes_favorites'] == true,
      );

  int countFor(TenderTab tab) => switch (tab) {
        TenderTab.opening => openingCount,
        TenderTab.favorite => favoriteCount,
        TenderTab.closingSoon => closingSoonCount,
      };

  String get scheduleLabel {
    final hour = syncHour % 12 == 0 ? 12 : syncHour % 12;
    final minute = syncMinute.toString().padLeft(2, '0');
    final suffix = syncHour < 12 ? 'am' : 'pm';
    final zone = switch (scheduleTimezone) {
      'Australia/Darwin' => 'Darwin',
      'Australia/Sydney' => 'Sydney',
      'Asia/Dhaka' => 'Dhaka',
      _ => scheduleTimezone,
    };
    return 'Daily $hour:$minute $suffix${zone.isEmpty ? '' : ' · $zone time'}';
  }
}

Map<String, dynamic> decodeObject(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map) {
    throw const FormatException('Expected a JSON data object.');
  }
  return Map<String, dynamic>.from(decoded);
}

// NT dates are ACST throughout the year (UTC+09:30). Release dates are date-only
// values and must never be shifted through the device's local timezone.
DateTime inAcst(DateTime value) =>
    value.toUtc().add(const Duration(hours: 9, minutes: 30));

String formatDate(DateTime? value, {bool acst = false}) {
  if (value == null) return 'Not available';
  final date = acst ? inAcst(value) : value;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatAcstTime(DateTime? value) {
  if (value == null) return 'Time not available';
  final date = inAcst(value);
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'am' : 'pm'} ACST';
}

String formatAcstDateTime(DateTime? value) => value == null
    ? 'Not available'
    : '${formatDate(value, acst: true)} · ${formatAcstTime(value)}';

// Use Darwin time for NT. Display VendorPanel timestamps explicitly in UTC
// rather than assuming every Australian tender closes in the same time zone.
String formatTenderDate(DateTime? value, {required String source}) =>
    formatDate(value?.toUtc(), acst: source == 'NT');

// String formatTenderTime(DateTime? value, {required String source}) {
//   if (source == 'NT') return formatAcstTime(value);
//   if (value == null) return 'Time not available';
//   final date = value.toUtc();
//   final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
//   return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'am' : 'pm'} UTC';
// }

String formatTenderDateTime(DateTime? value, {required String source}) => value ==
        null
    ? 'Not available'
    : '${formatTenderDate(value, source: source)} · ${formatTenderTime(value, source: source)}';

String formatTenderTime(DateTime? value, {required String source}) {
  if (value == null) return 'Not available';

  if (source.trim().toUpperCase() == 'NT') {
    return formatAcstTime(value);
  }

  final utc = value.toUtc();
  final hour = utc.hour % 12 == 0 ? 12 : utc.hour % 12;
  final minute = utc.minute.toString().padLeft(2, '0');
  final period = utc.hour >= 12 ? 'pm' : 'am';

  return '$hour:$minute $period UTC';
}
