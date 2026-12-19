import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../l10n/l10n_ext.dart';
import '../models/store.dart';
import '../router/routes.dart';
import '../services/api_client.dart';
import '../state/auth_state.dart';
import '../theme/brand.dart';
import '../utils/chart_ticks.dart';
import '../utils/locale_format.dart';
import '../utils/number_format.dart';
import '../widgets/adaptive_shell.dart';
import '../widgets/admin_sidebar.dart';
import '../widgets/dashboard_cards.dart';
import '../widgets/home_sections.dart';
import '../widgets/retailorbit_filter_controls.dart';

/// `getReportStores` returns only `{id, name}`, so the display name is resolved
/// through [storesById], built from the stores admin list.
String branchLabel(Map<String, dynamic> s, Map<int, Store> storesById, String language) {
  final id = (s['id'] as num?)?.toInt();
  return nameFor(storesById[id]?.displayName, language) ?? s['name']?.toString() ?? '';
}

/// Home, "today in the store": the key figures, the day by hour, the terminals,
/// the shifts and what needs doing; longer-range sales below.
/// Where "Open POS" goes; the button is hidden when the build does not say.
const _posUrl = String.fromEnvironment('POS_URL');

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> _kpis = {};
  List<Map<String, dynamic>> _series = [];
  List<Map<String, dynamic>> _recent = [];
  List<Map<String, dynamic>> _stores = [];
  Map<int, Store> _storesById = {};
  int? _storeId;
  String _period = '1m';

  // Optional parts: null means not allowed or not available, so not shown.
  List<Map<String, dynamic>>? _topProducts;
  Map<String, dynamic>? _deviceStatus;
  Map<String, dynamic>? _terminalSales;
  List<Map<String, dynamic>>? _latePurchaseOrders;
  Map<String, dynamic>? _stockAlerts;
  bool _checkFailed = false;
  List<Map<String, dynamic>>? _hourly;
  Map<String, dynamic>? _profit;
  List<Map<String, dynamic>>? _treasury;
  Map<String, dynamic>? _receivables;
  List<Map<String, dynamic>>? _shifts;
  int? _openShifts;
  List<Map<String, dynamic>>? _batches;
  List<Map<String, dynamic>>? _lowStock;

  bool _loading = true;
  String? _error;
  DateTime _updatedAt = DateTime.now();

  /// Bumped on every reload so a slow answer for an old branch is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() { _loading = true; _error = null; });
    final auth = context.read<AuthState>();
    final token = auth.token;
    if (token == null) { _logout(); return; }
    final api = ApiClient();
    try {
      final results = await Future.wait([
        api.getDashboardKpis(token, storeId: _storeId),
        api.getDashboardSeries(token, 'revenue', _period, storeId: _storeId),
        api.getRecentOrders(token, storeId: _storeId),
        if (_stores.isEmpty) api.getReportStores(token),
        if (_stores.isEmpty) api.getStoresForPicker(token),
      ]);
      if (!mounted || generation != _generation) return;
      setState(() {
        _kpis = results[0] as Map<String, dynamic>;
        _series = (results[1] as List).cast<Map<String, dynamic>>();
        _recent = (results[2] as List).cast<Map<String, dynamic>>();
        if (results.length > 3) {
          _stores = (results[3] as List).cast<Map<String, dynamic>>();
          _storesById = {for (final s in (results[4] as List<Store>)) s.id: s};
        }
        _updatedAt = DateTime.now();
        _loading = false;
      });
      _loadExtras(token, auth, generation);
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return;
      if (e.statusCode == 401) { _logout(); return; }
      setState(() { _error = e.message; _loading = false; });
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() { _error = e.toString(); _loading = false; });
      }
    }
  }

  /// Parts that must never block the page.
  Future<void> _loadExtras(String token, AuthState auth, int generation) async {
    final api = ApiClient();
    var failed = false;
    Future<T?> quiet<T>(bool wanted, Future<T> Function() call, {bool isCheck = false}) async {
      if (!wanted) return null;
      try {
        return await call();
      } catch (_) {
        if (isCheck) failed = true;
        return null;
      }
    }

    final now = DateTime.now();
    final canDevices = auth.hasPermission('MANAGE_DEVICES');
    // The company's date, which may not be this browser's.
    final today = '${_kpis['today'] ?? DateFormat('yyyy-MM-dd', 'en').format(now)}';
    final store = _storeId == null ? <String, String>{} : {'storeId': '$_storeId'};
    final accounting =
        auth.hasPermission('VIEW_ACCOUNTING') || auth.hasPermission('MANAGE_ACCOUNTING');
    final canShifts = auth.hasPermission('VIEW_SHIFTS') || auth.hasPermission('MANAGE_SHIFTS');
    final canStock = auth.canViewInventoryReports || auth.hasPermission('VIEW_INVENTORY');
    final results = await Future.wait<Object?>([
      // The chart report has no branch filter, so it only fits "all branches".
      quiet(
          auth.canViewReports && _storeId == null,
          () => api.getChartData(
              token: token,
              endpoint: 'revenue-by-products',
              from: DateTime(now.year, now.month),
              to: now)),
      quiet(canDevices, () => api.getDeviceStatus(token), isCheck: true),
      // Newer servers only; without it the sales columns are left out.
      quiet(canDevices && auth.canViewReports,
          () => api.getTerminalSales(token, storeId: _storeId)),
      quiet(auth.hasPermission('VIEW_PURCHASING'), () => _lateOrders(api, token), isCheck: true),
      // Newer servers only; without it the stock alerts are left out.
      quiet(canStock, () => api.getInventoryAlerts(token)),
      quiet(auth.canViewReports, () => api.getDashboardHourly(token, storeId: _storeId)),
      quiet(accounting,
          () => api.getProfitLoss(token, {'from': today, 'to': today, ...store})),
      quiet(accounting, () => api.getTreasuryAccounts(token)),
      quiet(auth.hasPermission('VIEW_CUSTOMERS') || auth.hasPermission('MANAGE_CUSTOMERS'),
          () => api.getReceivables(token)),
      quiet(canShifts,
          () => api.getShifts(token, storeId: _storeId, status: 'OPEN', size: 20)),
      quiet(canShifts,
          () => api.getShifts(token, storeId: _storeId, from: today, size: 20)),
      quiet(canStock, () => api.getStockBatches(token, {'status': 'ALL', 'size': '20'}),
          isCheck: true),
      quiet(canStock, () => api.getLowStock(token), isCheck: true),
    ]);
    if (!mounted || generation != _generation) return;
    setState(() {
      _topProducts = results[0] as List<Map<String, dynamic>>?;
      _deviceStatus = results[1] as Map<String, dynamic>?;
      _terminalSales = results[2] as Map<String, dynamic>?;
      _latePurchaseOrders = results[3] as List<Map<String, dynamic>>?;
      _stockAlerts = results[4] as Map<String, dynamic>?;
      _hourly = results[5] as List<Map<String, dynamic>>?;
      _profit = results[6] as Map<String, dynamic>?;
      _treasury = results[7] as List<Map<String, dynamic>>?;
      _receivables = results[8] as Map<String, dynamic>?;
      final open = results[9] as Map<String, dynamic>?;
      final todays = results[10] as Map<String, dynamic>?;
      _openShifts = (open?['totalCount'] as num?)?.toInt();
      // Open ones first (a shift may be from yesterday), then the rest of today.
      final openItems = (open?['items'] as List? ?? []).cast<Map<String, dynamic>>();
      final ids = {for (final x in openItems) x['id']};
      _shifts = open == null && todays == null
          ? null
          : [
              ...openItems,
              for (final x in (todays?['items'] as List? ?? []).cast<Map<String, dynamic>>())
                if (!ids.contains(x['id'])) x,
            ];
      _batches = ((results[11] as Map<String, dynamic>?)?['items'] as List?)
          ?.cast<Map<String, dynamic>>();
      _lowStock = results[12] as List<Map<String, dynamic>>?;
      _checkFailed = failed;
    });
  }

  /// Ordered or part-received purchase orders whose expected day has passed.
  Future<List<Map<String, dynamic>>> _lateOrders(ApiClient api, String token) async {
    final today = DateFormat('yyyy-MM-dd', 'en').format(DateTime.now());
    final pages = await Future.wait([
      api.getPurchaseOrders(token, status: 'ORDERED', size: 100),
      api.getPurchaseOrders(token, status: 'PARTIALLY_RECEIVED', size: 100),
    ]);
    return [
      for (final page in pages)
        for (final o in (page['items'] as List? ?? []).cast<Map<String, dynamic>>())
          if (o['expectedDate'] != null && o['expectedDate'].toString().compareTo(today) < 0) o,
    ];
  }

  Future<void> _changePeriod(String period) async {
    setState(() => _period = period);
    final token = context.read<AuthState>().token;
    if (token == null) return;
    try {
      final s = await ApiClient().getDashboardSeries(token, 'revenue', period, storeId: _storeId);
      if (mounted && period == _period) setState(() => _series = s);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) { _logout(); return; }
      setState(() => _error = e.message);
    }
  }

  void _logout() {
    context.read<AuthState>().logout();
    Navigator.of(context).pushReplacementNamed(Routes.login);
  }

  /// The selected branch's currency, or the one all branches share; blank when
  /// branches use different currencies, so no wrong code is printed.
  String get _currency {
    if (_storeId != null) return _storesById[_storeId]?.currency ?? '';
    final all = {for (final s in _storesById.values) if (s.currency != null) s.currency!};
    if (all.length == 1) return all.first;
    return all.isEmpty && _recent.isNotEmpty ? '${_recent.first['currency'] ?? ''}' : '';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < kNarrowWidth;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AdminSidebar(currentRoute: Routes.dashboard),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!, style: TextStyle(color: scheme.error)),
                          const SizedBox(height: 16),
                          FilledButton(onPressed: _load, child: Text(context.l.retry)),
                        ]),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: narrow
                              ? const EdgeInsets.all(16)
                              : const EdgeInsetsDirectional.fromSTEB(8, 20, 36, 24),
                          child: _sheet(context),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _sheet(BuildContext context) {
    final l = context.l;
    final colors = RetailOrbitColors.of(context);
    final currency = _currency;
    final language = languageOf(context);
    final fleet = fleetRows(_deviceStatus, _terminalSales, _storeId, _storesById, language);
    final actions = _actions(context, fleet);
    final top = _topProducts;
    final hourly = _hourly;
    final shifts = _shifts;

    Widget pair(int startFlex, Widget? start, int endFlex, Widget? end) {
      if (start == null || end == null) return start ?? end!;
      return LayoutBuilder(builder: (_, box) {
        if (box.maxWidth < 900) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [start, const SizedBox(height: 16), end]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: startFlex, child: start),
          const SizedBox(width: 16),
          Expanded(flex: endFlex, child: end),
        ]);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(l.homeTitle,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              Text(isolate(shortDateTime(_updatedAt, language)),
                  style: TextStyle(fontSize: 13, color: colors.ink3)),
            ]),
            Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  RetailOrbitFilterDropdown<int?>(
                    value: _storeId,
                    hint: l.allBranches,
                    items: [
                      DropdownMenuItem(value: null, child: Text(l.allBranches)),
                      for (final s in _stores)
                        DropdownMenuItem(
                            value: (s['id'] as num).toInt(),
                            child: Text(branchLabel(s, _storesById, language))),
                    ],
                    onChanged: (id) {
                      setState(() => _storeId = id);
                      _load();
                    },
                  ),
                  OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_outlined, size: 18),
                      label: Text(l.refresh)),
                  if (_posUrl.isNotEmpty)
                    FilledButton.icon(
                        onPressed: () => html.window.open(_posUrl, '_blank'),
                        icon: const Icon(Icons.point_of_sale_outlined, size: 18),
                        label: Text(l.homeOpenPos)),
                ]),
          ],
        ),
        const SizedBox(height: 18),
        KpiRow(_cards(context)),
        if (hourly != null || fleet != null) ...[
          const SizedBox(height: 16),
          pair(2, hourly == null ? null : HourlySalesCard(rows: hourly, currency: currency), 1,
              fleet == null ? null : OrbitCard(rows: fleet)),
        ],
        const SizedBox(height: 16),
        pair(
            1,
            shifts == null ? null : ShiftsCard(shifts: shifts, currency: currency),
            1,
            ActionsCard(items: actions.$1, more: actions.$2, checkFailed: _checkFailed)),
        const SizedBox(height: 16),
        pair(
          19,
          HomeCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: PeriodSwitch(selected: _period, onChanged: _changePeriod)),
              const SizedBox(height: 8),
              RevenueSection(series: _series, currency: currency),
            ]),
          ),
          10,
          top == null || top.isEmpty
              ? null
              : HomeCard(child: TopProductsSection(products: top, currency: currency)),
        ),
        if (context.read<AuthState>().hasPermission('VIEW_ALL_ORDERS')) ...[
          const SizedBox(height: 16),
          HomeCard(
            child: RecentOrdersSection(
                orders: _recent.take(5).toList(),
                onExport: () => _export(_recent.take(5).toList())),
          ),
        ],
      ],
    );
  }

  /// Sales, then whichever of profit, cash and debts this user may see.
  List<Kpi> _cards(BuildContext context) {
    final l = context.l;
    final currency = _currency;
    final language = languageOf(context);
    final unit = currencyLabel(currency, language);
    final orders = (_kpis['todayOrders'] as num?)?.toInt() ?? 0;
    final sales = (_kpis['todayRevenue'] as num?)?.toDouble() ?? 0;
    final refunds = (_kpis['todayRefunds'] as num?)?.toDouble() ?? 0;
    final change = (_kpis['todayRevenuePct'] as num?)?.toDouble();
    final figures = _profit?['current'] as Map<String, dynamic>?;
    final treasury = _treasury;
    final receivables = _receivables;
    double number(Object? v) => (v as num?)?.toDouble() ?? 0;
    return [
      Kpi(l.homeSalesCard, Icons.receipt_long_outlined, fmtMoney(sales),
          unit: unit,
          badge: change == null || sales == 0
              ? null
              : isolateLtr('${change >= 0 ? '+' : ''}${fmtAvg(change)}%'),
          badgeGood: (change ?? 0) >= 0,
          detail: refunds > 0
              ? l.homeOrdersRefunds(fmtCount(orders), fmtMoney(refunds))
              : '${l.homeOrdersCount(fmtCount(orders))} · '
                  '${l.homeAverage(fmtMoney(orders > 0 ? sales / orders : 0))}'),
      if (figures != null)
        Kpi(l.homeGrossProfit, Icons.trending_up, fmtMoney(figures['grossProfit']),
            unit: unit,
            // Sales with no cost on record would flatter the margin, so say so.
            badge: number(figures['netSales']) <= 0 || number(figures['uncostedSales']) > 0
                ? null
                : isolateLtr(
                    '${fmtAvg(number(figures['grossProfit']) / number(figures['netSales']) * 100)}%'),
            detail: number(figures['uncostedSales']) > 0
                ? l.homeUncosted(fmtMoney(figures['uncostedSales']))
                : l.homeBeforeExpenses),
      if (treasury != null)
        Kpi(
            l.homeTreasuryCash,
            Icons.account_balance_wallet_outlined,
            fmtMoney(treasury
                .where((a) => a['kind'] == 'CASH' && a['active'] != false)
                .fold<double>(0, (sum, a) => sum + number(a['balance']))),
            unit: unit,
            detail: _openShifts == null ? '' : l.homeOpenShifts(_openShifts!)),
      if (receivables != null)
        Kpi(l.homeDebts, Icons.people_outline, fmtMoney(receivables['totalOwed']),
            unit: unit,
            detail: l.homeDebtors((receivables['customers'] as List? ?? [])
                .where((c) => number((c as Map)['owed']) > 0)
                .length),
            link: Routes.receivables),
    ];
  }

  /// The rows of "needs attention", and how many more there are.
  (List<AttentionItem>, int) _actions(BuildContext context, List<FleetRow>? fleet) {
    final l = context.l;
    final colors = RetailOrbitColors.of(context);
    final language = languageOf(context);
    String name(Map<String, dynamic> m) {
      final preferred = '${m[language == 'ar' ? 'nameAr' : 'nameEn'] ?? ''}';
      return preferred.isNotEmpty && preferred != 'null'
          ? preferred
          : '${m['nameEn'] ?? m['nameAr'] ?? m['barcode'] ?? ''}';
    }

    final stock = [
      // The report lists the nearest expiry first.
      for (final b in _batches ?? const <Map<String, dynamic>>[])
        if (b['state'] == 'EXPIRED')
          AttentionItem(colors.bad, name(b), l.homeExpired, l.open, Routes.inventoryBatches)
        else if (b['state'] == 'EXPIRING')
          AttentionItem(Brand.saffron, name(b),
              l.homeExpiresIn((b['daysLeft'] as num).toInt()), l.homeMakeOffer, Routes.offers),
      for (final p in _lowStock ?? const <Map<String, dynamic>>[])
        AttentionItem(Brand.saffron, name(p), l.homeLeft('${p['quantity']}'), l.homeOrder,
            Routes.purchaseOrders),
    ];
    final all = [...attentionItems(context, fleet, _latePurchaseOrders), ...stock];
    // Counts from the alerts report, which covers more than the rows fetched.
    final alerts = _stockAlerts;
    var total = all.length;
    if (alerts != null) {
      final counted = ((alerts['expired'] as num?) ?? 0) +
          ((alerts['expiringSoon'] as num?) ?? 0) +
          ((alerts['lowStock'] as num?) ?? 0);
      total = all.length - stock.length + math.max(stock.length, counted.toInt());
    }
    final shown = all.take(6).toList();
    return (shown, total - shown.length);
  }

  void _export(List<Map<String, dynamic>> orders) {
    final lines = [
      '#,Branch,Date,Total,Currency,Status',
      for (final o in orders)
        [
          orderNumber(o),
          '"${orderBranch(o, 'en')}"',
          '"${orderDate(o, 'en')}"',
          o['total'] ?? 0,
          o['currency'] ?? '',
          o['status'] ?? '',
        ].join(','),
    ];
    final blob = html.Blob([utf8.encode(lines.join('\n'))], 'text/csv;charset=utf-8;');
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', 'recent_orders.csv')
      ..click();
    html.Url.revokeObjectUrl(url);
  }
}

/// Daily revenue bars. One series, so no legend; hover shows the exact value.
class RevenueSection extends StatelessWidget {
  final List<Map<String, dynamic>> series;
  final String currency;
  const RevenueSection({super.key, required this.series, required this.currency});

  static const double _height = 260, _scaleWidth = 52, _daysHeight = 26;

  AxisTitles _scale(double step, TextStyle style) => AxisTitles(
          sideTitles: SideTitles(
        showTitles: true,
        reservedSize: _scaleWidth,
        interval: step,
        getTitlesWidget: (v, meta) => SideTitleWidget(
            meta: meta, child: Text(NumberFormat.compact(locale: 'en').format(v), style: style)),
      ));

  @override
  Widget build(BuildContext context) {
    final colors = RetailOrbitColors.of(context);
    // Right-to-left reads the days from the right, with the scale on that side.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final days = rtl ? series.reversed.toList() : series;
    final values = [for (final p in days) (p['value'] as num?)?.toDouble() ?? 0.0];
    final peak = values.fold<double>(0, (a, b) => b > a ? b : a);
    // Round steps (0, 50, 100...), with room above the tallest bar.
    final ticks = niceAxisTicks(peak, targetTicks: 3);
    final top = ticks.maxY;
    final peakIndex = peak > 0 ? values.lastIndexOf(peak) : -1;
    final language = languageOf(context);
    String dayLabel(int i) => chartDayLabel('${days[i]['label']}', language);
    final every = values.length <= 7 ? 1 : (values.length / 6).ceil();
    final axis = TextStyle(fontSize: 12, color: colors.ink3);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead(context.l.homeDailyRevenue,
          trailing: Text(context.l.homePeak(moneyText(peak, currency, language)),
              style: TextStyle(fontSize: 13, color: colors.ink3))),
      SizedBox(
        height: _height,
        child: LayoutBuilder(builder: (_, box) {
          final slot = (box.maxWidth - _scaleWidth) / (values.isEmpty ? 1 : values.length);
          final width = (slot * 0.62).clamp(2.0, 26.0);
          final chart = BarChart(BarChartData(
            maxY: top,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: ticks.step,
              getDrawingHorizontalLine: (_) => FlLine(color: colors.rule, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              leftTitles: rtl ? const AxisTitles() : _scale(ticks.step, axis),
              rightTitles: rtl ? _scale(ticks.step, axis) : const AxisTitles(),
              bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                showTitles: true,
                reservedSize: _daysHeight,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  // Count from the newest day, so today is always labelled.
                  final age = rtl ? i : days.length - 1 - i;
                  if (i < 0 || i >= days.length || age % every != 0) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(meta: meta, child: Text(dayLabel(i), style: axis));
                },
              )),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => colors.ink,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${dayLabel(group.x)}\n${moneyText(values[group.x], currency, language)}',
                  TextStyle(color: colors.sheet, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    // A day without sales keeps a faint stub so the gap reads as zero.
                    toY: values[i] > 0 ? values[i] : top * 0.008,
                    width: width,
                    color: values[i] > 0 ? colors.bar : colors.barDim,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ]),
            ],
          ));
          if (peakIndex < 0) return chart;
          // The tallest bar carries its value. Bars sit at the middle of equal
          // slots in the plot area; the label is behind the hover tooltip.
          const labelWidth = 120.0;
          final centre = (rtl ? 0.0 : _scaleWidth) + slot * (peakIndex + 0.5);
          final barTop = (_height - _daysHeight) * (1 - peak / top);
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: (centre - labelWidth / 2).clamp(0.0, box.maxWidth - labelWidth),
              top: barTop - 19,
              width: labelWidth,
              child: Text(fmtMoney(peak),
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontFamily: Brand.fontDisplay,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.ink)),
            ),
            Positioned.fill(child: chart),
          ]);
        }),
      ),
    ]);
  }
}
