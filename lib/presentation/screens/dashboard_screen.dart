import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/domain/models/restriction_status.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';
import 'package:youtube_parental_control/presentation/widgets/pin_prompt_dialog.dart';
import 'package:youtube_parental_control/presentation/widgets/temporary_unlock_dialog.dart';
import 'package:youtube_parental_control/presentation/widgets/usage_bar_chart.dart';
import 'package:youtube_parental_control/presentation/widgets/usage_progress_ring.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<AppController>().reloadAll();
    }
  }

  Future<void> _runPinProtected(Future<void> Function() action) async {
    final controller = context.read<AppController>();
    if (controller.settings.isPinEnabled) {
      final verified = await showPinPromptDialog(
        context,
        onVerify: controller.verifyPin,
      );
      if (!verified || !mounted) return;
    }
    await action();
  }

  Future<void> _handleTempUnlock() async {
    await _runPinProtected(() async {
      final duration = await showTemporaryUnlockDialog(context);
      if (duration != null && mounted) {
        await context.read<AppController>().grantTemporaryUnlock(duration);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final today = controller.todaySummary;
    final status = controller.restrictionStatus;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.shield_rounded, color: colors.primary),
            const SizedBox(width: 8),
            const Text(
              'Parent Dashboard',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Statistics',
            icon: const Icon(Icons.bar_chart_rounded),
            onPressed: () => Navigator.of(context).pushNamed('/statistics'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => _runPinProtected(() async {
              await Navigator.of(context).pushNamed('/settings');
            }),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.reloadAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!controller.permissionStatus.allRequiredGranted) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_rounded, color: colors.error),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Protection Paused',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: colors.onErrorContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          Text(
                            'Complete required permissions so YouTube blocking stays active.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: colors.onErrorContainer,
                                ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context)
                          .pushNamed('/permissions', arguments: true),
                      child: const Text('Fix'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      'Daily YouTube Usage',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 16),
                    UsageProgressRing(
                      usedSeconds: today.usedSeconds,
                      limitSeconds: today.limitSeconds,
                      isLimitEnabled: today.isLimitEnabled,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _MetricPill(
                          label: 'Allowance',
                          value: today.isLimitEnabled
                              ? TimeFormatter.formatDuration(today.limitSeconds)
                              : 'Unlimited',
                        ),
                        _MetricPill(
                          label: 'Remaining',
                          value: today.isLimitEnabled
                              ? TimeFormatter.formatDuration(today.remainingSeconds)
                              : 'No limit',
                        ),
                      ],
                    ),
                    if (controller.settings.isSessionLimitEnabled) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Continuous watch: ${TimeFormatter.formatDuration(controller.continuousWatchSeconds)} / ${TimeFormatter.formatMinutes(controller.settings.maxSessionMinutes)} (${TimeFormatter.formatMinutes(controller.settings.breakDurationMinutes)} break)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _StatusCard(
              status: status,
              onTemporaryUnlock: _handleTempUnlock,
              onRevokeUnlock: controller.revokeTemporaryUnlock,
              onPreviewBlockScreen: () {
                if (status is RestrictionBlocked) {
                  Navigator.of(context).pushNamed('/blocking', arguments: status);
                }
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _QuickConfigCard(
                    icon: Icons.schedule_rounded,
                    title: 'Daily Limit',
                    subtitle: controller.settings.isDailyLimitEnabled
                        ? TimeFormatter.formatMinutes(
                            controller.settings.defaultDailyLimitMinutes,
                          )
                        : 'Disabled',
                    onTap: () => _runPinProtected(() async {
                      await Navigator.of(context).pushNamed('/screen_time');
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickConfigCard(
                    icon: Icons.bedtime_rounded,
                    title: 'Sleep Hours',
                    subtitle: (controller.settings.isSleepScheduleEnabled &&
                            controller.sleepSchedule.isEnabled)
                        ? '${TimeFormatter.formatClockTime(controller.sleepSchedule.startHour, controller.sleepSchedule.startMinute)} – ${TimeFormatter.formatClockTime(controller.sleepSchedule.endHour, controller.sleepSchedule.endMinute)}'
                        : 'Disabled',
                    onTap: () => _runPinProtected(() async {
                      await Navigator.of(context).pushNamed('/sleep_schedule');
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Last 7 Days',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        TextButton(
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/statistics'),
                          child: const Text('Full Analytics'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    UsageBarChart(items: controller.weeklyUsage),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;

  const _MetricPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final RestrictionStatus status;
  final VoidCallback onTemporaryUnlock;
  final VoidCallback onRevokeUnlock;
  final VoidCallback onPreviewBlockScreen;

  const _StatusCard({
    required this.status,
    required this.onTemporaryUnlock,
    required this.onRevokeUnlock,
    required this.onPreviewBlockScreen,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (bg, fg, icon, title, subtitle) = switch (status) {
      RestrictionAllowed() => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
          Icons.check_circle_rounded,
          'YouTube Access Allowed',
          'Within daily screen-time allowance and awake hours.',
        ),
      RestrictionTemporaryUnlockActive(:final remainingSeconds) => (
          colors.tertiaryContainer,
          colors.onTertiaryContainer,
          Icons.lock_open_rounded,
          'Temporary Unlock Active',
          'Remaining pass: ${TimeFormatter.formatDuration(remainingSeconds)}',
        ),
      RestrictionBlocked(:final reason, :final nextAvailableEpochMs) => (
          colors.errorContainer,
          colors.onErrorContainer,
          Icons.block_rounded,
          switch (reason) {
            BlockReason.sleepHours => 'Blocked: Sleeping Hours',
            BlockReason.dailyLimitReached => 'Blocked: Daily Limit Reached',
            BlockReason.sessionBreak => 'Break Time: Mandatory Rest',
          },
          'Next available: ${TimeFormatter.formatNextAvailable(nextAvailableEpochMs)}',
        ),
    };

    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: fg),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(
                        subtitle,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: fg),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: onTemporaryUnlock,
                  child: const Text('Temporary Unlock'),
                ),
                if (status is RestrictionTemporaryUnlockActive)
                  OutlinedButton(
                    onPressed: onRevokeUnlock,
                    child: const Text('End Early'),
                  ),
                if (status is RestrictionBlocked)
                  OutlinedButton(
                    onPressed: onPreviewBlockScreen,
                    child: const Text('View Block Screen'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickConfigCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickConfigCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.primary),
              const SizedBox(height: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
