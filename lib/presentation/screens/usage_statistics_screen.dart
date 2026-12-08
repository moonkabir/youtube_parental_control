import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';
import 'package:youtube_parental_control/presentation/widgets/usage_bar_chart.dart';

class UsageStatisticsScreen extends StatelessWidget {
  const UsageStatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final weekly = controller.weeklyUsage;
    final monthly = controller.monthlyUsage;
    final topDays = controller.topUsedDays;
    final sessions = controller.todaySessions;

    final weeklyTotal = weekly.fold<int>(0, (sum, e) => sum + e.usedSeconds);
    final weeklyAvg = weekly.isEmpty ? 0 : weeklyTotal ~/ weekly.length;
    final monthlyTotal = monthly.fold<int>(0, (sum, e) => sum + e.usedSeconds);
    final monthlyAvg = monthly.isEmpty ? 0 : monthlyTotal ~/ monthly.length;

    final timeFormat = DateFormat('h:mm a');

    return DefaultTabController(
      length: 3,
      initialIndex: 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Usage Statistics'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Daily'),
              Tab(text: 'Weekly'),
              Tab(text: 'Monthly'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _StatsTabBody(
              summaryTitle: "Today's Total",
              summaryPrimary:
                  TimeFormatter.formatDuration(controller.todaySummary.usedSeconds),
              summarySecondaryLabel: 'Sessions',
              summarySecondaryValue: '${sessions.length}',
              mainCard: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Today's Foreground Sessions",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      if (sessions.isEmpty)
                        Text(
                          'No YouTube sessions recorded today.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                        )
                      else
                        ...sessions.map((s) {
                          final start = timeFormat.format(
                            DateTime.fromMillisecondsSinceEpoch(s.startEpochMs),
                          );
                          final end = timeFormat.format(
                            DateTime.fromMillisecondsSinceEpoch(s.endEpochMs),
                          );
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('$start – $end'),
                                Text(
                                  TimeFormatter.formatDuration(s.durationSeconds),
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
              topDays: topDays,
            ),
            _StatsTabBody(
              summaryTitle: 'Weekly Total (7 Days)',
              summaryPrimary: TimeFormatter.formatDuration(weeklyTotal),
              summarySecondaryLabel: 'Daily Average',
              summarySecondaryValue: TimeFormatter.formatDuration(weeklyAvg),
              mainCard: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Weekly Breakdown',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      UsageBarChart(items: weekly),
                    ],
                  ),
                ),
              ),
              topDays: topDays,
            ),
            _StatsTabBody(
              summaryTitle: 'Monthly Total (30 Days)',
              summaryPrimary: TimeFormatter.formatDuration(monthlyTotal),
              summarySecondaryLabel: 'Daily Average',
              summarySecondaryValue: TimeFormatter.formatDuration(monthlyAvg),
              mainCard: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '30-Day Trend',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      UsageBarChart(items: monthly, showEveryNthLabel: 5),
                    ],
                  ),
                ),
              ),
              topDays: topDays,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsTabBody extends StatelessWidget {
  final String summaryTitle;
  final String summaryPrimary;
  final String summarySecondaryLabel;
  final String summarySecondaryValue;
  final Widget mainCard;
  final List<dynamic> topDays;

  const _StatsTabBody({
    required this.summaryTitle,
    required this.summaryPrimary,
    required this.summarySecondaryLabel,
    required this.summarySecondaryValue,
    required this.mainCard,
    required this.topDays,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: colors.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summaryTitle,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summaryPrimary,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      summarySecondaryLabel,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summarySecondaryValue,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        mainCard,
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Most-Used Days',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 10),
                if (topDays.isEmpty)
                  Text(
                    'Usage history will appear here once YouTube is used.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  )
                else
                  ...List.generate(topDays.length, (i) {
                    final item = topDays[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${i + 1}. ${TimeFormatter.formatShortDate(item.dateIso)} (${TimeFormatter.formatDayLabel(item.dateIso)})',
                          ),
                          Text(
                            TimeFormatter.formatDuration(item.usedSeconds),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
