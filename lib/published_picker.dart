// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'published_filter.dart';
import 'style.dart';
import 'websites.dart';

enum PublishedChoice { today, range, any }

/// Calendar actions use the same publication filter in the directory and list.
class PublishedPicker extends StatelessWidget {
  const PublishedPicker(this.directory, {super.key});
  final WebsiteDirectory directory;

  static Future<void> choose(BuildContext context, WebsiteDirectory directory,
      PublishedChoice choice) async {
    final current = directory.period;
    final now = PublishedFilter.dhakaNow;
    final today = DateTime(now.year, now.month, now.day);
    PublishedFilter next;
    switch (choice) {
      case PublishedChoice.today:
        next = PublishedFilter.today;
      case PublishedChoice.any:
        next = PublishedFilter.any;
      case PublishedChoice.range:
        final dates = await showDateRangePicker(
          context: context,
          firstDate: DateTime(1900),
          lastDate: DateTime(today.year + 10, 12, 31),
          currentDate: today,
          initialDateRange: current.hasRange
              ? DateTimeRange(start: current.from!, end: current.to!)
              : null,
          helpText: 'Publication dates',
          saveText: 'Apply',
          confirmText: 'Apply',
          builder: (context, child) {
            if (Theme.of(context).colorScheme.primary != ink) return child!;
            final theme = Theme.of(context);
            return Theme(
              data: theme.copyWith(
                colorScheme: theme.colorScheme.copyWith(
                  primaryContainer: butter,
                  secondaryContainer: butter,
                  onPrimaryContainer: ink,
                ),
                datePickerTheme: const DatePickerThemeData(
                  rangePickerBackgroundColor: Colors.white,
                  rangeSelectionBackgroundColor: butter,
                  rangePickerHeaderForegroundColor: ink,
                  rangePickerHeaderBackgroundColor: Colors.white,
                ),
              ),
              child: child!,
            );
          },
        );
        if (dates == null || !context.mounted) return;
        next = PublishedFilter.range(dates.start, dates.end);
    }
    if (next == current) return;
    await directory.select(next);
    if (context.mounted && directory.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Couldn’t change dates. Your previous filter is still selected.'),
      ));
    }
  }

  static List<PopupMenuItem<Object>> options(PublishedFilter period) {
    final selected = period.isToday
        ? PublishedChoice.today
        : period.hasRange
            ? PublishedChoice.range
            : PublishedChoice.any;
    return [
      for (final option in PublishedChoice.values)
        PopupMenuItem<Object>(
          value: option,
          child: Row(children: [
            Expanded(
              child: Text(switch (option) {
                PublishedChoice.today => 'Today',
                PublishedChoice.range => 'Custom date range',
                PublishedChoice.any => 'All dates',
              }),
            ),
            if (selected == option) const Icon(Icons.check_rounded, size: 20),
          ]),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final period = directory.period;
    return PopupMenuButton<Object>(
      key: const ValueKey('published-filter'),
      tooltip: 'Filter by publication date',
      position: PopupMenuPosition.under,
      color: Colors.white,
      enabled: !directory.loading,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) {
        if (value is PublishedChoice) choose(context, directory, value);
      },
      itemBuilder: (_) => options(period),
      icon: directory.loading && directory.date != null
          ? const SizedBox.square(
              dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(
              period.isToday
                  ? Icons.calendar_today_outlined
                  : Icons.date_range_rounded,
              size: 21,
              color: period.isToday ? ink : const Color(0xff876600)),
    );
  }
}
