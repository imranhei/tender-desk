import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dashboard_theme.dart';
import 'models.dart';
import 'style.dart' show LoadingCenter, Notice;

typedef Field = (String, String);
List<Field> tenderFields(Tender t) => [
      ('Website', t.source),
      ('Reference', t.reference.isEmpty ? t.externalId : t.reference),
      ('Organisation', t.agency),
      ('Status', t.isOpen ? 'Open' : 'Closed'),
      ('Opening · ${t.openingDateLabel}', t.openingDateDisplay),
      (
        'Closing',
        t.closingAt == null
            ? formatDate(t.closingDate)
            : formatTenderDateTime(t.closingAt, source: t.source)
      ),
      ('Fit with', t.fitFor.isEmpty ? 'Not set' : t.fitFor.join(', ')),
      (
        'Assigned person',
        t.assignedPerson?.trim().isNotEmpty == true
            ? t.assignedPerson!
            : 'Not assigned'
      ),
      (
        t.cbdName == 'Office' ? 'Office distance' : 'CBD distance',
        t.distanceDisplay
      ),
      (
        'Distance method',
        t.distanceMethod ?? (t.distanceKm == null ? 'Not set' : 'Manual')
      ),
      ('Location', t.location),
      ('Region', t.region),
      ('Release date', formatDate(t.releaseDate)),
      ('Added to database', formatTenderDateTime(t.addedAt, source: t.source)),
      ('Work type', t.workType),
      ('Source status', t.sourceStatus),
      ('Favorite', t.isFavorite ? 'Yes' : 'No'),
      ('External ID', t.externalId),
      ('Last updated', formatTenderDateTime(t.updatedAt, source: t.source)),
      ('Distance reference', t.cbdName),
      ('Tender URL', t.sourceUrl),
      ('Scope of work', t.description),
    ];

/// Render from the complete model, independent of the visible scroll area.
class TenderPng {
  static const _ink = Color(0xFF151515), _accent = Color(0xFF2861C5);
  static const _width = 1080.0, _bottom = 3000.0;
  late ui.PictureRecorder _rec;
  late Canvas _canvas;
  double _y = 0;
  final _images = <Uint8List>[];

  TextPainter _type(
      String text, double size, double width, Color color, FontWeight weight) {
    return TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: size,
                height: 1.29,
                fontWeight: weight,
                color: color)),
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: width);
  }

  double _text(String text, double size, double x, double y, double width,
      Color color, FontWeight weight) {
    final p = _type(text, size, width, color, weight);
    p.paint(_canvas, Offset(x, y));
    final height = p.height;
    p.dispose();
    return height;
  }

  void _start() {
    _rec = ui.PictureRecorder();
    _canvas = Canvas(_rec)..drawColor(Colors.white, BlendMode.src);
    _canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(52, 44, 68, 68), const Radius.circular(18)),
        Paint()..color = const Color(0xffffd641));
    _canvas.drawPath(
        Path()
          ..moveTo(68, 79)
          ..lineTo(81, 92)
          ..lineTo(105, 65),
        Paint()
          ..color = const Color(0xff135be4)
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke);
    _text('Tender Mate', 38, 140, 53, 540, _ink, FontWeight.w800);
    _text('INTERNAL    /    ${_images.length + 1}', 25, 800, 64, 260, _accent,
        FontWeight.w700);
    _y = 148;
  }

  Future<void> _finish() async {
    _canvas.drawRect(Rect.fromLTWH(0, _y + 20, _width, 12),
        Paint()..color = const Color(0xffffd641));
    final picture = _rec.endRecording();
    final image = await picture.toImage(1080, (_y + 32).ceil());
    picture.dispose();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('PNG unavailable');
      _images.add(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  }

  Future<void> _room(double h) async {
    if (_y + h <= _bottom) return;
    await _finish();
    _start();
  }

  // Break unusually long fields at grapheme boundaries without cutting off text.
  Future<void> _full(String label, String value, {bool title = false}) async {
    final size = title ? 44.0 : 30.0;
    var rest = (value.trim().isEmpty ? 'Not provided' : value).characters;
    var first = true;
    while (rest.isNotEmpty) {
      final part = rest.take(1400).toString();
      final p = _type(
          part, size, 976, _ink, title ? FontWeight.w800 : FontWeight.w400);
      final lines = p.computeLineMetrics();
      var count = part.characters.length;
      if (lines.length > 14) {
        final l = lines[13];
        final end = p.getPositionForOffset(Offset(975, l.baseline - 2)).offset;
        count = part.substring(0, end).characters.length.clamp(1, count);
      }
      p.dispose();
      final text = rest.take(count).toString();
      final q = _type(
          text, size, 976, _ink, title ? FontWeight.w800 : FontWeight.w400);
      await _room(q.height + 84);
      if (!title) {
        _y += _text(first ? label : '$label (continued)', 25, 52, _y, 976,
                _accent, FontWeight.w700) +
            8;
      }
      q.paint(_canvas, Offset(52, _y));
      _y += q.height + 30;
      q.dispose();
      rest = rest.skip(count);
      first = false;
    }
  }

  Future<List<Uint8List>> render(Tender tender) async {
    _images.clear();
    _start();
    await _full('Title', tender.title, title: true);
    final fields = tenderFields(tender);
    for (int i = 0; i < fields.length; i += 2) {
      final pair = fields.sublist(i, i + 2);
      final values = pair
          .map((e) => _type(e.$2.trim().isEmpty ? 'Not provided' : e.$2, 30,
              446, _ink, FontWeight.w600))
          .toList();
      final h =
          values.map((p) => p.height).reduce((a, b) => a > b ? a : b) + 86;
      if (h > 350 || i == fields.length - 2) {
        for (final field in pair) {
          await _full(field.$1, field.$2);
        }
      } else {
        await _room(h + 12);
        _canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(48, _y, 984, h), const Radius.circular(18)),
            Paint()
              ..color = (i == 6 || i == 8)
                  ? dashboardLightYellow
                  : dashboardLightNavy);
        for (int j = 0; j < 2; j++) {
          final x = 70.0 + j * 492;
          _text(pair[j].$1, 24, x, _y + 18, 456, _accent, FontWeight.w600);
          values[j].paint(_canvas, Offset(x, _y + 56));
        }
        _y += h + 12;
      }
      for (final p in values) {
        p.dispose();
      }
    }
    await _finish();
    return _images;
  }
}

class PngPreview extends StatefulWidget {
  const PngPreview(this.tender, {super.key});
  final Tender tender;
  @override
  State<PngPreview> createState() => _PngPreviewState();
}

class _PngPreviewState extends State<PngPreview> {
  late Future<List<Uint8List>> pages = TenderPng().render(widget.tender);
  bool busy = false;
  Future<void> share(List<Uint8List> images) async {
    setState(() => busy = true);
    try {
      await const MethodChannel('au.com.tec.tender_mobile/png')
          .invokeMethod<void>('share', images);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Unable to share. Check available storage and sharing apps.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
        title: const Text(
          'PNG preview',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        toolbarHeight: 64,
        backgroundColor: Colors.white,
        foregroundColor: dashboardNavy,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        scrolledUnderElevation: 2,
      ),
      backgroundColor: dashboardBackground,
      body: SafeArea(
          child: FutureBuilder<List<Uint8List>>(
              future: pages,
              builder: (context, state) {
                if (state.hasError) {
                  return Center(
                      child: Notice(
                          'Could not create PNG',
                          'Try again before sharing.',
                          'Retry',
                          () => setState(() =>
                              pages = TenderPng().render(widget.tender))));
                }
                final images = state.data;
                if (images == null) {
                  return const LoadingCenter('Preparing tender…');
                }
                return Column(children: [
                  Expanded(
                      child: ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: images.length,
                          itemBuilder: (_, i) => Center(
                              child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  constraints:
                                      const BoxConstraints(maxWidth: 620),
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.memory(images[i],
                                          width: double.infinity,
                                          fit: BoxFit.fitWidth,
                                          semanticLabel:
                                              'Tender page ${i + 1} of ${images.length}')))))),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: Column(children: [
                        Text(
                            'Includes Fit with, assigned person and distance. Share only with authorised recipients.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 8),
                        if (!kIsWeb &&
                            defaultTargetPlatform == TargetPlatform.android)
                          FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: dashboardYellow,
                                foregroundColor: dashboardNavy,
                              ),
                              onPressed: busy ? null : () => share(images),
                              icon: const Icon(Icons.share_outlined),
                              label: Text(busy
                                  ? 'Preparing…'
                                  : images.length == 1
                                      ? 'Share on WhatsApp'
                                      : 'Share ${images.length} PNGs on WhatsApp'))
                        else
                          const Text(
                              'Open the Android app to share on WhatsApp.'),
                      ]))
                ]);
              })));
}
