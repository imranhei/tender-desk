// Keep this compatibility import for Flutter 3.24–3.50 projects.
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
    final muted = theme.colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDFE8E2)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Pill(
                  label: tender.source.isEmpty ? 'NT' : tender.source,
                  color: const Color(0xFFEAF3EE),
                  foreground: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tender.reference.isEmpty
                        ? tender.externalId
                        : tender.reference,
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!tender.isOpen)
                  const _Pill(
                    label: 'Closed',
                    color: Color(0xFFF1F2F0),
                    foreground: Color(0xFF64716C),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(5),
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  tender.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.38,
                  ),
                ),
              ),
            ),
            if (tender.agency.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                tender.agency,
                style: TextStyle(fontSize: 12, color: muted, height: 1.35),
              ),
            ],
            const SizedBox(height: 15),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF6F8F6),
                borderRadius: BorderRadius.circular(11),
              ),
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final opening = _DateField(
                    label: 'Opening · ${tender.openingDateLabel.toLowerCase()}',
                    value: tender.openingDateDisplay,
                    icon: Icons.event_available_outlined,
                  );
                  final closing = _DateField(
                    label: 'Closing',
                    value: tender.closingAt == null
                        ? 'Not published'
                        : formatDate(tender.closingAt, acst: true),
                    secondary: tender.closingAt == null
                        ? null
                        : formatAcstTime(tender.closingAt),
                    icon: Icons.event_busy_outlined,
                  );
                  if (constraints.maxWidth < 245 ||
                      MediaQuery.textScalerOf(context).scale(12) > 17) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [opening, const SizedBox(height: 12), closing],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: opening),
                      const SizedBox(width: 12),
                      Expanded(child: closing),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 11),
            _InfoLine(
              icon: Icons.engineering_outlined,
              text: tender.workType.isEmpty
                  ? 'Electrical/Mechanical'
                  : tender.workType,
            ),
            if (tender.location.isNotEmpty || tender.region.isNotEmpty) ...[
              const SizedBox(height: 6),
              _InfoLine(
                icon: Icons.location_on_outlined,
                text: tender.location.isNotEmpty
                    ? tender.location
                    : tender.region,
              ),
            ],
            InkWell(
              onTap: busy ? null : onEdit,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.near_me_outlined, size: 17, color: muted),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '${tender.cbdName}: ${tender.distanceDisplay}',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ),
                    Icon(Icons.edit_outlined, size: 15, color: muted),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: busy ? null : onEdit,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Fit with',
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: tender.fitFor.isEmpty
                            ? [
                                _Pill(
                                  label: '+ Set fit',
                                  color: const Color(0xFFF5F6F4),
                                  foreground: muted,
                                ),
                              ]
                            : tender.fitFor
                                .map(
                                  (fit) => _Pill(
                                    label: fit,
                                    color: const Color(0xFFFFF5DD),
                                    foreground: const Color(0xFF85631A),
                                  ),
                                )
                                .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (favoriteTab) ...[
              const SizedBox(height: 10),
              Material(
                color: const Color(0xFFF0F5F1),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: busy ? null : onEdit,
                  child: Padding(
                    padding: const EdgeInsets.all(11),
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Assigned person',
                                style: TextStyle(color: muted, fontSize: 10),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tender.assignedPerson?.trim().isNotEmpty == true
                                    ? tender.assignedPerson!
                                    : 'Add a person',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 9),
            const Divider(height: 1),
            Wrap(
              spacing: 5,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.article_outlined, size: 17),
                  label: const Text('Details'),
                ),
                TextButton(
                  onPressed: busy ? null : onEdit,
                  child: const Text('Edit'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : onFavorite,
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          favoriteTab
                              ? Icons.remove_circle_outline
                              : tender.isFavorite
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                          size: 20,
                        ),
                  label: Text(
                    favoriteTab
                        ? 'Discard'
                        : tender.isFavorite
                            ? 'Favorited'
                            : 'Favorite',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.icon,
    this.secondary,
  });
  final String label;
  final String value;
  final String? secondary;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 14, color: const Color(0xFF6A7D72)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  style:
                      const TextStyle(fontSize: 10.5, color: Color(0xFF6A7D72)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          if (secondary != null) ...[
            const SizedBox(height: 2),
            Text(
              secondary!,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF6A7D72)),
            ),
          ],
        ],
      );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: const Color(0xFF66786D)),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF66786D),
              ),
            ),
          ),
        ],
      );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    required this.foreground,
  });
  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
