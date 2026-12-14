// Keep this compatibility import for Flutter 3.24–3.50 projects.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'models.dart';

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
      text: widget.tender.distanceKm?.toString() ?? '',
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
    if (_distanceValue != original.distanceKm) {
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
                    style: const TextStyle(color: Color(0xFF687C70)),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Fit with',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Select the companies this opportunity suits.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF687C70)),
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
                      labelText: 'Distance from ${widget.tender.cbdName}',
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
  Widget build(BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.4,
        maxChildSize: 0.96,
        builder: (context, controller) => SafeArea(
          top: false,
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            children: [
              const _SheetHandle(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_tender.source} · ${_tender.reference}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close details',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1D0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Sample tender · for UI testing only',
                  style: TextStyle(fontSize: 12, color: Color(0xFF795B23)),
                ),
              ),
              Text(
                _tender.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 14),
              if (_tender.agency.isNotEmpty)
                Text(
                  _tender.agency,
                  style: const TextStyle(color: Color(0xFF63776B)),
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _saving ? null : _toggleFavorite,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _tender.isFavorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                          ),
                    label: Text(
                      _tender.isFavorite
                          ? 'Remove favorite'
                          : 'Add to Favorite',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _edit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit fields'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _DetailField(
                'Opening date',
                '${_tender.openingDateDisplay} (${_tender.openingDateLabel.toLowerCase()})',
              ),
              _DetailField('Release date', formatDate(_tender.releaseDate)),
              _DetailField(
                  'Added to demo', formatAcstDateTime(_tender.addedAt)),
              _DetailField(
                  'Closing date', formatAcstDateTime(_tender.closingAt)),
              _DetailField('Work type', _tender.workType),
              _DetailField('Source status', _tender.sourceStatus),
              _DetailField('Location', _tender.location),
              _DetailField('Region', _tender.region),
              _DetailField(
                'Distance from ${_tender.cbdName}',
                '${_tender.distanceDisplay}${_tender.distanceKm == null ? '' : ' · ${_tender.distanceMethod ?? 'manual'}'}',
              ),
              _DetailField('Fit with', _tender.fitFor.join(', ')),
              if (_tender.isFavorite)
                _DetailField('Assigned person', _tender.assignedPerson ?? ''),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 10),
              const Text(
                'Details',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              SelectableText(
                _tender.description.isEmpty
                    ? 'No sample description is available.'
                    : _tender.description,
                style: const TextStyle(fontSize: 14, height: 1.6),
              ),
              const SizedBox(height: 18),
              const Text(
                'Fictional example for UI testing. No live tender, documents or website link is attached.',
                style: TextStyle(fontSize: 12, color: Color(0xFF63776B)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      );
}

class _DetailField extends StatelessWidget {
  const _DetailField(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF6D7F74)),
            ),
            const SizedBox(height: 3),
            Text(
              value.isEmpty ? 'Not available' : value,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ],
        ),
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
            color: const Color(0xFFD8E2DB),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
}
