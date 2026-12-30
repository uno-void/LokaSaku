import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'theme_kit.dart';

const List<Color> chartPalette = [
  Color(0xFF6366F1),
  Color(0xFF10B981),
  Color(0xFFF43F5E),
  Color(0xFFF59E0B),
  Color(0xFF06B6D4),
  Color(0xFF8B5CF6),
  Color(0xFFEC4899),
  Color(0xFF64748B),
];

/// Smoothly collapsible card for visual charts on Dashboard, Recap, and History.
class CollapsibleChartCard extends StatefulWidget {
  const CollapsibleChartCard({
    super.key,
    required this.palette,
    required this.title,
    required this.subtitle,
    required this.child,
    this.initiallyExpanded = true,
  });

  final AppPalette palette;
  final String title;
  final String subtitle;
  final Widget child;
  final bool initiallyExpanded;

  @override
  State<CollapsibleChartCard> createState() => _CollapsibleChartCardState();
}

class _CollapsibleChartCardState extends State<CollapsibleChartCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return ThemedCard(
      palette: p,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.bar_chart_rounded, size: 17, color: p.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          widget.subtitle,
                          style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _expanded ? 'Sembunyikan' : 'Tampilkan',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _expanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: widget.child,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Grouped bar chart comparing monthly income vs expense.
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({
    super.key,
    required this.palette,
    required this.recaps,
  });

  final AppPalette palette;
  final List<MonthlyRecap> recaps;

  @override
  Widget build(BuildContext context) {
    final visible = recaps.take(6).toList().reversed.toList();
    var maxVal = 0;
    for (final r in visible) {
      maxVal = math.max(maxVal, math.max(r.income, r.expense));
    }

    if (maxVal == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Grafik akan muncul otomatis setelah ada pemasukan atau pengeluaran.',
          style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
        ),
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _LegendDot(color: palette.income, label: 'Masuk', textColor: palette.textSecondary),
                const SizedBox(width: 14),
                _LegendDot(color: palette.expense, label: 'Keluar', textColor: palette.textSecondary),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final r in visible)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _VerticalBar(
                                    fraction: (r.income / maxVal) * progress,
                                    color: palette.income,
                                    label: r.income > 0 ? formatRupiahShort(r.income) : '',
                                    textColor: palette.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  _VerticalBar(
                                    fraction: (r.expense / maxVal) * progress,
                                    color: palette.expense,
                                    label: r.expense > 0 ? formatRupiahShort(r.expense) : '',
                                    textColor: palette.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              shortMonthName(r.monthKey),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _VerticalBar extends StatelessWidget {
  const _VerticalBar({
    required this.fraction,
    required this.color,
    required this.label,
    required this.textColor,
  });

  final double fraction;
  final Color color;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final clamped = fraction.clamp(0.0, 1.0);
    return Flexible(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (label.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(fontSize: 9, color: textColor),
              ),
            ),
          const SizedBox(height: 3),
          Container(
            width: 14,
            height: math.max(clamped * 102, clamped > 0 ? 5 : 2),
            decoration: BoxDecoration(
              color: clamped > 0 ? color : color.withValues(alpha: 0.18),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated donut chart for category expense breakdown in Recap.
class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({
    super.key,
    required this.palette,
    required this.byCategory,
    required this.totalExpense,
  });

  final AppPalette palette;
  final Map<String, int> byCategory;
  final int totalExpense;

  @override
  Widget build(BuildContext context) {
    if (byCategory.isEmpty || totalExpense <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'Belum ada pengeluaran untuk ditampilkan sebagai grafik.',
          style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
        ),
      );
    }

    final entries = byCategory.entries.toList();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) {
        return Row(
          children: [
            SizedBox(
              width: 132,
              height: 132,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(132, 132),
                    painter: _DonutPainter(
                      values: [for (final e in entries) e.value.toDouble()],
                      total: totalExpense.toDouble(),
                      progress: progress,
                      trackColor: palette.surfaceAlt,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total',
                        style: TextStyle(fontSize: 10.5, color: palette.textSecondary),
                      ),
                      Text(
                        formatRupiahShort(totalExpense),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < math.min(entries.length, 5); i++) ...[
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: chartPalette[i % chartPalette.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entries[i].key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '${((entries[i].value / totalExpense) * 100).round()}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (i < math.min(entries.length, 5) - 1) const SizedBox(height: 7),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.values,
    required this.total,
    required this.progress,
    required this.trackColor,
  });

  final List<double> values;
  final double total;
  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 18.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawOval(rect, trackPaint);

    var startAngle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * math.pi * 2 * progress;
      final paint = Paint()
        ..color = chartPalette[i % chartPalette.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, math.max(0, sweep - 0.03), false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.total != total || old.values.length != values.length;
}

/// Visual cashflow ratio + top daily bars for the History screen.
class HistoryFlowChart extends StatelessWidget {
  const HistoryFlowChart({
    super.key,
    required this.palette,
    required this.transactions,
  });

  final AppPalette palette;
  final List<TxItem> transactions;

  @override
  Widget build(BuildContext context) {
    var totalIn = 0;
    var totalOut = 0;
    for (final tx in transactions) {
      if (tx.type == TxType.income) {
        totalIn += tx.amount;
      } else {
        totalOut += tx.amount;
      }
    }
    final grand = totalIn + totalOut;
    if (grand == 0) {
      return Text(
        'Belum ada data untuk grafik riwayat pada filter ini.',
        style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
      );
    }

    final inShare = totalIn / grand;
    final outShare = totalOut / grand;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 14,
                child: Row(
                  children: [
                    if (totalIn > 0)
                      Expanded(
                        flex: math.max(1, (inShare * 1000 * t).round()),
                        child: Container(color: palette.income),
                      ),
                    if (totalOut > 0)
                      Expanded(
                        flex: math.max(1, (outShare * 1000 * t).round()),
                        child: Container(color: palette.expense),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _LegendDot(
                        color: palette.income,
                        label: 'Masuk (${(inShare * 100).round()}%)',
                        textColor: palette.textSecondary,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatRupiah(totalIn),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _LegendDot(
                        color: palette.expense,
                        label: 'Keluar (${(outShare * 100).round()}%)',
                        textColor: palette.textSecondary,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        formatRupiah(totalOut),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    required this.textColor,
  });

  final Color color;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: textColor, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
