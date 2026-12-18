import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'dashboard_page.dart';
import 'dashboard_theme.dart';
import 'models.dart';
import 'published_picker.dart';
import 'nt_tender_repository.dart';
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
  late final WebsiteDirectory directory = WebsiteDirectory(widget.session);
  late final NtTenderRepository repository =
      NtTenderRepository(widget.session, directory);
  late final Member member = widget.session.user!;
  bool leaving = false, opening = false;
  @override
  void initState() {
    super.initState();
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

  Future<void> open(Website site) async {
    if (opening || leaving) return;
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
    if (mounted && widget.session.user != null) unawaited(directory.refresh());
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
                      builder: (_, __) => _content(initials),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _content(String initials) {
    final loading = directory.date == null && directory.error == null;
    return Stack(fit: StackFit.expand, children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Row(children: [
            const Expanded(child: Brand()),
            IconButton(
              tooltip: 'Account',
              onPressed: profile,
              icon: CircleAvatar(
                radius: 19,
                backgroundColor: mist,
                child: Text(initials,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
              ),
            ),
          ]),
        ),
        if (!loading) Expanded(child: _list()),
      ]),
      if (loading)
        const IgnorePointer(child: LoadingCenter('Loading websites…')),
    ]);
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
    final rows = directory.entries;
    return Arrival(
      child: RefreshIndicator(
        onRefresh: directory.refresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: rows.length + 1,
          itemBuilder: (context, i) =>
              i == 0 ? _heading() : _WebsiteRow(rows[i - 1], open),
        ),
      ),
    );
  }

  Widget _heading() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const Text('Tender websites',
                      style: TextStyle(
                          fontSize: 26,
                          letterSpacing: -.8,
                          fontWeight: FontWeight.w700,
                          height: 1.22)),
                  const SizedBox(height: 6),
                  Text(
                      directory.period.isToday
                          ? 'Published today · ${formatDate(directory.date)}'
                          : 'Published · ${directory.period.label}',
                      style: const TextStyle(color: muted, fontSize: 15)),
                ])),
            PublishedPicker(directory),
          ]),
          const SizedBox(height: 22),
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
          _WebsiteRow(directory.all, open, featured: true),
          const SizedBox(height: 8),
          if (directory.entries.isEmpty)
            Notice('No websites configured', 'Check your source settings.',
                'Refresh', directory.refresh),
        ],
      );
}

class _WebsiteRow extends StatelessWidget {
  const _WebsiteRow(this.site, this.open, {this.featured = false});
  final Website site;
  final ValueChanged<Website> open;
  final bool featured;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(featured ? 14 : 8);
    return Column(children: [
      Material(
          color: featured ? butter : Colors.white,
          borderRadius: radius,
          child: InkWell(
              onTap: () => open(site),
              borderRadius: radius,
              child: Container(
                  constraints: BoxConstraints(minHeight: featured ? 56 : 52),
                  padding: EdgeInsets.fromLTRB(featured ? 15 : 10, 9, 9, 9),
                  child: Row(children: [
                    Expanded(
                        child: Text(site.name,
                            style: TextStyle(
                                fontSize: featured ? 17 : 16,
                                color: ink,
                                letterSpacing: -.25,
                                fontWeight: featured
                                    ? FontWeight.w700
                                    : FontWeight.w500))),
                    const SizedBox(width: 8),
                    Container(
                        constraints: const BoxConstraints(minWidth: 44),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                            color: featured
                                ? Colors.transparent
                                : const Color(0xfff0f1f3),
                            borderRadius: BorderRadius.circular(22)),
                        child: Text('${site.count}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: featured ? 18 : 15,
                                fontWeight: FontWeight.w600,
                                color: ink))),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right_rounded,
                        color: featured ? ink : muted, size: 21),
                  ])))),
      if (!featured) const Divider(indent: 10, endIndent: 8)
    ]);
  }
}
