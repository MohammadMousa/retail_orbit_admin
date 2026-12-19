import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../l10n/l10n_ext.dart';
import '../router/routes.dart';
import '../theme/brand.dart';
import '../utils/chart_ticks.dart';
import '../utils/locale_format.dart';
import 'home_sections.dart';

/// The cards of the home page: key figures, today by hour, the terminals, the
/// shifts and what needs doing.

class HomeCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  const HomeCard({super.key, required this.child, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = RetailOrbitColors.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: color ?? colors.sheet,
          borderRadius: BorderRadius.circular(16),
          border: color == null ? Border.all(color: colors.rule) : null),
      child: child,
    );
  }
}

/// One headline figure.
class Kpi {
  final String title;
  final IconData icon;
  final String value;
  final String unit;
  final String? badge;
  final bool badgeGood;
  final String detail;
  final String? link;
  const Kpi(this.title, this.icon, this.value,
      {this.unit = '', this.badge, this.badgeGood = true, this.detail = '', this.link});
}

class KpiRow extends StatelessWidget {
  final List<Kpi> items;
  const KpiRow(this.items, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final perRow = box.maxWidth >= 900 ? items.length : (box.maxWidth >= 520 ? 2 : 1);
        final width = (box.maxWidth - 16 * (perRow - 1)) / math.max(1, perRow);
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (final k in items) SizedBox(width: width.floorToDouble(), child: _card(context, k)),
        ]);
      });

  Widget _card(BuildContext context, Kpi k) {
    final colors = RetailOrbitColors.of(context);
    final small = TextStyle(fontSize: 12, color: colors.ink3);
    return HomeCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(k.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.ink2))),
          Icon(k.icon, size: 18, color: colors.link),
        ]),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: k.value,
                style: TextStyle(
                    fontFamily: Brand.fontDisplay,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                    fontFeatures: const [FontFeature.tabularFigures()])),
            if (k.unit.isNotEmpty) TextSpan(text: ' ${k.unit}', style: small),
          ])),
        ),
        const SizedBox(height: 8),
        Row(children: [
          if (k.badge != null) ...[
            StatusPill(k.badge!, k.badgeGood ? colors.good : colors.bad,
                k.badgeGood ? colors.goodBg : colors.badBg),
            const SizedBox(width: 8),
          ],
          Expanded(
              child: Text(k.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
          if (k.link != null)
            InkWell(
              onTap: () => Navigator.of(context).pushReplacementNamed(k.link!),
              child: Text(context.l.homeDetails,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colors.link)),
            ),
        ]),
      ]),
    );
  }
}

/// Today's sales hour by hour; the busiest hour is amber.
class HourlySalesCard extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final String currency;
  const HourlySalesCard({super.key, required this.rows, required this.currency});

  @override
  Widget build(BuildContext context) {
    final colors = RetailOrbitColors.of(context);
    final language = languageOf(context);
    final byHour = {
      for (final r in rows) (r['hour'] as num).toInt(): (r['value'] as num).toDouble(),
    };
    // The trading day, widened when something was sold outside it.
    final first = byHour.keys.fold<int>(8, math.min);
    final last = byHour.keys.fold<int>(22, math.max);
    var hours = [for (var h = first; h <= last; h++) h];
    if (Directionality.of(context) == TextDirection.rtl) hours = hours.reversed.toList();
    final peak = byHour.values.fold<double>(0, math.max);
    final ticks = niceAxisTicks(peak, targetTicks: 3);
    final axis = TextStyle(fontSize: 11, color: colors.ink3);
    return HomeCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHead(context.l.homeHourly,
            trailing: peak > 0
                ? Text(context.l.homePeak(moneyText(peak, currency, language)), style: axis)
                : null),
        SizedBox(
          height: 220,
          child: byHour.isEmpty
              ? Center(child: Text(context.l.homeQuietDay, style: axis))
              : LayoutBuilder(
                  builder: (_, box) => BarChart(BarChartData(
                    maxY: ticks.maxY,
                    alignment: BarChartAlignment.spaceAround,
                    borderData: FlBorderData(show: false),
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: ticks.step,
                      getDrawingHorizontalLine: (_) => FlLine(color: colors.rule, strokeWidth: 1),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        interval: ticks.step,
                        getTitlesWidget: (v, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(NumberFormat.compact(locale: 'en').format(v), style: axis)),
                      )),
                      bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (v, meta) => v.toInt() % 2 != 0
                            ? const SizedBox.shrink()
                            : SideTitleWidget(
                                meta: meta,
                                child: Text(isolateLtr('${v.toInt()}:00'), style: axis)),
                      )),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => colors.ink,
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                          '${isolateLtr('${group.x}:00')}\n'
                          '${moneyText(byHour[group.x] ?? 0, currency, language)}',
                          TextStyle(color: colors.sheet, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (final h in hours)
                        BarChartGroupData(x: h, barRods: [
                          BarChartRodData(
                            toY: byHour[h] ?? ticks.maxY * 0.008,
                            width: (box.maxWidth / hours.length * 0.55).clamp(3.0, 26.0),
                            color: byHour[h] == null
                                ? colors.barDim
                                : (byHour[h] == peak ? Brand.saffron : colors.bar),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                          ),
                        ]),
                    ],
                  )),
                ),
        ),
      ]),
    );
  }
}

/// The terminals as satellites around the server, green when seen lately.
class OrbitCard extends StatelessWidget {
  final List<FleetRow> rows;
  const OrbitCard({super.key, required this.rows});

  static const double _size = 190;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final colors = RetailOrbitColors.of(context);
    const white = Colors.white;
    final soft = white.withValues(alpha: 0.6);
    final shown = rows.take(8).toList();
    final online = rows.where((t) => t.online == true).length;
    final offline = rows.where((t) => t.online == false).length;
    Color dot(FleetRow t) => switch (t.online) {
          true => const Color(0xFF10B981),
          false => const Color(0xFFF87171),
          null => soft,
        };
    return HomeCard(
      color: colors.topbar,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text(l.homeOrbit,
                  style: const TextStyle(
                      color: white, fontSize: 16, fontWeight: FontWeight.w700))),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: Brand.saffron),
              onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.deviceStatus),
              child: Text(l.homeManage)),
        ]),
        Center(
          child: SizedBox(
            width: _size,
            height: _size,
            child: Stack(alignment: Alignment.center, children: [
              Container(
                width: _size - 40,
                height: _size - 40,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: white.withValues(alpha: 0.14))),
              ),
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                    color: white.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.dns_outlined, color: white),
              ),
              for (var i = 0; i < shown.length; i++)
                Transform.translate(
                  offset: Offset.fromDirection(
                      -math.pi / 2 + i * 2 * math.pi / shown.length, (_size - 40) / 2),
                  child: Tooltip(
                    message: '${shown[i].name} · ${shown[i].branch}',
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                          color: colors.topbar,
                          shape: BoxShape.circle,
                          border: Border.all(color: dot(shown[i]), width: 2)),
                      child: Icon(Icons.point_of_sale_outlined, size: 17, color: dot(shown[i])),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text(
            rows.isEmpty
                ? l.noTerminals
                : (online + offline == 0
                    ? l.homeNoStatus
                    : l.homeOnlineOffline(online, offline)),
            textAlign: TextAlign.center,
            style: TextStyle(color: soft, fontSize: 13)),
      ]),
    );
  }
}

/// Today's shifts and those still open.
class ShiftsCard extends StatelessWidget {
  final List<Map<String, dynamic>> shifts;
  final String currency;
  const ShiftsCard({super.key, required this.shifts, required this.currency});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final colors = RetailOrbitColors.of(context);
    final head = TextStyle(fontSize: 12, color: colors.ink3);
    final language = languageOf(context);
    Widget line(Widget who, Widget terminal, Widget status, Widget sales) => Row(children: [
          Expanded(flex: 5, child: who),
          Expanded(flex: 3, child: terminal),
          Expanded(
              flex: 3, child: Align(alignment: AlignmentDirectional.centerStart, child: status)),
          Expanded(flex: 3, child: Align(alignment: AlignmentDirectional.centerEnd, child: sales)),
        ]);
    String text(Map<String, dynamic> s, String key) {
      final ar = '${s['${key}Ar'] ?? ''}'.trim();
      return language == 'ar' && ar.isNotEmpty ? ar : '${s[key] ?? ''}';
    }

    return HomeCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHead(l.homeShifts,
            trailing: TextButton(
                onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.shifts),
                child: Text(l.homeManage))),
        if (shifts.isEmpty)
          Text(l.homeNoShifts, style: TextStyle(color: colors.ink2))
        else ...[
          line(Text(l.cashier, style: head), Text(l.terminal, style: head),
              Text(l.status, style: head), Text(l.homeCashSales, style: head)),
          const SizedBox(height: 8),
          for (final s in shifts.take(6)) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: line(
                Row(children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colors.sheet2,
                    child: Text(
                        text(s, 'cashierName').isEmpty
                            ? '?'
                            : text(s, 'cashierName').characters.first,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: colors.ink)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(text(s, 'cashierName'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                ]),
                Text(text(s, 'terminalName'), maxLines: 1, overflow: TextOverflow.ellipsis),
                s['status'] == 'OPEN'
                    ? StatusPill(l.homeShiftOpen, colors.good, colors.goodBg)
                    : StatusPill(l.homeShiftClosed, colors.ink2, colors.sheet2),
                Text(moneyText(s['cashSales'] ?? 0, currency, language),
                    maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ],
      ]),
    );
  }
}

class ActionsCard extends StatelessWidget {
  final List<AttentionItem> items;

  /// Rows that exist but were not listed.
  final int more;
  final bool checkFailed;
  const ActionsCard(
      {super.key, required this.items, required this.more, required this.checkFailed});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final colors = RetailOrbitColors.of(context);
    return HomeCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHead(l.homeNeedsAttention),
        if (checkFailed) NoticeStrip(l.homeCheckFailed),
        if (items.isEmpty && !checkFailed)
          Text(l.homeAllClear, style: TextStyle(color: colors.ink2)),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              CircleAvatar(radius: 4, backgroundColor: items[i].color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(items[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(items[i].detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: colors.ink2)),
                ]),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pushReplacementNamed(items[i].route),
                child: Text(items[i].action),
              ),
            ]),
          ),
        ],
        if (more > 0) Text(l.homeMore(more), style: TextStyle(fontSize: 13, color: colors.ink3)),
      ]),
    );
  }
}
