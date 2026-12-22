// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'models.dart';

class TenderCard extends StatelessWidget {
  const TenderCard({
    super.key,
    required this.tender,
    required this.favoriteTab,
    required this.busy,
    required this.onOpen,
    required this.onEdit,
    required this.onFavorite,
  });

  final Tender tender;
  final bool favoriteTab;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final location =
        tender.location.isNotEmpty ? tender.location : tender.region;
    final favoriteLabel = favoriteTab
        ? 'Discard'
        : tender.isFavorite
            ? 'Remove favorite'
            : 'Add to Favorite';
    final close = tender.closingAt;
    final dueSoon = tender.isOpen &&
        close != null &&
        close.isAfter(DateTime.now()) &&
        !close.isAfter(DateTime.now().add(const Duration(days: 3)));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFDCE5F0)),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .29),
                    child: _Tag(tender.source.isEmpty ? 'NT' : tender.source,
                        foreground: primary,
                        background: const Color(0xFFE8EDF5)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tender.reference.isEmpty
                          ? tender.externalId
                          : tender.reference,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (!tender.isOpen)
                    const _Tag('Closed', foreground: Color(0xFF62748A)),
                  IconButton(
                    tooltip: 'Edit fields',
                    onPressed: busy ? null : onEdit,
                    iconSize: 18,
                    color: primary,
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: favoriteLabel,
                    onPressed: busy ? null : onFavorite,
                    color: primary,
                    iconSize: 21,
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    icon: busy
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(favoriteTab
                            ? Icons.remove_circle_outline
                            : tender.isFavorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded),
                  ),
                ],
              ),
              Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                    color: const Color(0xFFF0F3F8),
                    borderRadius: BorderRadius.circular(8)),
                child: LayoutBuilder(builder: (context, constraints) {
                  final opening = _CompactDate(
                    label: 'Opening · ${tender.openingDateLabel.toLowerCase()}',
                    value: tender.openingDateDisplay,
                  );
                  final closing = _CompactDate(
                    label: 'Closing',
                    value: close == null
                        ? (tender.closingDate == null
                            ? 'Not published'
                            : formatDate(tender.closingDate))
                        : formatTenderDate(close, source: tender.source),
                    time: close == null
                        ? null
                        : formatTenderTime(close, source: tender.source),
                    accent: dueSoon ? const Color(0xFF9A5A18) : null,
                  );
                  if (constraints.maxWidth < 230 ||
                      MediaQuery.textScalerOf(context).scale(12) > 17) {
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          opening,
                          const SizedBox(height: 5),
                          closing
                        ]);
                  }
                  return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: opening),
                        const SizedBox(width: 10),
                        Expanded(child: closing)
                      ]);
                }),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  tender.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      height: 1.28),
                ),
              ),
              if (tender.agency.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(tender.agency,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted)),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 20, runSpacing: 4, children: [
                if (tender.workType.isNotEmpty)
                  _Meta(
                      icon: Icons.engineering_outlined, text: tender.workType),
                if (location.isNotEmpty)
                  _Meta(icon: Icons.location_on_outlined, text: location),
              ]),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Meta(
                              icon: Icons.near_me_outlined,
                              text:
                                  '${tender.cbdName}: ${tender.distanceDisplay}'),
                          if (tender.fitFor.isEmpty)
                            const _Tag('Fit: not set',
                                foreground: Color(0xFF62748A))
                          else
                            ...tender.fitFor.map((fit) => _Tag(fit,
                                foreground: const Color(0xFF172D50),
                                background: const Color(0xFFE8EDF5))),
                        ]),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 19, color: primary),
                ],
              ),
              if (favoriteTab) ...[
                const SizedBox(height: 5),
                _Meta(
                    icon: Icons.person_outline,
                    text:
                        'Assigned: ${tender.assignedPerson?.trim().isNotEmpty == true ? tender.assignedPerson! : 'Not assigned'}'),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactDate extends StatelessWidget {
  const _CompactDate(
      {required this.label, required this.value, this.time, this.accent});
  final String label, value;
  final String? time;
  final Color? accent;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10, color: accent ?? const Color(0xFF62748A))),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: accent)),
          if (time != null)
            Text(time!,
                style: TextStyle(
                    fontSize: 10, color: accent ?? const Color(0xFF62748A))),
        ],
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text,
      {required this.foreground, this.background = const Color(0xFFF1F4F8)});
  final String text;
  final Color foreground, background;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(5)),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: foreground)),
      );
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              icon,
              size: 14,
              color: const Color(0xFF62748A),
            ),
          ),
          const WidgetSpan(
            child: SizedBox(width: 8),
          ),
          TextSpan(text: text),
        ]),
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF526784),
          height: 1.3,
        ),
      );
}
