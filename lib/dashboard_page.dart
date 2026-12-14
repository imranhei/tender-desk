import 'dart:async';

// Keep this compatibility import for Flutter 3.24–3.50 projects.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'models.dart';
import 'sheets.dart';
import 'tender_card.dart';
import 'tender_repository.dart';

class TenderDashboard extends StatefulWidget {
  const TenderDashboard({super.key, this.repository});
  final TenderRepository? repository;

  @override
  State<TenderDashboard> createState() => _TenderDashboardState();
}

class _TenderDashboardState extends State<TenderDashboard>
    with WidgetsBindingObserver {
  late final TenderRepository _repository;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _busyIds = <int>{};
  TenderTab _tab = TenderTab.opening;
  DashboardSummary? _summary;
  List<Tender> _items = [];
  String _query = '';
  String _fit = '';
  int _page = 1;
  int _total = 0;
  int _listSequence = 0;
  int _summarySequence = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _resetting = false;
  String? _listError;
  String? _pageError;
  String? _summaryError;
  Timer? _searchTimer;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? DemoTenderRepository();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _listSequence++;
    _summarySequence++;
    _searchTimer?.cancel();
    _scroll.dispose();
    _search.dispose();
    _repository.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 450 &&
        _pageError == null) {
      unawaited(_loadPage(reset: false));
    }
  }

  Future<void> _refresh() async {
    _searchTimer?.cancel();
    await Future.wait([_loadPage(reset: true), _readSummary()]);
  }

  Future<void> _loadPage({required bool reset}) async {
    if (!mounted) return;
    if (!reset && (_loading || _loadingMore || !_hasMore)) return;
    final sequence = reset ? ++_listSequence : _listSequence;
    final nextPage = reset ? 1 : _page + 1;
    final selectedTab = _tab;
    final query = _query;
    final fit = _fit;
    setState(() {
      if (reset) {
        _loading = true;
        _loadingMore = false;
        _listError = null;
      } else {
        _loadingMore = true;
      }
      _pageError = null;
    });
    try {
      final result = await _repository.tenders(
        tab: selectedTab,
        query: query,
        fitFor: fit,
        page: nextPage,
      );
      if (!mounted || sequence != _listSequence) return;
      setState(() {
        if (reset) {
          _items = result.items;
        } else {
          final seen = _items.map((item) => item.id).toSet();
          _items = [
            ..._items,
            ...result.items.where((item) => seen.add(item.id)),
          ];
        }
        _page = result.page;
        _total = result.total;
        _hasMore = result.hasMore;
      });
    } catch (error) {
      if (!mounted || sequence != _listSequence) return;
      setState(() {
        if (reset) {
          _listError = error.toString();
        } else {
          _pageError = error.toString();
        }
      });
    } finally {
      if (mounted && sequence == _listSequence) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _readSummary() async {
    final sequence = ++_summarySequence;
    try {
      final result = await _repository.dashboard();
      if (!mounted || sequence != _summarySequence) return;
      setState(() {
        _summary = result;
        _summaryError = null;
      });
    } catch (error) {
      if (!mounted || sequence != _summarySequence) return;
      setState(() => _summaryError = error.toString());
    }
  }

  void _changeTab(TenderTab tab) {
    if (tab == _tab) return;
    _searchTimer?.cancel();
    setState(() {
      _tab = tab;
      _items = [];
      _total = 0;
      _hasMore = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_loadPage(reset: true));
  }

  void _changeSearch(String value) {
    _searchTimer?.cancel();
    _listSequence++;
    setState(() {
      _query = value.trim();
      _loading = true;
      _loadingMore = false;
    });
    _searchTimer = Timer(const Duration(milliseconds: 350), () {
      if (_scroll.hasClients) _scroll.jumpTo(0);
      unawaited(_loadPage(reset: true));
    });
  }

  void _changeFit(String value) {
    if (value == _fit) return;
    _searchTimer?.cancel();
    setState(() => _fit = value);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_loadPage(reset: true));
  }

  Future<Tender> _saveTender(
    Tender tender,
    Map<String, dynamic> changes,
  ) async {
    if (_busyIds.contains(tender.id)) {
      throw const RepositoryException('This tender is already being saved.');
    }
    setState(() => _busyIds.add(tender.id));
    try {
      final updated = await _repository.update(tender.id, changes);
      if (!mounted) return updated;
      var reloadPage = false;
      setState(() {
        final exclude = (_tab == TenderTab.favorite && !updated.isFavorite) ||
            (_fit.isNotEmpty && !updated.fitFor.contains(_fit));
        if (exclude && _items.any((item) => item.id == updated.id)) {
          reloadPage = _hasMore;
          _items = _items.where((item) => item.id != updated.id).toList();
          if (_total > 0) _total--;
        } else {
          _items = _items
              .map((item) => item.id == updated.id ? updated : item)
              .toList();
        }
      });
      // Removing a filtered row shifts later page offsets. Start again so the
      // next page cannot skip the record that moved across the page boundary.
      if (reloadPage) unawaited(_loadPage(reset: true));
      unawaited(_readSummary());
      return updated;
    } on RepositoryException catch (error) {
      if (mounted && error.statusCode == 404) unawaited(_refresh());
      rethrow;
    } finally {
      if (mounted) setState(() => _busyIds.remove(tender.id));
    }
  }

  Future<void> _favorite(Tender tender) async {
    try {
      final updated = await _saveTender(tender, {
        'is_favorite': !tender.isFavorite,
      });
      if (!mounted) return;
      _snack(
        updated.isFavorite ? 'Added to Favorite.' : 'Removed from Favorite.',
      );
    } catch (error) {
      if (mounted) _snack(error.toString());
    }
  }

  Future<void> _resetDemoData() async {
    if (_resetting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset demo data?'),
        content: const Text(
          'This clears your demo favorites, assignments and edits, then restores '
          'the sample tenders with fresh dates. Other app data is not changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _resetting = true);
    _searchTimer?.cancel();
    _listSequence++;
    _summarySequence++;
    try {
      await _repository.resetDemoData();
      if (!mounted) return;
      _search.clear();
      setState(() {
        _tab = TenderTab.opening;
        _query = '';
        _fit = '';
        _items = [];
        _total = 0;
        _hasMore = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      await _refresh();
      if (mounted) {
        _snack('Sample tenders restored. Your demo edits were cleared.');
      }
    } catch (error) {
      if (mounted) _snack(error.toString());
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showDemoInfo() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'About demo',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close about demo',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'These are fictional NT tenders for testing the interface. '
                'No API, account or backend connection is needed.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 16),
              const Text(
                'Try Opening, Favorite and Closing Soon. Edit company fit and '
                'distance, then assign a person to any favorite. Discard removes '
                'a favorite from your shortlist; it keeps the sample tender.',
                style: TextStyle(height: 1.5),
              ),
              const SizedBox(height: 16),
              const Text(
                'Your edits are saved on this device and remain after restarting. '
                'Refresh reloads those local records. Closing Soon shows open '
                'tenders due within 3 days. NT deadlines use ACST.',
                style: TextStyle(height: 1.5),
              ),
              const SizedBox(height: 16),
              const Text(
                'Daily collection, SQL storage and 10-day automatic deletion '
                'are deferred until you connect your future backend. '
                'Reset the demo to restore its examples and dates.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: Color(0xFF687C70),
                ),
              ),
              if (_summaryError != null) ...[
                const SizedBox(height: 16),
                Text(
                  _summaryError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _resetting
                      ? null
                      : () {
                          Navigator.pop(sheetContext);
                          unawaited(_resetDemoData());
                        },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Reset demo data'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tender Desk',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 23),
              ),
              Text(
                'UI demo',
                style: TextStyle(fontSize: 10, color: Color(0xFF687C70)),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh demo list',
              onPressed: _loading || _resetting ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'About demo',
              onPressed: _showDemoInfo,
              icon: const Icon(Icons.info_outline_rounded),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  children: [
                    if (constraints.maxHeight > 480)
                      _SummaryHeader(
                        hasError: _summaryError != null,
                        onTap: _showDemoInfo,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFE9EFEB),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: TenderTab.values
                              .map(
                                (tab) => Expanded(
                                  child: _DashboardTab(
                                    label: tab.label,
                                    count: _summary?.countFor(tab),
                                    selected: tab == _tab,
                                    onTap: () => _changeTab(tab),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _search,
                              onChanged: _changeSearch,
                              onSubmitted: (_) {
                                _searchTimer?.cancel();
                                unawaited(_loadPage(reset: true));
                              },
                              textInputAction: TextInputAction.search,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Search title, reference, location…',
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 22,
                                ),
                                suffixIcon: _search.text.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: 'Clear search',
                                        onPressed: () {
                                          _search.clear();
                                          _changeSearch('');
                                        },
                                        icon: const Icon(Icons.close, size: 18),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PopupMenuButton<String>(
                            tooltip: 'Filter by company fit',
                            initialValue: _fit,
                            onSelected: _changeFit,
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: '',
                                child: Text('All company fits'),
                              ),
                              ...companyFits.map(
                                (fit) =>
                                    PopupMenuItem(value: fit, child: Text(fit)),
                              ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _fit.isEmpty
                                    ? Colors.white
                                    : const Color(0xFFFFF1D0),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFFDCE6E1)),
                              ),
                              child: Icon(
                                Icons.tune_rounded,
                                color: _fit.isEmpty
                                    ? const Color(0xFF51685B)
                                    : const Color(0xFF8A6720),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _loading && _items.isEmpty
                                  ? 'Loading opportunities…'
                                  : '$_total ${_total == 1 ? 'opportunity' : 'opportunities'}${_fit.isEmpty ? '' : ' · $_fit'}',
                              style: const TextStyle(
                                color: Color(0xFF6D7E73),
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (_fit.isNotEmpty)
                            InkWell(
                              onTap: () => _changeFit(''),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Text(
                                  'Clear filter',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                          else
                            Text(
                              _tab == TenderTab.closingSoon
                                  ? 'Next ${_summary?.closingSoonDays ?? 3} days'
                                  : _tab == TenderTab.favorite
                                      ? 'Saved on this device'
                                      : 'Newest first',
                              style: const TextStyle(
                                color: Color(0xFF819086),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 2,
                      child: _loading && _items.isNotEmpty
                          ? const LinearProgressIndicator(minHeight: 2)
                          : null,
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _refresh,
                        child: _buildList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _buildList() {
    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(22),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 70),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_listError != null)
            _EmptyState(
              icon: Icons.info_outline,
              title: 'Couldn’t load demo data',
              message: _listError!,
              primaryLabel: 'Try again',
              onPrimary: _refresh,
              secondaryLabel: 'About demo',
              onSecondary: _showDemoInfo,
            )
          else
            _EmptyState(
              icon: _query.isNotEmpty || _fit.isNotEmpty
                  ? Icons.search_off_outlined
                  : _tab == TenderTab.favorite
                      ? Icons.star_outline_rounded
                      : _tab == TenderTab.closingSoon
                          ? Icons.event_available_outlined
                          : Icons.inbox_outlined,
              title: _query.isNotEmpty || _fit.isNotEmpty
                  ? 'No matching opportunities'
                  : _tab == TenderTab.favorite
                      ? 'Your shortlist starts here'
                      : _tab == TenderTab.closingSoon
                          ? 'No deadlines coming up'
                          : 'Ready for new opportunities',
              message: _query.isNotEmpty || _fit.isNotEmpty
                  ? 'Try another search or clear the company filter.'
                  : _tab == TenderTab.favorite
                      ? 'Add a tender to Favorite from Opening, then assign a person to follow it up.'
                      : _tab == TenderTab.closingSoon
                          ? 'No open tenders close in the next ${_summary?.closingSoonDays ?? 3} days.'
                          : 'Reset the sample tenders to keep exploring the interface.',
              primaryLabel: _query.isNotEmpty || _fit.isNotEmpty
                  ? 'Clear filters'
                  : _tab == TenderTab.favorite
                      ? 'Browse Opening'
                      : 'Reset demo data',
              onPrimary: _query.isNotEmpty || _fit.isNotEmpty
                  ? () {
                      _search.clear();
                      setState(() {
                        _query = '';
                        _fit = '';
                      });
                      unawaited(_loadPage(reset: true));
                    }
                  : _tab == TenderTab.favorite
                      ? () => _changeTab(TenderTab.opening)
                      : _resetting
                          ? null
                          : _resetDemoData,
            ),
        ],
      );
    }
    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: _items.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          if (_listError == null) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1D9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Showing the last loaded list. $_listError',
              style: const TextStyle(fontSize: 12, color: Color(0xFF795B23)),
            ),
          );
        }
        if (index == _items.length + 1) {
          if (_loadingMore) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          if (_pageError != null) {
            return Column(
              children: [
                Text(_pageError!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: () => _loadPage(reset: false),
                  child: const Text('Retry loading more'),
                ),
              ],
            );
          }
          if (_hasMore) {
            return OutlinedButton(
              onPressed: () => _loadPage(reset: false),
              child: const Text('Load more tenders'),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              '${_items.length} demo tenders shown',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFF87968D)),
            ),
          );
        }
        final tender = _items[index - 1];
        return TenderCard(
          key: ValueKey(tender.id),
          tender: tender,
          favoriteTab: _tab == TenderTab.favorite,
          busy: _busyIds.contains(tender.id),
          onOpen: () => showTenderDetails(context, tender, _saveTender),
          onEdit: () => showTenderEditor(context, tender, _saveTender),
          onFavorite: () => _favorite(tender),
        );
      },
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.hasError, required this.onTap});
  final bool hasError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF184E40),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 15, 15, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NORTHERN TERRITORY · UI DEMO',
                    style: TextStyle(
                      color: Color(0xFFCBE0CC),
                      fontSize: 10,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Electrical & mechanical',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.science_outlined,
                        size: 17,
                        color: Color(0xFFE8D29A),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Sample tenders · on this device',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFFE8D29A),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              hasError
                                  ? 'Couldn’t load all counts · Tap for details'
                                  : 'Explore, edit and build your shortlist',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFFBDD5C5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: Color(0xFFBDD5C5),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '$label, ${count ?? 'loading'} tenders',
        child: Material(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? const Color(0xFF1A5848)
                          : const Color(0xFF74857A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    count?.toString() ?? '—',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? const Color(0xFF1A5848)
                          : const Color(0xFF667D6F),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });
  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 30),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Color(0xFFE6EFE8),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: const Color(0xFF47725A)),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                height: 1.5,
                color: Color(0xFF718176),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
            if (secondaryLabel != null)
              TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
          ],
        ),
      );
}
