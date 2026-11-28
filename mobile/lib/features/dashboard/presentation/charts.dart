import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../data/dashboard_models.dart';

/// Histogramme mensuel : rendez-vous et consultations (2 séries).
class MonthlyActivityChart extends StatelessWidget {
  const MonthlyActivityChart({super.key, required this.points});

  final List<MonthlyPoint> points;

  @override
  Widget build(BuildContext context) {
    final maxValue = points.fold<int>(0, (m, p) => [m, p.appointments, p.consultations].reduce((a, b) => a > b ? a : b));
    final top = maxValue == 0 ? 5.0 : (maxValue * 1.25).ceilToDouble();
    return Column(children: [
      SizedBox(
        height: 200,
        child: BarChart(
          BarChartData(
            maxY: top,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: top / 4,
              getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: top / 4,
                  getTitlesWidget: (value, meta) =>
                      Text(value.toInt().toString(), style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(Fmt.monthShort(value.toInt()).substring(0, 1).toUpperCase(),
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ),
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                  '${Fmt.monthShort(group.x)} : ${rod.toY.toInt()} ${rodIndex == 0 ? 'RDV' : 'consult.'}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
            barGroups: [
              for (final p in points)
                BarChartGroupData(x: p.month, barsSpace: 2, barRods: [
                  BarChartRodData(toY: p.appointments.toDouble(), width: 6, color: AppColors.primary, borderRadius: BorderRadius.circular(2)),
                  BarChartRodData(toY: p.consultations.toDouble(), width: 6, color: AppColors.accent, borderRadius: BorderRadius.circular(2)),
                ]),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Legend(color: AppColors.primary, label: 'Rendez-vous'),
        SizedBox(width: 16),
        _Legend(color: AppColors.accent, label: 'Consultations'),
      ]),
    ]);
  }
}

/// Courbe des revenus encaissés par mois (MAD).
class MonthlyRevenueChart extends StatelessWidget {
  const MonthlyRevenueChart({super.key, required this.points});

  final List<MonthlyPoint> points;

  @override
  Widget build(BuildContext context) {
    final maxValue = points.fold<double>(0, (m, p) => p.revenue > m ? p.revenue : m);
    final top = maxValue == 0 ? 1000.0 : (maxValue * 1.2).ceilToDouble();
    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minX: 1,
          maxX: 12,
          minY: 0,
          maxY: top,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: top / 4,
            getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.border, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: top / 4,
                getTitlesWidget: (value, meta) => Text(
                  value >= 1000 ? '${(value / 1000).toStringAsFixed(1)}k' : value.toInt().toString(),
                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                getTitlesWidget: (value, meta) => Text(Fmt.monthShort(value.toInt()).substring(0, 1).toUpperCase(),
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (spots) => spots
                  .map((s) => LineTooltipItem('${Fmt.monthShort(s.x.toInt())} : ${Fmt.money(s.y)}',
                      const TextStyle(color: Colors.white, fontSize: 12)))
                  .toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (final p in points) FlSpot(p.month.toDouble(), p.revenue)],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.primary,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: AppColors.primary.withValues(alpha: 0.1)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ]);
}
