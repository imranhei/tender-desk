import 'models.dart';

/// Calendar dates go to the API without conversion to UTC. The API resolves
/// the literal "today". The device only schedules a refresh at Dhaka midnight.
class PublishedFilter {
  const PublishedFilter._(this.isToday, this.from, this.to);
  static const today = PublishedFilter._(true, null, null);
  static const any = PublishedFilter._(false, null, null);

  factory PublishedFilter.range(DateTime from, DateTime to) {
    DateTime day(DateTime date) => DateTime(date.year, date.month, date.day);
    final start = day(from);
    final end = day(to);
    if (end.isBefore(start)) throw ArgumentError('Invalid publication range');
    return PublishedFilter._(false, start, end);
  }

  final bool isToday;
  final DateTime? from, to;
  bool get hasRange => from != null;
  static DateTime get dhakaNow =>
      DateTime.now().toUtc().add(const Duration(hours: 6));

  static String _iso(DateTime date) => date.toIso8601String().split('T').first;

  Map<String, String> get fields => {
        if (isToday) 'published_date': 'today',
        if (hasRange) ...{
          'published_from': _iso(from!),
          'published_to': _iso(to!),
        }
      };

  String get label {
    if (isToday) return 'Today';
    if (!hasRange) return 'All dates';
    if (from == to) return formatDate(from);
    final end = formatDate(to);
    if (from!.year != to!.year) return '${formatDate(from)} – $end';
    if (from!.month != to!.month) {
      return '${formatDate(from).split(' ').take(2).join(' ')} – $end';
    }
    return '${from!.day}–$end';
  }

  @override
  bool operator ==(Object other) =>
      other is PublishedFilter &&
      isToday == other.isToday &&
      from == other.from &&
      to == other.to;

  @override
  int get hashCode => Object.hash(isToday, from, to);
}
