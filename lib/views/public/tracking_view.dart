import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/ticket_status.dart';
import '../../services/api_service.dart';
import '../../services/citizen_report_cache.dart';
import '../../services/tracking_filter_preferences.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_page_header.dart';
import 'widgets/tracking_widgets.dart';

class TrackingView extends StatefulWidget {
  const TrackingView({
    super.key,
    required this.apiService,
    this.initialTicketCode,
    this.isActive = true,
    this.onOpenReport,
  });

  final ApiService apiService;
  final String? initialTicketCode;
  final bool isActive;
  final VoidCallback? onOpenReport;

  @override
  State<TrackingView> createState() => _TrackingViewState();
}

String _reportCodeKey(String code) => code.trim().toUpperCase();

enum _ReportDateFilter { all, today, last7Days, last30Days, custom }

class _TrackingViewState extends State<TrackingView> {
  final _ticketController = TextEditingController();
  final _scrollController = ScrollController();
  final _filterPreferences = TrackingFilterPreferences();
  List<TicketStatus> _tickets = [];
  String? _selectedCode;
  String? _accountId;
  String? _selectedStatus;
  _ReportDateFilter _selectedDateFilter = _ReportDateFilter.all;
  DateTimeRange? _customDateRange;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isSearching = false;
  bool _isLoadingMore = false;
  bool _filtersInitialized = false;
  bool _isShowingCachedData = false;
  DateTime? _cacheSyncedAt;
  String? _error;
  String? _loadMoreError;
  int _currentPage = 1;
  int _lastPage = 1;
  int _requestId = 0;
  static const _perPage = 10;

  static const _reportStatuses = <(String, String)>[
    ('dikirim', 'Dikirim'),
    ('menunggu', 'Menunggu'),
    ('diproses', 'Diproses'),
    ('dijadwalkan', 'Dijadwalkan'),
    ('ditindaklanjuti', 'Ditindaklanjuti'),
    ('selesai', 'Selesai'),
    ('ditolak', 'Ditolak'),
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _selectedCode = _normalizedCode(widget.initialTicketCode);
    if (_selectedCode != null) _ticketController.text = _selectedCode!;
    if (widget.isActive) _initializeTracking();
  }

  @override
  void didUpdateWidget(covariant TrackingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldCode = _normalizedCode(oldWidget.initialTicketCode);
    final newCode = _normalizedCode(widget.initialTicketCode);
    if (newCode != null && newCode != oldCode) {
      _selectedCode = newCode;
      _ticketController.text = newCode;
      if (widget.isActive) _loadHistory(preferredCode: newCode);
      return;
    }
    if (widget.isActive && !oldWidget.isActive) {
      if (_filtersInitialized) {
        _refresh();
      } else {
        _initializeTracking();
      }
    }
  }

  String? _normalizedCode(String? code) {
    final normalized = code?.trim();
    return normalized == null || normalized.isEmpty
        ? null
        : normalized.toUpperCase();
  }

  Future<void> _initializeTracking() async {
    try {
      _accountId = await _filterPreferences.loadAccountId();
      if (_accountId != null) {
        final settings = await _filterPreferences.load(_accountId!);
        if (settings != null && mounted) {
          setState(() {
            _selectedStatus = settings.status;
            _selectedDateFilter = _dateFilterFromString(settings.dateFilter);
            final start = DateTime.tryParse(settings.startDate ?? '');
            final end = DateTime.tryParse(settings.endDate ?? '');
            if (start != null && end != null && !start.isAfter(end)) {
              _customDateRange = DateTimeRange(
                start: DateUtils.dateOnly(start),
                end: DateUtils.dateOnly(end),
              );
            }
          });
        }
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Preferensi filter tidak dapat dibaca: $error'),
          ),
        );
      }
    }
    _filtersInitialized = true;
    if (mounted && widget.isActive) {
      _loadHistory(preferredCode: _selectedCode);
    }
  }

  _ReportDateFilter _dateFilterFromString(String dateFilter) =>
      switch (dateFilter) {
        'today' => _ReportDateFilter.today,
        'last7Days' => _ReportDateFilter.last7Days,
        'last30Days' => _ReportDateFilter.last30Days,
        'custom' => _ReportDateFilter.custom,
        _ => _ReportDateFilter.all,
      };

  Future<void> _saveFilterPreferences() async {
    if (_accountId == null) return;
    final dateRange = _customDateRange;
    try {
      await _filterPreferences.save(
        _accountId!,
        status: _selectedStatus,
        dateFilter: _selectedDateFilter.name,
        startDate: dateRange == null ? null : _formatDate(dateRange.start),
        endDate: dateRange == null ? null : _formatDate(dateRange.end),
      );
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Preferensi filter tidak dapat disimpan: $error'),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    _ticketController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory({String? preferredCode}) async {
    final requestId = ++_requestId;
    setState(() {
      _isLoading = true;
      _isRefreshing = false;
      _isSearching = false;
      _isLoadingMore = false;
      _tickets = [];
      _currentPage = 1;
      _lastPage = 1;
      _error = null;
      _loadMoreError = null;
      _isShowingCachedData = false;
      _cacheSyncedAt = null;
    });

    try {
      final status = _selectedStatus;
      final dateRange = _selectedDateRange;
      TicketStatus? cachedPreferredDetail;
      if (dateRange != null && dateRange.start.isAfter(dateRange.end)) {
        throw const ApiException(
          'Tanggal mulai tidak boleh melebihi tanggal akhir.',
        );
      }

      CachedCitizenReportPage? cachedPage;
      try {
        cachedPage = await widget.apiService.getCachedCitizenReportsPage(
          accountId: _accountId,
          page: 1,
          perPage: _perPage,
          status: status,
          startDate: dateRange == null ? null : _formatDate(dateRange.start),
          endDate: dateRange == null ? null : _formatDate(dateRange.end),
        );
      } on Exception catch (error) {
        debugPrint('Cache riwayat warga tidak dapat dibaca: $error');
      }
      var hasCachedData = false;
      if (cachedPage != null && mounted && requestId == _requestId) {
        hasCachedData = true;
        setState(() {
          _tickets = cachedPage!.reports;
          _currentPage = cachedPage.currentPage;
          _lastPage = cachedPage.lastPage;
          _isShowingCachedData = true;
          _cacheSyncedAt = cachedPage.syncedAt;
        });
      }

      if (preferredCode != null) {
        try {
          final cachedDetail = await widget.apiService.getCachedTicketDetail(
            accountId: _accountId,
            code: preferredCode,
          );
          if (cachedDetail != null && mounted && requestId == _requestId) {
            hasCachedData = true;
            cachedPreferredDetail = cachedDetail.report;
            setState(() {
              _upsertTicket(cachedPreferredDetail!);
              _isShowingCachedData = true;
              _cacheSyncedAt = cachedDetail.syncedAt;
            });
          }
        } on Exception catch (error) {
          debugPrint('Detail laporan tersimpan tidak dapat dibaca: $error');
        }
      }

      final page = await widget.apiService.getCitizenReportsPage(
        page: 1,
        perPage: _perPage,
        status: status,
        startDate: dateRange == null ? null : _formatDate(dateRange.start),
        endDate: dateRange == null ? null : _formatDate(dateRange.end),
      );
      final reportsByCode = <String, TicketStatus>{
        for (final report in page.reports) _reportCodeKey(report.code): report,
      };
      if (preferredCode != null && cachedPreferredDetail != null) {
        reportsByCode[_reportCodeKey(preferredCode)] = cachedPreferredDetail;
      }
      if (preferredCode != null) {
        try {
          final ticket = await widget.apiService.getTicket(preferredCode);
          reportsByCode[_reportCodeKey(ticket.code)] = ticket;
        } on Exception catch (error) {
          if (!hasCachedData) rethrow;
          debugPrint('Detail laporan terbaru gagal dimuat: $error');
        }
      }
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _tickets = reportsByCode.values.toList(growable: false);
        _currentPage = page.currentPage;
        _lastPage = page.lastPage;
        _isShowingCachedData = false;
        _cacheSyncedAt = null;
        _error = null;
      });
      _scheduleLoadIfNearBottom();
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          if (_isExpiredSession(error)) {
            _tickets = [];
            _currentPage = 1;
            _lastPage = 1;
            _isShowingCachedData = false;
            _cacheSyncedAt = null;
          }
          _error = _loadErrorMessage(
            error,
            hasCachedData: !_isExpiredSession(error) && _isShowingCachedData,
          );
        });
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _isLoading = false);
      }
    }
  }

  DateTimeRange? get _selectedDateRange {
    final today = DateUtils.dateOnly(DateTime.now());
    return switch (_selectedDateFilter) {
      _ReportDateFilter.all => null,
      _ReportDateFilter.today => DateTimeRange(start: today, end: today),
      _ReportDateFilter.last7Days => DateTimeRange(
        start: today.subtract(const Duration(days: 6)),
        end: today,
      ),
      _ReportDateFilter.last30Days => DateTimeRange(
        start: today.subtract(const Duration(days: 29)),
        end: today,
      ),
      _ReportDateFilter.custom => _customDateRange,
    };
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _handleScroll() {
    if (_selectedCode != null ||
        !_scrollController.hasClients ||
        _scrollController.position.extentAfter > 300) {
      return;
    }
    _loadNextPage();
  }

  void _scheduleLoadIfNearBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _selectedCode == null &&
          _scrollController.hasClients &&
          _scrollController.position.extentAfter <= 300) {
        _loadNextPage();
      }
    });
  }

  Future<void> _loadNextPage() async {
    if (_isLoading ||
        _isLoadingMore ||
        _currentPage >= _lastPage ||
        _selectedCode != null) {
      return;
    }
    final requestId = _requestId;
    final nextPage = _currentPage + 1;
    final status = _selectedStatus;
    final dateRange = _selectedDateRange;
    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });
    try {
      final page = await widget.apiService.getCitizenReportsPage(
        page: nextPage,
        perPage: _perPage,
        status: status,
        startDate: dateRange == null ? null : _formatDate(dateRange.start),
        endDate: dateRange == null ? null : _formatDate(dateRange.end),
      );
      if (!mounted || requestId != _requestId) return;
      final knownCodes = _tickets
          .map((ticket) => _reportCodeKey(ticket.code))
          .toSet();
      setState(() {
        _tickets = [
          ..._tickets,
          for (final report in page.reports)
            if (knownCodes.add(_reportCodeKey(report.code))) report,
        ];
        _currentPage = page.currentPage;
        _lastPage = page.lastPage;
        _isShowingCachedData = false;
        _cacheSyncedAt = null;
      });
      _scheduleLoadIfNearBottom();
    } catch (error) {
      if (mounted && requestId == _requestId) {
        if (_isExpiredSession(error)) {
          setState(() {
            _tickets = [];
            _currentPage = 1;
            _lastPage = 1;
            _isShowingCachedData = false;
            _cacheSyncedAt = null;
            _error = _loadErrorMessage(error, hasCachedData: false);
          });
          return;
        }
        try {
          final dateRange = _selectedDateRange;
          final cachedPage = await widget.apiService
              .getCachedCitizenReportsPage(
                accountId: _accountId,
                page: nextPage,
                perPage: _perPage,
                status: status,
                startDate: dateRange == null
                    ? null
                    : _formatDate(dateRange.start),
                endDate: dateRange == null ? null : _formatDate(dateRange.end),
              );
          if (cachedPage != null && mounted && requestId == _requestId) {
            final knownCodes = _tickets
                .map((ticket) => _reportCodeKey(ticket.code))
                .toSet();
            setState(() {
              _tickets = [
                ..._tickets,
                for (final report in cachedPage.reports)
                  if (knownCodes.add(_reportCodeKey(report.code))) report,
              ];
              _currentPage = cachedPage.currentPage;
              _lastPage = cachedPage.lastPage;
              _isShowingCachedData = true;
              _cacheSyncedAt = cachedPage.syncedAt;
              _loadMoreError = null;
            });
            _scheduleLoadIfNearBottom();
          } else if (mounted && requestId == _requestId) {
            setState(() => _loadMoreError = error.toString());
          }
        } on Exception catch (cacheError) {
          debugPrint('Cache halaman berikutnya gagal dibaca: $cacheError');
          if (mounted && requestId == _requestId) {
            setState(() => _loadMoreError = error.toString());
          }
        }
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _selectDateFilter(_ReportDateFilter filter) async {
    if (filter != _ReportDateFilter.custom) {
      setState(() => _selectedDateFilter = filter);
      await _saveFilterPreferences();
      await _loadHistory();
      return;
    }

    final today = DateUtils.dateOnly(DateTime.now());
    final initial =
        _customDateRange ??
        DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: initial,
      helpText: 'Pilih rentang tanggal laporan',
      saveText: 'Terapkan',
      cancelText: 'Batal',
    );
    if (range == null || !mounted) return;
    final start = DateUtils.dateOnly(range.start);
    final end = DateUtils.dateOnly(range.end);
    if (start.isAfter(end)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tanggal mulai tidak boleh melebihi tanggal akhir.'),
        ),
      );
      return;
    }
    setState(() {
      _customDateRange = DateTimeRange(start: start, end: end);
      _selectedDateFilter = _ReportDateFilter.custom;
    });
    await _saveFilterPreferences();
    await _loadHistory();
  }

  Future<void> _resetFilters() async {
    setState(() {
      _selectedStatus = null;
      _selectedDateFilter = _ReportDateFilter.all;
      _customDateRange = null;
    });
    await _saveFilterPreferences();
    await _loadHistory();
  }

  String _loadErrorMessage(Object error, {required bool hasCachedData}) {
    if (!hasCachedData) {
      return 'Gagal memuat data dari server. Periksa koneksi Wi-Fi Anda.';
    }
    final detail = error is ApiException ? error.message : error.toString();
    return 'Sebagian status belum dapat diperbarui: $detail';
  }

  bool _isExpiredSession(Object error) =>
      error is ApiException &&
      (error.statusCode == 401 || error.statusCode == 419);

  Future<void> _searchTicket() async {
    if (_isSearching) return;
    final code = _normalizedCode(_ticketController.text);
    if (code == null) {
      setState(() => _error = 'Masukkan kode tiket laporan.');
      return;
    }

    final requestId = ++_requestId;
    setState(() {
      _error = null;
      _selectedCode = code;
      _ticketController.text = code;
      _isLoading = _ticketForCode(code) == null;
      _isRefreshing = false;
      _isSearching = true;
    });

    try {
      CachedCitizenReportDetail? cachedDetail;
      try {
        cachedDetail = await widget.apiService.getCachedTicketDetail(
          accountId: _accountId,
          code: code,
        );
      } on Exception catch (error) {
        debugPrint('Cache detail laporan tidak dapat dibaca: $error');
      }
      final cached = cachedDetail;
      if (cached != null && mounted && requestId == _requestId) {
        setState(() {
          _upsertTicket(cached.report);
          _isLoading = false;
          _isShowingCachedData = true;
          _cacheSyncedAt = cached.syncedAt;
        });
      }
      final ticket = await widget.apiService.getTicket(code);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _upsertTicket(ticket);
        _isShowingCachedData = false;
        _cacheSyncedAt = null;
      });
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          if (_isExpiredSession(error)) {
            _tickets = [];
            _isShowingCachedData = false;
            _cacheSyncedAt = null;
          }
          _error = _loadErrorMessage(
            error,
            hasCachedData:
                !_isExpiredSession(error) && _ticketForCode(code) != null,
          );
        });
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          _isLoading = false;
          _isSearching = false;
        });
      }
    }
  }

  void _upsertTicket(TicketStatus ticket) {
    _tickets = [
      ticket,
      ..._tickets.where(
        (savedTicket) =>
            _reportCodeKey(savedTicket.code) != _reportCodeKey(ticket.code),
      ),
    ];
  }

  Future<void> _openTicket(String code) async {
    final requestId = ++_requestId;
    setState(() {
      _selectedCode = code;
      _ticketController.text = code;
      _isLoading = _ticketForCode(code) == null;
      _isRefreshing = true;
      _error = null;
    });
    try {
      CachedCitizenReportDetail? cachedDetail;
      try {
        cachedDetail = await widget.apiService.getCachedTicketDetail(
          accountId: _accountId,
          code: code,
        );
      } on Exception catch (error) {
        debugPrint('Cache detail laporan tidak dapat dibaca: $error');
      }
      final cached = cachedDetail;
      if (cached != null && mounted && requestId == _requestId) {
        setState(() {
          _upsertTicket(cached.report);
          _isLoading = false;
          _isShowingCachedData = true;
          _cacheSyncedAt = cached.syncedAt;
        });
      }
      final ticket = await widget.apiService.getTicket(code);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _upsertTicket(ticket);
        _isShowingCachedData = false;
        _cacheSyncedAt = null;
      });
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          if (_isExpiredSession(error)) {
            _tickets = [];
            _isShowingCachedData = false;
            _cacheSyncedAt = null;
          }
          _error = _loadErrorMessage(
            error,
            hasCachedData:
                !_isExpiredSession(error) && _ticketForCode(code) != null,
          );
        });
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (_selectedCode == null) {
      await _loadHistory();
      return;
    }

    final code = _selectedCode!;
    final requestId = ++_requestId;
    setState(() {
      _isLoading = _ticketForCode(code) == null;
      _isRefreshing = true;
      _isSearching = false;
      _error = null;
    });
    try {
      CachedCitizenReportDetail? cachedDetail;
      try {
        cachedDetail = await widget.apiService.getCachedTicketDetail(
          accountId: _accountId,
          code: code,
        );
      } on Exception catch (error) {
        debugPrint('Cache detail laporan tidak dapat dibaca: $error');
      }
      final cached = cachedDetail;
      if (cached != null && mounted && requestId == _requestId) {
        setState(() {
          _upsertTicket(cached.report);
          _isShowingCachedData = true;
          _cacheSyncedAt = cached.syncedAt;
        });
      }
      final ticket = await widget.apiService.getTicket(code);
      if (mounted && requestId == _requestId) {
        setState(() {
          _upsertTicket(ticket);
          _isShowingCachedData = false;
          _cacheSyncedAt = null;
        });
      }
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          if (_isExpiredSession(error)) {
            _tickets = [];
            _isShowingCachedData = false;
            _cacheSyncedAt = null;
          }
          _error = _loadErrorMessage(
            error,
            hasCachedData:
                !_isExpiredSession(error) && _ticketForCode(code) != null,
          );
        });
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedTicket = _selectedCode == null
        ? null
        : _ticketForCode(_selectedCode!);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: selectedTicket != null || _selectedCode != null
                ? _buildTicketDetail(selectedTicket)
                : _buildHistory(),
          ),
        ),
      ),
    );
  }

  TicketStatus? _ticketForCode(String code) {
    for (final ticket in _tickets) {
      if (_reportCodeKey(ticket.code) == _reportCodeKey(code)) return ticket;
    }
    return null;
  }

  Widget _buildHistory() {
    final horizontalPadding = MediaQuery.sizeOf(context).width < 380
        ? 12.0
        : 18.0;
    final header = <Widget>[
      AppPageHeader(
        key: const Key('tracking_history_header'),
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.viewPaddingOf(context).top + 4,
          20,
          30,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 26),
            const SizedBox(height: 14),
            Text(
              'Lacak laporan',
              style: TextStyle(
                fontFamily: AppTheme.headlineFontFamily,
                color: Colors.white,
                fontSize: 26,
                height: 1.25,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pantau perkembangan laporan sanitasi Anda.',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
      if (_isRefreshing)
        const LinearProgressIndicator(
          key: Key('tracking_refresh_indicator'),
          minHeight: 2,
          color: AppColors.primary,
        ),
      if (_isLoading && _tickets.isNotEmpty)
        const LinearProgressIndicator(
          key: Key('tracking_cache_refresh_indicator'),
          minHeight: 2,
          color: AppColors.primary,
        ),
      if (_isShowingCachedData) _cachedDataNotice(),
      Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          18,
          horizontalPadding,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchBar(),
            if (_error != null && _tickets.isNotEmpty) ...[
              const SizedBox(height: 14),
              TrackingMessagePanel(
                icon: Icons.info_outline,
                message: _error!,
                color: AppColors.primary,
                onRetry: _loadHistory,
              ),
            ],
            const SizedBox(height: 20),
            _buildHistoryFilters(),
            const SizedBox(height: 14),
          ],
        ),
      ),
    ];
    final emptyState = _error != null && _tickets.isEmpty
        ? TrackingNetworkError(onRetry: _loadHistory)
        : _isLoading
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        : EmptyTrackingState(
            hasHistory: _tickets.isNotEmpty,
            onOpenReport: widget.onOpenReport,
          );
    final hasFooter =
        _tickets.isNotEmpty &&
        (_currentPage < _lastPage || _isLoadingMore || _loadMoreError != null);
    final contentCount = _tickets.isEmpty
        ? 1
        : _tickets.length + (hasFooter ? 1 : 0);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.only(
          bottom: 120 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        itemCount: header.length + contentCount,
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          if (_tickets.isEmpty) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: emptyState,
            );
          }
          final itemIndex = index - header.length;
          if (itemIndex == _tickets.length) {
            if (_loadMoreError != null) {
              return Center(
                child: TextButton.icon(
                  key: const Key('tracking_load_more_retry'),
                  onPressed: _loadNextPage,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Gagal memuat. Coba lagi'),
                ),
              );
            }
            if (_isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: CircularProgressIndicator(
                    key: Key('tracking_load_more_indicator'),
                    color: AppColors.primary,
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }
          final ticket = _tickets[itemIndex];
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: OrderHistoryCard(
              ticket: ticket,
              onTap: () => _openTicket(ticket.code),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHistoryFilters() {
    final dateRange = _selectedDateRange;
    final hasActiveFilters =
        _selectedStatus != null || _selectedDateFilter != _ReportDateFilter.all;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButton<String>(
                  key: const Key('tracking_status_filter'),
                  value: _selectedStatus ?? '',
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  icon: const Icon(Icons.expand_more_rounded),
                  style: const TextStyle(color: AppColors.ink, fontSize: 13),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Semua status'),
                    ),
                    for (final (value, label) in _reportStatuses)
                      DropdownMenuItem(value: value, child: Text(label)),
                  ],
                  onChanged: (value) async {
                    setState(
                      () => _selectedStatus = value == null || value.isEmpty
                          ? null
                          : value,
                    );
                    await _saveFilterPreferences();
                    await _loadHistory();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<String>(
                  key: const Key('tracking_date_filter'),
                  value: _selectedDateFilter.name,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  icon: const Icon(Icons.expand_more_rounded),
                  style: const TextStyle(color: AppColors.ink, fontSize: 13),
                  items: [
                    for (final filter in _ReportDateFilter.values)
                      DropdownMenuItem(
                        value: filter.name,
                        child: Text(
                          _dateFilterLabel(filter, dateRange),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _selectDateFilter(
                      _ReportDateFilter.values.firstWhere(
                        (filter) => filter.name == value,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          if (hasActiveFilters)
            Row(
              children: [
                const Icon(
                  Icons.filter_alt_rounded,
                  color: AppColors.primary,
                  size: 16,
                ),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text(
                    'Filter aktif',
                    style: TextStyle(color: AppColors.primary, fontSize: 12),
                  ),
                ),
                TextButton(
                  key: const Key('tracking_reset_filters'),
                  onPressed: _resetFilters,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppColors.primary,
                  ),
                  child: const Text('Reset filter'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _dateFilterLabel(_ReportDateFilter filter, DateTimeRange? dateRange) {
    return switch (filter) {
      _ReportDateFilter.all => 'Semua tanggal',
      _ReportDateFilter.today => 'Hari ini',
      _ReportDateFilter.last7Days => '7 hari terakhir',
      _ReportDateFilter.last30Days => '30 hari terakhir',
      _ReportDateFilter.custom when dateRange != null =>
        '${_formatShortDate(dateRange.start)} - '
            '${_formatShortDate(dateRange.end)}',
      _ReportDateFilter.custom => 'Rentang khusus',
    };
  }

  String _formatShortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';

  Widget _cachedDataNotice() {
    final syncedAt = _cacheSyncedAt;
    final timestamp = syncedAt == null
        ? ''
        : ' • ${_formatShortDate(syncedAt)} '
              '${syncedAt.hour.toString().padLeft(2, '0')}:'
              '${syncedAt.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Container(
        key: const Key('tracking_cached_data_notice'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.storage_rounded,
              size: 16,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Data tersimpan di perangkat, mungkin belum terbaru$timestamp',
                style: const TextStyle(color: AppColors.primary, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketDetail(TicketStatus? ticket) {
    final horizontalPadding = MediaQuery.sizeOf(context).width < 380
        ? 12.0
        : 18.0;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.only(
          bottom: 120 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          AppPageHeader(
            key: const Key('tracking_detail_header'),
            padding: EdgeInsets.fromLTRB(
              10,
              MediaQuery.viewPaddingOf(context).top + 4,
              10,
              26,
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Kembali ke riwayat',
                  onPressed: () => setState(() {
                    _selectedCode = null;
                    _error = null;
                  }),
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status Laporan',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      if (_selectedCode != null)
                        Text(
                          _selectedCode!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Perbarui status',
                  onPressed: _isLoading ? null : _refresh,
                  icon: const Icon(Icons.refresh, color: Colors.white),
                ),
              ],
            ),
          ),
          if (_isRefreshing)
            const LinearProgressIndicator(
              key: Key('tracking_refresh_indicator'),
              minHeight: 2,
              color: AppColors.primary,
            ),
          if (_isShowingCachedData) _cachedDataNotice(),
          Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              12,
              horizontalPadding,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ticket != null) ...[
                  TicketDetails(ticket: ticket),
                ] else if (_isLoading) ...[
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  TrackingMessagePanel(
                    icon: Icons.info_outline,
                    message: _error!,
                    color: AppColors.primary,
                    onRetry: _refresh,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _ticketController,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _searchTicket(),
        decoration: InputDecoration(
          hintText: 'Cari kode tiket lain (TK-...)',
          hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
          prefixIcon: const Icon(
            Icons.confirmation_number_outlined,
            color: AppColors.primary,
          ),
          suffixIcon: IconButton(
            tooltip: 'Cari tiket',
            onPressed: _isSearching ? null : _searchTicket,
            icon: _isSearching
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(Icons.search, color: AppColors.primary),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
    );
  }
}
