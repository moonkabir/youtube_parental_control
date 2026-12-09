import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/domain/models/parental_settings.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';

class ScreenTimeSettingsScreen extends StatelessWidget {
  const ScreenTimeSettingsScreen({super.key});

  static const _weekdayNames = {
    1: 'Monday',
    2: 'Tuesday',
    3: 'Wednesday',
    4: 'Thursday',
    5: 'Friday',
    6: 'Saturday',
    7: 'Sunday',
  };

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final settings = controller.settings;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Screen-Time Limits')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              value: settings.isDailyLimitEnabled,
              onChanged: controller.setDailyLimitEnabled,
              title: const Text(
                'Enforce Daily Limit',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Automatically block YouTube once the daily allowance is reached.',
              ),
            ),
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
                        'Default Daily Allowance',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        TimeFormatter.formatMinutes(settings.defaultDailyLimitMinutes),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.defaultDailyLimitMinutes.toDouble(),
                    min: ParentalSettings.minLimitMinutes.toDouble(),
                    max: ParentalSettings.maxLimitMinutes.toDouble(),
                    divisions: (ParentalSettings.maxLimitMinutes -
                            ParentalSettings.minLimitMinutes) ~/
                        15,
                    onChanged: settings.isDailyLimitEnabled
                        ? (v) {
                            final snapped = (v / 15).round() * 15;
                            controller.setDefaultDailyLimitMinutes(snapped);
                          }
                        : null,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Range: 15m – 12h',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: settings.isDailyLimitEnabled &&
                                    settings.defaultDailyLimitMinutes >
                                        ParentalSettings.minLimitMinutes
                                ? () => controller.setDefaultDailyLimitMinutes(
                                      settings.defaultDailyLimitMinutes - 15,
                                    )
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: settings.isDailyLimitEnabled &&
                                    settings.defaultDailyLimitMinutes <
                                        ParentalSettings.maxLimitMinutes
                                ? () => controller.setDefaultDailyLimitMinutes(
                                      settings.defaultDailyLimitMinutes + 15,
                                    )
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: settings.isSessionLimitEnabled,
                    onChanged: controller.setSessionLimitEnabled,
                    title: const Text(
                      'Continuous Watch & Break',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Pause YouTube for a mandatory break if watched too long in one stretch.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Max Watch Before Break',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      Text(
                        TimeFormatter.formatMinutes(settings.maxSessionMinutes),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.maxSessionMinutes.toDouble(),
                    min: ParentalSettings.minSessionMinutes.toDouble(),
                    max: ParentalSettings.maxSessionMinutesLimit.toDouble(),
                    divisions: (ParentalSettings.maxSessionMinutesLimit -
                            ParentalSettings.minSessionMinutes) ~/
                        15,
                    onChanged: settings.isSessionLimitEnabled
                        ? (v) {
                            final snapped = (v / 15).round() * 15;
                            controller.setMaxSessionMinutes(snapped);
                          }
                        : null,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Range: 15m – 4h (default 2h)',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: settings.isSessionLimitEnabled &&
                                    settings.maxSessionMinutes >
                                        ParentalSettings.minSessionMinutes
                                ? () => controller.setMaxSessionMinutes(
                                      settings.maxSessionMinutes - 15,
                                    )
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: settings.isSessionLimitEnabled &&
                                    settings.maxSessionMinutes <
                                        ParentalSettings.maxSessionMinutesLimit
                                ? () => controller.setMaxSessionMinutes(
                                      settings.maxSessionMinutes + 15,
                                    )
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Mandatory Break Length',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      Text(
                        TimeFormatter.formatMinutes(settings.breakDurationMinutes),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: colors.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.breakDurationMinutes.toDouble(),
                    min: ParentalSettings.minBreakMinutes.toDouble(),
                    max: ParentalSettings.maxBreakMinutes.toDouble(),
                    divisions: (ParentalSettings.maxBreakMinutes -
                            ParentalSettings.minBreakMinutes) ~/
                        5,
                    onChanged: settings.isSessionLimitEnabled
                        ? (v) {
                            final snapped = (v / 5).round() * 5;
                            controller.setBreakDurationMinutes(snapped);
                          }
                        : null,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [10, 15, 20, 30].map((mins) {
                      return ChoiceChip(
                        label: Text('${mins}m'),
                        selected: settings.breakDurationMinutes == mins,
                        onSelected: settings.isSessionLimitEnabled
                            ? (_) => controller.setBreakDurationMinutes(mins)
                            : null,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weekly Schedule',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Set custom daily allowances for specific days of the week.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 10),
                  ..._weekdayNames.entries.map((entry) {
                    final day = entry.key;
                    final custom = settings.perDayLimits[day];
                    final isCustom = custom != null;
                    final effective = custom ?? settings.defaultDailyLimitMinutes;
                    return Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.value,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                                Text(
                                  isCustom
                                      ? 'Custom: ${TimeFormatter.formatMinutes(effective)}'
                                      : 'Using default (${TimeFormatter.formatMinutes(effective)})',
                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                        color: isCustom
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                            Switch(
                              value: isCustom,
                              onChanged: settings.isDailyLimitEnabled
                                  ? (enabled) {
                                      controller.setDayCustomLimit(
                                        day,
                                        enabled
                                            ? settings.defaultDailyLimitMinutes
                                            : null,
                                      );
                                    }
                                  : null,
                            ),
                          ],
                        ),
                        if (isCustom && settings.isDailyLimitEnabled)
                          Slider(
                            value: effective.toDouble(),
                            min: ParentalSettings.minLimitMinutes.toDouble(),
                            max: ParentalSettings.maxLimitMinutes.toDouble(),
                            divisions: (ParentalSettings.maxLimitMinutes -
                                    ParentalSettings.minLimitMinutes) ~/
                                15,
                            onChanged: (v) {
                              final snapped = (v / 15).round() * 15;
                              controller.setDayCustomLimit(day, snapped);
                            },
                          ),
                        if (day < 7) const Divider(),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
