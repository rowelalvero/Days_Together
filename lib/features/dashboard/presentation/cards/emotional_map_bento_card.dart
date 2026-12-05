import 'package:fl_chart/fl_chart.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:days_together/app/router/route_names.dart';
import 'package:days_together/features/relationship/session_controller.dart';
import 'package:days_together/features/mood/daily_mood_controller.dart';
import 'package:days_together/features/mood/daily_mood_state.dart';
import 'package:days_together/features/dashboard/presentation/widgets/dashboard_parts.dart';
import 'package:days_together/app/theme/app_typography.dart';
import 'package:days_together/app/theme/theme_manager.dart';

/// Dashboard card for the week's moods: both partners' scores as two lines,
/// yours in the accent. The one chart on the dashboard.
class EmotionalMapBentoCard extends StatelessWidget {
  final LoveStoryTheme theme;

  const EmotionalMapBentoCard({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final dailyMood = ref.watch(dailyMoodControllerProvider);
        final isPaired = ref.watch(sessionControllerProvider).isPaired;

        return DashboardCard(
          onTap: () => context.push(Routes.loveMeter),
          header: DashboardCardHeader(
            icon: Icons.show_chart_rounded,
            title: 'Mood, last 7 days',
            theme: theme,
            trailing: isPaired ? _legend() : null,
          ),
          child: _buildEmotionalMapContent(context, dailyMood),
        );
      },
    );
  }

  Widget _legend() {
    Widget key(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 2, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTypography.caption(
            fontSize: 12,
            color: theme.secondaryTextColor,
          ),
        ),
      ],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        key(theme.accentColor, 'You'),
        const SizedBox(width: 12),
        key(theme.textColor.withValues(alpha: 0.35), 'Partner'),
      ],
    );
  }

  Widget _buildEmotionalMapContent(
    BuildContext context,
    DailyMoodState dailyMood,
  ) {
    final recent = dailyMood.recentMoods;
    final partnerRecent = dailyMood.partnerRecentMoods;

    if (recent.length < 2) {
      // One line, not a 150-high blank chart: the card stays the size of
      // what it has to say until there are two days to draw.
      return Text(
        recent.isEmpty
            ? 'Log your mood on two days to start the chart'
            : 'One more day of moods starts the chart',
        style: AppTypography.body(
          fontSize: 13,
          color: theme.secondaryTextColor,
          height: 1.4,
        ),
      );
    }

    final now = DateTime.now();
    final dates = List.generate(
      7,
      (i) =>
          DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: 6 - i))),
    );

    final userMoodsMap = {for (var m in recent) m.date: m.moodScore};
    final partnerMoodsMap = {for (var m in partnerRecent) m.date: m.moodScore};

    final userSpots = <FlSpot>[];
    final partnerSpots = <FlSpot>[];

    for (int i = 0; i < dates.length; i++) {
      final date = dates[i];
      if (userMoodsMap.containsKey(date)) {
        userSpots.add(FlSpot(i.toDouble(), userMoodsMap[date]!.toDouble()));
      }
      if (partnerMoodsMap.containsKey(date)) {
        partnerSpots.add(
          FlSpot(i.toDouble(), partnerMoodsMap[date]!.toDouble()),
        );
      }
    }

    return SizedBox(
      height: 150,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.only(top: 8.0, right: 12.0),
        child: LineChart(
          LineChartData(
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (value) {
                return FlLine(
                  color: theme.textColor.withValues(alpha: 0.06),
                  strokeWidth: 1,
                );
              },
            ),
            titlesData: FlTitlesData(
              show: true,
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: 2.5,
                  getTitlesWidget: (value, meta) {
                    String emoji = '';
                    if (value == 10) {
                      emoji = '😄';
                    } else if (value == 7.5) {
                      emoji = '🙂';
                    } else if (value == 5.0) {
                      emoji = '😐';
                    } else if (value == 2.5) {
                      emoji = '😢';
                    } else if (value == 0.0) {
                      emoji = '😭';
                    }

                    if (emoji.isEmpty) return const SizedBox.shrink();
                    return Text(emoji, style: const TextStyle(fontSize: 12));
                  },
                ),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final idx = value.toInt();
                    if (idx >= 0 && idx < dates.length) {
                      final dateStr = dates[idx];
                      try {
                        final date = DateTime.parse(dateStr);
                        final label = DateFormat('E').format(date);
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            label,
                            style: AppTypography.captionMono(
                              fontSize: 11,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        );
                      } catch (e) {
                        debugPrint(
                          'EmotionalMapBentoCard: rendering a weekday axis label failed: $e',
                        );
                      }
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            minX: 0,
            maxX: 6,
            minY: 0,
            maxY: 10,
            lineTouchData: LineTouchData(
              enabled: true,
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (touchedSpot) =>
                    theme.backgroundColor.withValues(alpha: 0.95),
                tooltipBorder: BorderSide(
                  color: theme.textColor.withValues(alpha: 0.1),
                  width: 1,
                ),
                tooltipRoundedRadius: 12,
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((barSpot) {
                    final score = barSpot.y.toInt();
                    final isUser = barSpot.barIndex == 0;
                    final label = isUser ? 'You' : 'Partner';
                    final scoreEmoji = score >= 9
                        ? '😄'
                        : score >= 7
                        ? '🙂'
                        : score >= 5
                        ? '😐'
                        : score >= 3
                        ? '😢'
                        : '😭';
                    return LineTooltipItem(
                      '$label: $scoreEmoji ($score)',
                      TextStyle(
                        color: isUser
                            ? theme.accentTextColor
                            : theme.textColor.withValues(alpha: 0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    );
                  }).toList();
                },
              ),
            ),
            lineBarsData: [
              if (userSpots.isNotEmpty)
                LineChartBarData(
                  spots: userSpots,
                  isCurved: true,
                  color: theme.accentColor,
                  barWidth: 2.5,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                          radius: 3,
                          color: theme.accentColor,
                          strokeWidth: 0,
                        ),
                  ),
                  belowBarData: BarAreaData(show: false),
                ),
              if (partnerSpots.isNotEmpty)
                LineChartBarData(
                  spots: partnerSpots,
                  isCurved: true,
                  color: theme.textColor.withValues(alpha: 0.35),
                  barWidth: 2,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                          radius: 3,
                          color: theme.textColor.withValues(alpha: 0.35),
                          strokeWidth: 0,
                        ),
                  ),
                  belowBarData: BarAreaData(show: false),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
