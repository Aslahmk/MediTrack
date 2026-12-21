import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../models/adherence_stats.dart';
import '../../providers/app_providers.dart';
import '../../widgets/disclaimer_banner.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(analyticsSummaryProvider);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Analytics'),
        actions: [
          IconButton(
            tooltip: 'View History',
            onPressed: () => context.push('/history'),
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: analyticsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (summary) {
          final hasAnyData = summary.monthly.scheduled > 0;

          if (!hasAnyData) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                Card(
                  child: EmptyStateView(
                    icon: Icons.bar_chart_rounded,
                    title: 'No adherence data yet',
                    message:
                        'Add a medicine schedule or load demo records from Home/Settings to view weekly and monthly reports.',
                  ),
                ),
                SizedBox(height: 16),
                DisclaimerBanner(
                  text: AppConstants.adherenceCalculationExplanation,
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // Today / Weekly / Monthly adherence cards
              Row(
                children: [
                  Expanded(
                    child: _AdherencePercentCard(
                      label: 'Today',
                      breakdown: summary.today,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdherencePercentCard(
                      label: '7 Days',
                      breakdown: summary.weekly,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdherencePercentCard(
                      label: '30 Days',
                      breakdown: summary.monthly,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 30-day dose count summary
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('30-Day Totals', style: textTheme.titleMedium),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _TotalTile(
                              label: 'Taken',
                              count: summary.monthly.taken,
                              color: AppColors.taken,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TotalTile(
                              label: 'Missed',
                              count: summary.monthly.missed,
                              color: AppColors.missed,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TotalTile(
                              label: 'Skipped',
                              count: summary.monthly.skipped,
                              color: AppColors.skipped,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Weekly bar chart (taken vs missed vs skipped)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Weekly Dose Summary', style: textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'Taken, missed, and skipped doses over the last 7 days',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 210,
                        child: _WeeklyBarChart(points: summary.last7Days),
                      ),
                      const SizedBox(height: 12),
                      const Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _ChartLegend(color: AppColors.taken, label: 'Taken'),
                          _ChartLegend(
                              color: AppColors.missed, label: 'Missed'),
                          _ChartLegend(
                              color: AppColors.skipped, label: 'Skipped'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Weekly adherence percentage chart
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Adherence Percentage (7 Days)',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Daily percentage excluding future pending doses',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 190,
                        child: _AdherenceLineChart(points: summary.last7Days),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Medicine-specific statistics
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Medicine-Specific Stats (30 Days)',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      ...summary.perMedicine.map((stat) {
                        final pct = stat.breakdown.adherencePercent;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: Color(stat.colorValue),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            stat.medicineName,
                                            style: textTheme.titleMedium,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (stat.isDemo) ...[
                                          const SizedBox(width: 6),
                                          const DemoBadge(),
                                        ],
                                        if (stat.isArchived) ...[
                                          const SizedBox(width: 6),
                                          Text(
                                            '(archived)',
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Text(
                                    pct == null ? '—' : '${pct.round()}%',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: scheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: stat.breakdown.adherenceRatio,
                                  minHeight: 7,
                                  backgroundColor: scheme.surfaceVariant,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Color(stat.colorValue),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${stat.breakdown.taken} taken • ${stat.breakdown.missed} missed • ${stat.breakdown.skipped} skipped',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              const DisclaimerBanner(
                text: AppConstants.adherenceCalculationExplanation,
                icon: Icons.calculate_outlined,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AdherencePercentCard extends StatelessWidget {
  final String label;
  final AdherenceBreakdown breakdown;

  const _AdherencePercentCard({required this.label, required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = breakdown.adherencePercent;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Column(
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              pct == null ? '—' : '${pct.round()}%',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${breakdown.taken}/${breakdown.eligibleCount}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _TotalTile({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  final List<DailyAdherencePoint> points;

  const _WeeklyBarChart({required this.points});

  @override
  Widget build(BuildContext context) {
    var maxY = 1.0;
    for (final p in points) {
      final total =
          (p.breakdown.taken + p.breakdown.missed + p.breakdown.skipped)
              .toDouble();
      if (total > maxY) maxY = total;
    }
    maxY = (maxY + 1).ceilToDouble();

    final textColor = Theme.of(context).colorScheme.onSurfaceVariant;
    final gridColor = Theme.of(context).colorScheme.outlineVariant;

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY <= 4 ? 1 : (maxY / 4).ceilToDouble(),
          getDrawingHorizontalLine: (_) =>
              FlLine(color: gridColor, strokeWidth: 0.8),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: maxY <= 4 ? 1 : (maxY / 4).ceilToDouble(),
              getTitlesWidget: (value, _) => Text(
                value.toInt().toString(),
                style: TextStyle(color: textColor, fontSize: 11),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, _) {
                final idx = value.toInt();
                if (idx < 0 || idx >= points.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    AppDateUtils.formatWeekdayShort(points[idx].date),
                    style: TextStyle(color: textColor, fontSize: 11),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(points.length, (i) {
          final b = points[i].breakdown;
          final t = b.taken.toDouble();
          final m = b.missed.toDouble();
          final s = b.skipped.toDouble();
          final total = t + m + s;

          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: total,
                width: 18,
                borderRadius: BorderRadius.circular(5),
                rodStackItems: [
                  if (t > 0) BarChartRodStackItem(0, t, AppColors.taken),
                  if (m > 0) BarChartRodStackItem(t, t + m, AppColors.missed),
                  if (s > 0)
                    BarChartRodStackItem(t + m, total, AppColors.skipped),
                ],
                color: total == 0 ? gridColor : AppColors.taken,
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _AdherenceLineChart extends StatelessWidget {
  final List<DailyAdherencePoint> points;

  const _AdherenceLineChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textColor = scheme.onSurfaceVariant;
    final gridColor = scheme.outlineVariant;

    final spots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      final pct = points[i].breakdown.adherencePercent;
      if (pct != null) {
        spots.add(FlSpot(i.toDouble(), pct));
      }
    }

    if (spots.isEmpty) {
      return Center(
        child: Text(
          'No elapsed doses in the last 7 days yet.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        minX: 0,
        maxX: (points.length - 1).toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: gridColor, strokeWidth: 0.8),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: 25,
              getTitlesWidget: (v, _) => Text(
                '${v.toInt()}%',
                style: TextStyle(color: textColor, fontSize: 10.5),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= points.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    AppDateUtils.formatWeekdayShort(points[idx].date),
                    style: TextStyle(color: textColor, fontSize: 11),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            barWidth: 3,
            color: scheme.primary,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: scheme.primary.withOpacity(0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
