import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';

class SleepScheduleSettingsScreen extends StatelessWidget {
  const SleepScheduleSettingsScreen({super.key});

  Future<void> _pickTime(
    BuildContext context, {
    required int initialHour,
    required int initialMinute,
    required void Function(int hour, int minute) onSelected,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );
    if (picked != null) {
      onSelected(picked.hour, picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final schedule = controller.sleepSchedule;
    final colors = Theme.of(context).colorScheme;
    final tzName = DateTime.now().timeZoneName;

    return Scaffold(
      appBar: AppBar(title: const Text('Sleep Schedule')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              value: schedule.isEnabled,
              onChanged: controller.setSleepEnabled,
              title: const Text(
                'Enable Sleeping Hours',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Automatically block YouTube overnight or during quiet hours.',
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _TimeRow(
                    icon: Icons.bedtime_rounded,
                    label: 'Blocking Starts',
                    timeText: TimeFormatter.formatClockTime(
                      schedule.startHour,
                      schedule.startMinute,
                    ),
                    enabled: schedule.isEnabled,
                    onTap: () => _pickTime(
                      context,
                      initialHour: schedule.startHour,
                      initialMinute: schedule.startMinute,
                      onSelected: (h, m) => controller.updateSleepTimes(
                        startHour: h,
                        startMinute: m,
                        endHour: schedule.endHour,
                        endMinute: schedule.endMinute,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _TimeRow(
                    icon: Icons.wb_sunny_rounded,
                    label: 'Blocking Ends',
                    timeText: TimeFormatter.formatClockTime(
                      schedule.endHour,
                      schedule.endMinute,
                    ),
                    enabled: schedule.isEnabled,
                    onTap: () => _pickTime(
                      context,
                      initialHour: schedule.endHour,
                      initialMinute: schedule.endMinute,
                      onSelected: (h, m) => controller.updateSleepTimes(
                        startHour: schedule.startHour,
                        startMinute: schedule.startMinute,
                        endHour: h,
                        endMinute: m,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule.crossesMidnight
                              ? 'Overnight schedule (crosses midnight)'
                              : 'Same-day quiet window',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: colors.onPrimaryContainer,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Uses device local timezone ($tzName).',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: colors.onPrimaryContainer,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String timeText;
  final bool enabled;
  final VoidCallback onTap;

  const _TimeRow({
    required this.icon,
    required this.label,
    required this.timeText,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    color: enabled ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Text(label, style: Theme.of(context).textTheme.bodyLarge),
                ],
              ),
              Text(
                timeText,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: enabled ? colors.primary : colors.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
