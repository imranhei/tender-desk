import 'dart:async';

// Keep this compatibility import for Flutter 3.24–3.50 projects.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'models.dart';
import 'nt_tender_repository.dart';
import 'published_filter.dart';
import 'published_picker.dart';
import 'sheets.dart';
import 'style.dart' show LoadingCenter;
import 'tender_card.dart';
import 'tender_repository.dart';
import 'websites.dart';

class TenderDashboard extends StatefulWidget {
  const TenderDashboard(
      {super.key,
      required this.repository,
      this.directory,
      this.initialWebsite = 'all'});
  final TenderRepository repository;
  final WebsiteDirectory? directory;
  final String initialWebsite;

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
  PublishedFilter _period = PublishedFilter.today;
  DateTime? _todayDay;
  DashboardSummary? _summary;
  List<Tender> _items = [];
  String _query = '';
  late String _website;
  int _page = 1;
  int _total = 0;
  int _listSequence = 0;
  int _summarySequence = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _listError;
  String? _pageError;
  String? _summaryError;
  Timer? _searchTimer;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository;
    _website = widget.initialWebsite;
    if (widget.directory != null) {
      _period = widget.directory!.period;
      _todayDay = widget.directory!.date;
    }
    widget.directory?.addListener(_directoryChanged);
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    unawaited(_refresh(refreshBadges: false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _listSequence++;
    _summarySequence++;
    _searchTimer?.cancel();
    _scroll.dispose();
    _search.dispose();
    widget.directory?.removeListener(_directoryChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh(refreshBadges: false));
    }
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 450 &&
        _pageError == null) {
      unawaited(_loadPage(reset: false));
    }
  }

  void _directoryChanged() {
    if (!mounted) return;
    final directory = widget.directory!;
    final day = directory.date;
    if (_period != directory.period ||
        (directory.period.isToday && !DateUtils.isSameDay(_todayDay, day))) {
      _period = directory.period;
      _todayDay = day;
      _resetList();
      return;
    }
    setState(() {});
  }

  Future<void> _refresh({bool refreshBadges = true}) async {
    _searchTimer?.cancel();
    await Future.wait([
      _loadPage(reset: true),
      _readSummary(),
      if (refreshBadges && widget.directory != null)
        widget.directory!.refresh(),
    ]);
  }

  Future<void> _loadPage({required bool reset}) async {
    if (!mounted) return;
    if (!reset && (_loading || _loadingMore || !_hasMore)) return;
    final sequence = reset ? ++_listSequence : _listSequence;
    final nextPage = reset ? 1 : _page + 1;
    final selectedTab = _tab;
    final query = _query;
    final website = _website;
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
      final repository = _repository;
      final result = repository is NtTenderRepository
          ? await repository.tenders(
              tab: selectedTab,
              query: query,
              website: website,
              page: nextPage,
            )
          : await repository.tenders(
              tab: selectedTab,
              query: query,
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
      if (result.hasMore) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && sequence == _listSequence) _onScroll();
        });
      }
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
      final repository = _repository;
      final result = repository is NtTenderRepository
          ? await repository.dashboardForWebsite(_website, query: _query)
          : await repository.dashboard();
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
    final pending = _searchTimer?.isActive == true;
    _searchTimer?.cancel();
    if (pending) unawaited(_readSummary());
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
    _summarySequence++;
    setState(() {
      _query = value.trim();
      _summary = null;
      _loading = true;
      _loadingMore = false;
      _items = [];
      _total = 0;
      _hasMore = false;
    });
    _searchTimer = Timer(const Duration(milliseconds: 350), _runSearch);
  }

  void _runSearch() {
    if (!mounted) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_refresh(refreshBadges: false));
  }

  void _changeWebsite(String value) {
    if (value == _website) return;
    _website = value;
    _resetList();
  }

  void _resetList() {
    _searchTimer?.cancel();
    setState(() {
      _page = 1;
      _items = [];
      _total = 0;
      _hasMore = false;
      _summary = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_loadPage(reset: true));
    unawaited(_readSummary());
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
        final exclude = (_tab == TenderTab.favorite && !updated.isFavorite);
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

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _filtered => _website != 'all';

  String _websiteLabel(String id) {
    final label = NtTenderRepository.websiteLabel(id);
    return label == id ? (widget.directory?.byId(id).name ?? id) : label;
  }

  List<String> get _websiteOptions {
    final ids = <String>{
      if (widget.directory != null)
        ...widget.directory!.entries.map((site) => site.id)
      else ...['nt_tenders', 'vendorpanel'],
      if (_filtered) _website,
    }.toList();
    ids.sort((a, b) => _websiteLabel(a)
        .toLowerCase()
        .compareTo(_websiteLabel(b).toLowerCase()));
    return ids;
  }

  void _selectFilter(Object value) {
    if (value is String) {
      _changeWebsite(value);
    } else if (value is PublishedChoice && widget.directory != null) {
      unawaited(PublishedPicker.choose(context, widget.directory!, value));
    }
  }

  bool opening = false;
  Future<void> _details(Tender tender) async {
    if (opening) return;
    final sequence = _listSequence;
    setState(() => opening = true);
    try {
      final details = await _repository.tender(tender.id);
      if (!mounted ||
          sequence != _listSequence ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      setState(() => opening = false);
      await showTenderDetails(context, details, _saveTender);
    } catch (e) {
      if (mounted) _snack(e.toString());
    } finally {
      if (mounted && opening) setState(() => opening = false);
    }
  }

  void _showInfo() {
    showAboutDialog(
      context: context,
      applicationName: 'Tender Mate',
      children: [
        const Text(
            'Tenders from all connected websites are retrieved from the TenderAI backend.'),
        const SizedBox(height: 12),
        const Text(
            'Favorites, assignments, company fit and distance are currently saved on this device. Closing Soon shows open tenders due within three days.'),
        if (_summaryError != null) ...[
          const SizedBox(height: 12),
          Text(_summaryError!),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _loading && _items.isEmpty;
    return Stack(fit: StackFit.expand, children: [
      Scaffold(
        appBar: AppBar(
          toolbarHeight: 60,
          titleSpacing: 8,
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF172D50),
          surfaceTintColor: Colors.transparent,
          elevation: 2,
          scrolledUnderElevation: 2,
          shadowColor: const Color(0x3325364D),
          shape: const Border(
            bottom: BorderSide(
              color: Color(0xFFE0E5EC),
              width: 1,
            ),
          ),
          title: const Text(
            'Tender Mate',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 21,
              letterSpacing: -0.5,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh tenders',
              onPressed: _loading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 22),
            ),
            IconButton(
              tooltip: 'About Tender Mate',
              onPressed: _showInfo,
              icon: const Icon(Icons.info_outline_rounded, size: 22),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                children: [
                  _buildTabs(),
                  _buildSearchBar(),
                  SizedBox(
                    height: 2,
                    child: _loading && _items.isNotEmpty
                        ? const LinearProgressIndicator(minHeight: 2)
                        : null,
                  ),
                  Expanded(
                    child: waiting
                        ? const SizedBox.expand()
                        : RefreshIndicator(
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
      if (waiting || opening)
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !opening,
            child: Material(
              color: opening ? const Color(0xDFFFFFFF) : Colors.transparent,
              child: SafeArea(
                  child: LoadingCenter(
                      opening ? 'Loading details…' : 'Loading tenders…')),
            ),
          ),
        ),
    ]);
  }

  Widget _buildTabs() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFFE8EDF5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: const [
              TenderTab.opening,
              TenderTab.favorite,
              TenderTab.closingSoon
            ]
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
      );

  Future<void> _showFilterPopup() async {
    final selected = await showDialog<Object>(
      context: context,
      builder: (dialogContext) {
        final dateChoice = _period.isToday
            ? PublishedChoice.today
            : _period.hasRange
                ? PublishedChoice.range
                : PublishedChoice.any;

        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          color: Color(0xFF172D50),
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Filter tenders',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.language_rounded,
                                      size: 18,
                                      color: Color(0xFF172D50),
                                    ),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Website',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _filterOption(
                                  'All websites',
                                  _website == 'all',
                                  () => Navigator.pop(
                                    dialogContext,
                                    'all',
                                  ),
                                ),
                                for (final id in _websiteOptions)
                                  _filterOption(
                                    _websiteLabel(id),
                                    _website == id,
                                    () => Navigator.pop(
                                      dialogContext,
                                      id,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (widget.directory != null) ...[
                            const SizedBox(width: 6),
                            const VerticalDivider(
                              width: 16,
                              thickness: 1,
                              color: Color(0xFFE3EAF2),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_outlined,
                                        size: 18,
                                        color: Color(0xFF172D50),
                                      ),
                                      SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Publication date',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  for (final choice in PublishedChoice.values)
                                    _filterOption(
                                      switch (choice) {
                                        PublishedChoice.today => 'Today',
                                        PublishedChoice.range =>
                                          'Custom date range',
                                        PublishedChoice.any => 'All dates',
                                      },
                                      dateChoice == choice,
                                      () => Navigator.pop(
                                        dialogContext,
                                        choice,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) return;

    _selectFilter(selected);
  }

  Widget _filterOption(
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: selected ? const Color(0xFFE8EDF5) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 7,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: selected
                          ? const Color(0xFF172D50)
                          : const Color(0xFF172D50),
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_rounded,
                    color: Color(0xFF172D50),
                    size: 17,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFDCE5F0)),
          ),
          child: Row(
            children: [
              const SizedBox(width: 13),
              const Icon(Icons.search_rounded,
                  size: 21, color: Color(0xFF62748A)),
              const SizedBox(width: 9),
              Expanded(
                child: Center(
                  child: TextField(
                    controller: _search,
                    onChanged: _changeSearch,
                    onSubmitted: (_) {
                      if (_searchTimer?.isActive == true) {
                        _searchTimer?.cancel();
                        _runSearch();
                      }
                    },
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    maxLength: 200,
                    textInputAction: TextInputAction.search,
                    textAlignVertical: TextAlignVertical.center,
                    maxLines: 1,
                    textAlign: TextAlign.start,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.2,
                    ),
                    decoration: const InputDecoration(
                      counterText: '',
                      isDense: true,
                      isCollapsed: true,
                      hintText: 'Search tenders...',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF78879A),
                        height: 1.2,
                      ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              if (_search.text.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _search.clear();
                    _changeSearch('');
                  },
                  icon: const Icon(Icons.close_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 38, height: 44),
                ),
              Container(width: 1, height: 23, color: const Color(0xFFE3EAF2)),
              IconButton(
                key: const ValueKey('source-filter'),
                tooltip: 'Filter by website and publication date',
                onPressed: _showFilterPopup,
                icon: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: !_filtered
                        ? Colors.transparent
                        : const Color(0xFFE8EDF5),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: !_filtered
                        ? const Color(0xFF526784)
                        : const Color(0xFF172D50),
                  ),
                ),
              ),
              const SizedBox(width: 3),
            ],
          ),
        ),
      );

  // This row is part of the scrolling list, not the fixed header.
  Widget _buildListMeta() => Padding(
        padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _loading && _items.isEmpty
                    ? 'Loading opportunities…'
                    : '$_total ${_total == 1 ? 'opportunity' : 'opportunities'}${!_filtered ? '' : ' · ${_websiteLabel(_website)}'}',
                style: const TextStyle(color: Color(0xFF62748A), fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_filtered)
              InkWell(
                onTap: () => _changeWebsite('all'),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Text('Clear filter', style: TextStyle(fontSize: 12)),
                ),
              )
            else
              Text(
                _tab == TenderTab.closingSoon
                    ? 'Next ${_summary?.closingSoonDays ?? 3} days'
                    : _tab == TenderTab.favorite
                        ? 'Saved on this device'
                        : 'Newest first',
                style: const TextStyle(color: Color(0xFF78879A), fontSize: 11),
              ),
          ],
        ),
      );

  Widget _buildList() {
    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          _buildListMeta(),
          if (_listError != null)
            _EmptyState(
              icon: Icons.info_outline,
              title: 'Couldn’t load tenders',
              message: _listError!,
              primaryLabel: 'Try again',
              onPrimary: _refresh,
            )
          else
            _EmptyState(
              icon: _query.isNotEmpty || _filtered
                  ? Icons.search_off_outlined
                  : _tab == TenderTab.favorite
                      ? Icons.star_outline_rounded
                      : _tab == TenderTab.closingSoon
                          ? Icons.event_available_outlined
                          : Icons.inbox_outlined,
              title: _query.isNotEmpty || _filtered
                  ? 'No matching opportunities'
                  : _tab == TenderTab.favorite
                      ? 'Your shortlist starts here'
                      : _tab == TenderTab.closingSoon
                          ? 'No deadlines coming up'
                          : 'Ready for new opportunities',
              message: _query.isNotEmpty || _filtered
                  ? 'Try another search or clear the website filter.'
                  : _tab == TenderTab.favorite
                      ? 'Add a tender to Favorite from Opening, then assign a person to follow it up.'
                      : _tab == TenderTab.closingSoon
                          ? 'No open tenders close in the next ${_summary?.closingSoonDays ?? 3} days.'
                          : 'No current tenders are available. Refresh to check for new opportunities.',
              primaryLabel: _query.isNotEmpty || _filtered
                  ? 'Clear filters'
                  : _tab == TenderTab.favorite
                      ? 'Browse Opening'
                      : 'Refresh tenders',
              onPrimary: _query.isNotEmpty || _filtered
                  ? () {
                      _search.clear();
                      setState(() {
                        _query = '';
                      });
                      if (_filtered) {
                        _changeWebsite('all');
                      } else {
                        _runSearch();
                      }
                    }
                  : _tab == TenderTab.favorite
                      ? () => _changeTab(TenderTab.opening)
                      : _refresh,
            ),
        ],
      );
    }
    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: _items.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildListMeta(),
              if (_listError != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1D9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Showing the last loaded list. $_listError',
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFF795B23)),
                  ),
                ),
            ],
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
              _items.length == 1
                  ? '1 tender shown'
                  : '${_items.length} tenders shown',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFF78879A)),
            ),
          );
        }
        final tender = _items[index - 1];
        return TenderCard(
          key: ValueKey(tender.id),
          tender: tender,
          favoriteTab: _tab == TenderTab.favorite,
          busy: _busyIds.contains(tender.id),
          onOpen: () => _details(tender),
          onEdit: () => showTenderEditor(context, tender, _saveTender),
          onFavorite: () => _favorite(tender),
        );
      },
    );
  }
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
          color: selected ? const Color(0xFF172D50) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: onTap,
            child: SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : const Color(0xFF526784),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFFFFD641)
                                : const Color(0xFFDCE4EF),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            count?.toString() ?? '—',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? const Color(0xFF172D50)
                                  : const Color(0xFF526784),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
  });
  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback? onPrimary;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 30),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Color(0xFFE8EDF5),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: const Color(0xFF172D50)),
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
                color: Color(0xFF62748A),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(onPressed: onPrimary, child: Text(primaryLabel)),
          ],
        ),
      );
}
