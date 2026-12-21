import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'dashboard_page.dart';
import 'dashboard_theme.dart';
import 'models.dart';
import 'published_picker.dart';
import 'published_filter.dart';
import 'nt_tender_repository.dart';
import 'session.dart';
import 'saved_login.dart';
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
    final rows =
        directory.entries.where((e) => e.count > 0 || e.tenDays > 0).toList();
    return Arrival(
      child: RefreshIndicator(
        onRefresh: directory.refresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: rows.length + 2,
          itemBuilder: (context, i) => i == 0
              ? _heading()
              : i == rows.length + 1
                  ? Column(children: [
                      _row(directory.all, total: true),
                      if (rows.isEmpty)
                        Notice(
                            'No tenders in these dates',
                            'Choose another date range or refresh.',
                            'Refresh',
                            directory.refresh)
                    ])
                  : _row(rows[i - 1]),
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
                          ? '${formatDate(directory.date)} · Dhaka time'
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
          if (directory.loading) const LinearProgressIndicator(minHeight: 2),
          _cells(null),
        ],
      );

  Widget _row(Website site, {bool total = false}) => _cells(site, total: total);

  Widget _cells(Website? site, {bool total = false}) {
    final head = site == null;
    final compact = MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final first = directory.period;
    final ten = directory.recent!;
    final labels = [
      'Website',
      first.isToday
          ? 'Today'
          : first.hasRange
              ? 'Selected'
              : 'All dates',
      'Last 10 days'
    ];
    final border = BorderSide(color: line);
    Widget cell(int i) {
      final filter = i == 2 || (i == 0 && site?.count == 0) ? ten : first;
      final n = i == 1 ? site?.count : site?.tenDays;
      final text = head
          ? labels[i]
          : i == 0
              ? site.name
              : '$n';
      return InkWell(
        key: ValueKey('${site?.id ?? "header"}-$i'),
        onTap: head || directory.loading ? null : () => open(site, filter),
        child: Container(
          constraints: BoxConstraints(minHeight: head ? 44 : 62),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
          alignment: Alignment.center,
          child: Container(
            constraints: BoxConstraints(minWidth: head || i == 0 ? 0 : 42),
            padding: head || i == 0
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
                color: head || i == 0
                    ? null
                    : n == 0
                        ? mist
                        : i == 1
                            ? sun
                            : const Color(0xffe7efff),
                borderRadius: BorderRadius.circular(12)),
            child: Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: head
                        ? 12
                        : i == 0
                            ? 14
                            : 16,
                    fontWeight:
                        total || i != 0 ? FontWeight.w800 : FontWeight.w600,
                    color: head
                        ? muted
                        : i == 2
                            ? const Color(0xff164eae)
                            : ink)),
          ),
        ),
      );
    }

    if (compact && !head) {
      return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          color: total ? const Color(0xfffff9dd) : Colors.white,
          shape: RoundedRectangleBorder(
              side: border, borderRadius: BorderRadius.circular(18)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            cell(0),
            const Divider(),
            for (final i in [1, 2])
              Row(children: [
                Expanded(child: Text(labels[i], textAlign: TextAlign.center)),
                Expanded(child: cell(i))
              ])
          ]));
    }
    if (compact) return const SizedBox.shrink();
    final radius = BorderRadius.vertical(
        top: head ? const Radius.circular(16) : Radius.zero,
        bottom: total ? const Radius.circular(16) : Radius.zero);
    return Material(
        color: head
            ? mist
            : total
                ? const Color(0xfffff9dd)
                : Colors.white,
        clipBehavior: Clip.antiAlias,
        borderRadius: radius,
        child: Table(
            columnWidths: const {
              0: FlexColumnWidth(1.6),
              1: FlexColumnWidth(1),
              2: FlexColumnWidth(1.2)
            },
            border: TableBorder(
                top: head ? border : BorderSide.none,
                bottom: border,
                left: border,
                right: border,
                verticalInside: border,
                borderRadius: radius),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(children: [cell(0), cell(1), cell(2)])
            ]));
  }
}
