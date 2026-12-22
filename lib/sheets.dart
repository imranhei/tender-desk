// Keep this compatibility import for Flutter 3.24–3.50 projects.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'tender_png.dart';

typedef TenderSaver = Future<Tender> Function(
  Tender tender,
  Map<String, dynamic> changes,
);

Future<Tender?> showTenderEditor(
  BuildContext context,
  Tender tender,
  TenderSaver onSave,
) =>
    showModalBottomSheet<Tender>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TenderEditor(tender: tender, onSave: onSave),
    );

class _TenderEditor extends StatefulWidget {
  const _TenderEditor({required this.tender, required this.onSave});
  final Tender tender;
  final TenderSaver onSave;

  @override
  State<_TenderEditor> createState() => _TenderEditorState();
}

class _TenderEditorState extends State<_TenderEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _distance;
  late final TextEditingController _person;
  late final Set<String> _fits;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _distance = TextEditingController(
      text: widget.tender.cbdName == 'Office'
          ? ''
          : widget.tender.distanceKm?.toString() ?? '',
    );
    _person = TextEditingController(text: widget.tender.assignedPerson ?? '');
    _fits = Set.of(widget.tender.fitFor);
  }

  @override
  void dispose() {
    _distance.dispose();
    _person.dispose();
    super.dispose();
  }

  double? get _distanceValue =>
      double.tryParse(_distance.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final original = widget.tender;
    final fits = companyFits.where(_fits.contains).toList();
    final changes = <String, dynamic>{};
    if (fits.length != original.fitFor.length ||
        !fits.every(original.fitFor.contains)) {
      changes['fit_for'] = fits;
    }
    if (_distanceValue !=
        (original.cbdName == 'Office' ? null : original.distanceKm)) {
      changes['distance_km'] = _distanceValue;
    }
    if (original.isFavorite &&
        _person.text.trim() != (original.assignedPerson ?? '')) {
      changes['assigned_person'] =
          _person.text.trim().isEmpty ? null : _person.text.trim();
    }
    if (changes.isEmpty) {
      Navigator.pop(context, original);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.onSave(original, changes);
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              12,
              22,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _SheetHandle(),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Edit opportunity',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed:
                            _saving ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    widget.tender.reference,
                    style: const TextStyle(color: Color(0xFF62748A)),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Fit with',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Select the companies this opportunity suits.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF62748A)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: companyFits
                        .map(
                          (fit) => FilterChip(
                            label: Text(fit),
                            selected: _fits.contains(fit),
                            onSelected: _saving
                                ? null
                                : (selected) => setState(() {
                                      if (selected) {
                                        _fits.add(fit);
                                      } else {
                                        _fits.remove(fit);
                                      }
                                    }),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 22),
                  TextFormField(
                    controller: _distance,
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Distance from CBD',
                      suffixText: 'km',
                      helperText: 'Manual distance. Leave blank when unknown.',
                      helperMaxLines: 2,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return null;
                      final parsed = double.tryParse(
                        value.trim().replaceAll(',', '.'),
                      );
                      if (parsed == null || !parsed.isFinite || parsed < 0) {
                        return 'Enter a positive distance or leave it blank.';
                      }
                      return null;
                    },
                  ),
                  if (widget.tender.isFavorite) ...[
                    const SizedBox(height: 22),
                    TextFormField(
                      controller: _person,
                      enabled: !_saving,
                      maxLength: 120,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Assigned person',
                        hintText: 'Enter a name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check, size: 20),
                      label: Text(_saving ? 'Saving…' : 'Save changes'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

Future<void> showTenderDetails(
  BuildContext context,
  Tender tender,
  TenderSaver onSave,
) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TenderDetails(tender: tender, onSave: onSave),
    );

class _TenderDetails extends StatefulWidget {
  const _TenderDetails({required this.tender, required this.onSave});
  final Tender tender;
  final TenderSaver onSave;
  @override
  State<_TenderDetails> createState() => _TenderDetailsState();
}

class _TenderDetailsState extends State<_TenderDetails> {
  late Tender _tender;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tender = widget.tender;
  }

  Future<void> _edit() async {
    final updated = await showTenderEditor(context, _tender, widget.onSave);
    if (mounted && updated != null) setState(() => _tender = updated);
  }

  Future<void> _toggleFavorite() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.onSave(_tender, {
        'is_favorite': !_tender.isFavorite,
      });
      if (mounted) setState(() => _tender = updated);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final t = _tender;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.45,
      maxChildSize: 0.96,
      builder: (context, controller) => SafeArea(
        top: false,
        child: Column(
          children: [
            // Fixed header keeps both navigation and sharing within reach.
            const SizedBox(height: 8),
            const _SheetHandle(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('details-back'),
                    tooltip: 'Back to tenders',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(
                    child: Text('Tender details',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                  IconButton.filledTonal(
                    key: const ValueKey('details-share'),
                    tooltip: 'Share PNG on WhatsApp',
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => PngPreview(t)),
                            ),
                    icon: const Icon(Icons.share_outlined, size: 22),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                children: [
                  Row(children: [
                    Flexible(
                        child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                          color: const Color(0xFFE8EDF5),
                          borderRadius: BorderRadius.circular(6)),
                      child: Text(t.source,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    )),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(
                            t.reference.isEmpty ? t.externalId : t.reference,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF62748A)))),
                    Text(t.isOpen ? 'Open' : 'Closed',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color:
                                t.isOpen ? primary : const Color(0xFF62748A))),
                  ]),
                  Text(t.title,
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.3)),
                  if (t.agency.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(t.agency,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF62748A))),
                  ],
                  const SizedBox(height: 12),
                  _DetailSection(
                    title: 'Key dates',
                    icon: Icons.calendar_today_outlined,
                    children: [
                      _FieldPair(
                        left: _DetailField(
                            'Opening · ${t.openingDateLabel.toLowerCase()}',
                            t.openingDateDisplay,
                            prominent: true),
                        right: _DetailField(
                            'Closing',
                            t.closingAt == null
                                ? formatDate(t.closingDate)
                                : formatTenderDateTime(t.closingAt,
                                    source: t.source),
                            prominent: true),
                      ),
                      const Divider(height: 14),
                      _FieldPair(
                        left: _DetailField(
                            'Release date', formatDate(t.releaseDate)),
                        right: _DetailField('Added to database',
                            formatTenderDateTime(t.addedAt, source: t.source)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _DetailSection(
                    title: 'Tender information',
                    icon: Icons.article_outlined,
                    children: [
                      _FieldPair(
                          left: _DetailField('Work type', t.workType),
                          right: _DetailField('Source status', t.sourceStatus)),
                      const SizedBox(height: 10),
                      _FieldPair(
                          left: _DetailField('Location', t.location),
                          right: _DetailField('Region', t.region)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _DetailSection(
                    title: 'Company assessment',
                    icon: Icons.business_center_outlined,
                    children: [
                      _FieldPair(
                        left: _DetailField('Distance from ${t.cbdName}',
                            '${t.distanceDisplay}${t.distanceKm == null ? '' : ' · ${t.distanceMethod ?? 'office reference'}'}'),
                        right: _DetailField('Fit with',
                            t.fitFor.isEmpty ? 'Not set' : t.fitFor.join(', ')),
                      ),
                      if (t.isFavorite) ...[
                        const SizedBox(height: 10),
                        _DetailField(
                            'Assigned person',
                            t.assignedPerson?.trim().isNotEmpty == true
                                ? t.assignedPerson!
                                : 'Not assigned'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  _DetailSection(
                    title: 'Scope of work',
                    icon: Icons.subject_rounded,
                    children: [
                      SelectableText(
                          t.description.isEmpty
                              ? 'No description is available.'
                              : t.description,
                          style: const TextStyle(fontSize: 13, height: 1.5)),
                    ],
                  ),
                  if (t.sourceUrl.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _DetailSection(
                      title: 'Original tender URL',
                      icon: Icons.link_rounded,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () async {
                            final uri = Uri.tryParse(t.sourceUrl.trim());

                            if (uri == null ||
                                !uri.hasAuthority ||
                                uri.host.isEmpty ||
                                (uri.scheme != 'https' &&
                                    uri.scheme != 'http')) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Invalid website URL.'),
                                ),
                              );
                              return;
                            }

                            try {
                              final opened = await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                                webOnlyWindowName: '_blank',
                              );

                              if (!opened && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Could not open the website.'),
                                  ),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Could not open the website.'),
                                  ),
                                );
                              }
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    t.sourceUrl,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF172D50),
                                      decoration: TextDecoration.underline,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 19,
                                  color: Color(0xFF172D50),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFDCE5F0)))),
              child: LayoutBuilder(builder: (context, constraints) {
                final edit = OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(44, 44),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  onPressed: _saving ? null : _edit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit fields'),
                );
                final favorite = FilledButton.icon(
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(44, 44),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  onPressed: _saving ? null : _toggleFavorite,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(
                          t.isFavorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 19),
                  label: Text(
                      t.isFavorite ? 'Remove favorite' : 'Add to Favorite'),
                );
                if (constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 18) {
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [favorite, const SizedBox(height: 6), edit]);
                }
                return Row(children: [
                  Expanded(flex: 4, child: edit),
                  const SizedBox(width: 8),
                  Expanded(flex: 6, child: favorite)
                ]);
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection(
      {required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
            color: const Color(0xFFF5F7FB),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: const Color(0xFFE3EAF2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 15, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 6),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)))
          ]),
          const SizedBox(height: 9),
          ...children,
        ]),
      );
}

class _FieldPair extends StatelessWidget {
  const _FieldPair({required this.left, required this.right});
  final Widget left, right;
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 235 ||
            MediaQuery.textScalerOf(context).scale(12) > 17) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [left, const SizedBox(height: 8), right]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right)
        ]);
      });
}

class _DetailField extends StatelessWidget {
  const _DetailField(this.label, this.value, {this.prominent = false});
  final String label, value;
  final bool prominent;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF62748A))),
          const SizedBox(height: 3),
          Text(value.isEmpty ? 'Not available' : value,
              style: TextStyle(
                  fontSize: prominent ? 13 : 12.5,
                  fontWeight: prominent ? FontWeight.w700 : FontWeight.w500,
                  height: 1.35)),
        ],
      );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 32,
          height: 4,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFDCE5F0),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
}
