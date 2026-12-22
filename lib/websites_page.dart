import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'dashboard_page.dart';
import 'dashboard_theme.dart';
import 'models.dart';
import 'nt_tender_repository.dart';
import 'published_filter.dart';
import 'published_picker.dart';
import 'saved_login.dart';
import 'session.dart';
import 'style.dart';
import 'websites.dart';

class WebsitesPage extends StatefulWidget {
  const WebsitesPage(this.session, {super.key});
  final Session session;
  @override
  State<WebsitesPage> createState() => _WebsitesPageState();
}

class _WebsitesPageState extends State<WebsitesPage>
    with WidgetsBindingObserver {
  late final WebsiteDirectory directory =
      WebsiteDirectory(widget.session, compare: true);
  late final NtTenderRepository repository;
  late final Member member = widget.session.user!;
  bool leaving = false, opening = false;
  @override
  void initState() {
    super.initState();
    repository = NtTenderRepository(widget.session, directory);
    WidgetsBinding.instance.addObserver(this);
    unawaited(directory.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !leaving) {
      unawaited(directory.refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    repository.close();
    directory.dispose();
    super.dispose();
  }

  Future<void> open(Website site, PublishedFilter filter) async {
    if (opening || leaving || directory.loading) return;
    final original = directory.period;
    directory.openPeriod(filter);
    opening = true;
    final theme = dashboardTheme();
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Theme(
          data: theme,
          child: ScaffoldMessenger(
            child: TenderDashboard(
              repository: repository,
              initialWebsite: site.id,
              directory: directory,
            ),
          ),
        ),
      ));
    } finally {
      opening = false;
    }
    if (mounted && widget.session.user != null) {
      unawaited(directory.select(original));
    }
  }

  Future<void> profile() async {
    var legacy = false;
    try {
      legacy = await repository.hasLegacyEdits();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Cannot read saved edits on this device.')));
      }
    }
    if (!mounted) return;
    final result = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(member.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 22)),
                      Text(member.email, style: const TextStyle(color: muted)),
                      const SizedBox(height: 18),
                      const Text(
                          'Favorites, assignments, company fit and distances are saved for your account on this device.'),
                      const SizedBox(height: 14),
                      if (legacy)
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.download_outlined),
                            title: const Text('Import earlier device edits'),
                            onTap: () => Navigator.pop(ctx, 'import')),
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.refresh_rounded),
                          title: const Text('Refresh websites'),
                          onTap: () => Navigator.pop(ctx, 'refresh')),
                      if (SavedLogin.available)
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.key_off_outlined),
                            title: const Text('Forget saved login'),
                            onTap: () => Navigator.pop(ctx, 'forget')),
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.logout_rounded),
                          title: const Text('Sign out'),
                          onTap: () => Navigator.pop(ctx, 'logout')),
                    ]))));
    if (!mounted) return;
    if (result == 'logout') {
      setState(() => leaving = true);
      await widget.session.logout();
    } else if (result == 'forget') {
      var resultText = 'Saved login removed from this device.';
      try {
        await SavedLogin(widget.session.base).forget();
      } catch (_) {
        resultText = 'Could not clear saved login. Please try again.';
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(resultText)));
      }
    } else if (result == 'refresh') {
      await directory.refresh();
    } else if (result == 'import') {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Import your edits?'),
                  content: Text(
                      'Only import if the previous favorites and edits on this device are yours. They will move to ${member.email}. Current edits take priority.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Import'))
                  ]));
      if (!mounted || ok != true) return;
      var feedback = 'Saved edits imported.';
      try {
        await repository.importLegacyEdits();
      } catch (_) {
        feedback = 'Could not finish importing. Check device storage.';
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(feedback)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = member.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((v) => v.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: leaving ? null : _topBar(initials),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: leaving
                ? const LoadingCenter('Signing out…')
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: ListenableBuilder(
                      listenable: directory,
                      builder: (_, __) => _content(),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _topBar(String initials) => AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        titleSpacing: 0,
        backgroundColor: Colors.white,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x3325364D),
        elevation: 2,
        scrolledUnderElevation: 2,
        shape: const Border(
          bottom: BorderSide(color: Color(0xFFE0E5EC)),
        ),
        title: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  const Expanded(child: Brand()),
                  IconButton(
                    tooltip: 'Account',
                    onPressed: profile,
                    icon: CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFFE7EFFF),
                      child: Text(
                        initials,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2861C5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _content() {
    final loading = directory.date == null && directory.error == null;
    if (loading) {
      return const LoadingCenter('Loading websites…');
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: _list(),
    );
  }

  Widget _list() {
    if (directory.date == null) {
      return Center(
        child: SingleChildScrollView(
          child: Notice('Couldn’t load websites', directory.error!, 'Try again',
              directory.refresh),
        ),
      );
    }
    final rows =
        directory.entries.where((e) => e.count > 0 || e.tenDays > 0).toList();
    return Arrival(
      child: RefreshIndicator(
        onRefresh: directory.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _heading(),
            const SizedBox(height: 16),
            _overview(),
            const SizedBox(height: 22),
            if (rows.isNotEmpty)
              _websiteBreakdown(rows)
            else
              Notice(
                'No tenders in these dates',
                'Choose another date range or refresh.',
                'Refresh',
                directory.refresh,
              ),
          ],
        ),
      ),
    );
  }

  String get _periodLabel => directory.period.isToday
      ? 'Today'
      : directory.period.hasRange
          ? 'Selected'
          : 'All dates';

  static const _navy = Color(0xFF172D50);
  static const _blue = Color(0xFF2861C5);
  static const _border = Color(0xFFE3EAF2);

  Widget _heading() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tender websites',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 27,
                        letterSpacing: -.8,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      directory.period.isToday
                          ? '${formatDate(directory.date)} · Dhaka time'
                          : 'Published · ${directory.period.label}',
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: _border),
                ),
                child: PublishedPicker(directory),
              ),
            ],
          ),
          if (directory.error != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Showing earlier counts'),
              subtitle: Text(directory.error!),
              trailing: IconButton(
                tooltip: 'Retry',
                icon: const Icon(Icons.refresh),
                onPressed: directory.refresh,
              ),
            ),
          if (directory.loading)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(minHeight: 2),
            ),
        ],
      );

  Widget _overview() {
    final site = directory.all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('all-0'),
            borderRadius: BorderRadius.circular(8),
            onTap: directory.loading
                ? null
                : () => open(
                      site,
                      site.count == 0 ? directory.recent! : directory.period,
                    ),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'All websites',
                      style: TextStyle(
                        color: ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 19, color: muted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _metric(site, recent: false)),
            const SizedBox(width: 12),
            Expanded(child: _metric(site, recent: true)),
          ],
        ),
      ],
    );
  }

  Widget _metric(Website site, {required bool recent}) {
    final n = recent ? site.tenDays : site.count;
    final label = recent ? 'Last 10 days' : _periodLabel;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: _border),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('all-${recent ? 2 : 1}'),
        onTap: directory.loading
            ? null
            : () => open(site, recent ? directory.recent! : directory.period),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    recent
                        ? Icons.layers_outlined
                        : Icons.calendar_today_outlined,
                    size: 18,
                    color: recent ? _blue : const Color(0xFFA57A08),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '$n',
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 32,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tenders',
                style: TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _sourceColor(String id) => switch (id) {
        'nt_tenders' => const Color(0xFF8269C4),
        'vendorpanel' => const Color(0xFF326DC4),
        'wa_tenders' => const Color(0xFFA87A06),
        'qld_tenders' => const Color(0xFF168A76),
        'vic_tenders' => const Color(0xFFB65C4C),
        'tas_tenders' => const Color(0xFF387D9D),
        'austender' => const Color(0xFF475B78),
        'sa_tenders' => const Color(0xFFAC648F),
        _ => const Color(0xFF596D89),
      };

  Widget _websiteBreakdown(List<Website> rows) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 15, 13, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Website breakdown',
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  letterSpacing: -.25,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text('Website',
                        style: TextStyle(color: muted, fontSize: 12)),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text(_periodLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: muted, fontSize: 12)),
                  ),
                  const SizedBox(
                    width: 72,
                    child: Text('10 days',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 12)),
                  ),
                  const SizedBox(width: 18),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(color: _border),
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(color: _border),
                _sourceRow(rows[i]),
              ],
            ],
          ),
        ),
      );

  Widget _sourceRow(Website site) {
    final accent = _sourceColor(site.id);
    final VoidCallback? openSite = directory.loading
        ? null
        : () => open(
              site,
              site.count == 0 ? directory.recent! : directory.period,
            );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            key: ValueKey('${site.id}-0'),
            borderRadius: BorderRadius.circular(9),
            onTap: openSite,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withAlpha(20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child:
                        Icon(Icons.language_rounded, size: 18, color: accent),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      site.name,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _countCell(site, recent: false, accent: accent),
        _countCell(site, recent: true, accent: accent),
        InkWell(
          onTap: openSite,
          child: SizedBox(
            width: 18,
            height: 56,
            child: Transform.rotate(
              angle: -0.785398, // 45 degrees clockwise
              child: const Icon(
                Icons.link_rounded,
                color: muted,
                size: 18,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _countCell(Website site,
      {required bool recent, required Color accent}) {
    final n = recent ? site.tenDays : site.count;
    final label = recent ? 'Last 10 days' : _periodLabel;
    final VoidCallback? onTap = directory.loading
        ? null
        : () => open(site, recent ? directory.recent! : directory.period);
    return Semantics(
      label: '${site.name}, $label, $n tenders',
      button: true,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('${site.id}-${recent ? 2 : 1}'),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: recent ? 72 : 56,
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$n',
              style: TextStyle(
                color: n == 0 ? muted : (recent ? accent : ink),
                fontSize: recent ? 17 : 14,
                fontWeight: recent ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
