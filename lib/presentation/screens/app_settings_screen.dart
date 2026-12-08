import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';
import 'package:youtube_parental_control/presentation/widgets/pin_prompt_dialog.dart';
import 'package:youtube_parental_control/presentation/widgets/temporary_unlock_dialog.dart';

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  Future<void> _runWithPin(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final controller = context.read<AppController>();
    if (controller.settings.isPinEnabled) {
      final verified = await showPinPromptDialog(
        context,
        onVerify: controller.verifyPin,
      );
      if (!verified || !context.mounted) return;
    }
    await action();
  }

  Future<void> _confirmReset(BuildContext context, {required bool all}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(all ? 'Reset All Usage Statistics?' : "Reset Today's Usage?"),
        content: Text(
          all
              ? 'This permanently clears all daily, weekly, and monthly YouTube records.'
              : "This resets today's YouTube usage timer back to 0 minutes.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final controller = context.read<AppController>();
      if (all) {
        await controller.resetAllUsage();
      } else {
        await controller.resetTodayUsage();
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              all ? 'All usage history cleared.' : "Today's usage reset.",
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final settings = controller.settings;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Parent Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.timer_rounded, color: colors.primary),
                  title: const Text('Screen-Time Limits'),
                  subtitle: const Text('Default allowance & weekly schedule'),
                  onTap: () =>
                      Navigator.of(context).pushNamed('/screen_time'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.bedtime_rounded, color: colors.primary),
                  title: const Text('Sleep Schedule'),
                  subtitle: const Text('Overnight restricted hours'),
                  onTap: () =>
                      Navigator.of(context).pushNamed('/sleep_schedule'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.lock_rounded, color: colors.primary),
                  title: Text(
                    settings.isPinEnabled
                        ? 'Change or Disable Parent PIN'
                        : 'Set Up Parent PIN',
                  ),
                  subtitle: Text(
                    settings.isPinEnabled
                        ? 'PIN protection enabled'
                        : 'Recommended to lock settings',
                  ),
                  onTap: () => _runWithPin(context, () async {
                    await Navigator.of(context).pushNamed('/pin_setup');
                  }),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.lock_open_rounded, color: colors.primary),
                  title: const Text('Temporary Unlock'),
                  subtitle: const Text('Grant 5m, 15m, 30m, or 1h access pass'),
                  onTap: () => _runWithPin(context, () async {
                    final duration = await showTemporaryUnlockDialog(context);
                    if (duration != null && context.mounted) {
                      await controller.grantTemporaryUnlock(duration);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text('YouTube unlocked for ${duration.label}.'),
                          ),
                        );
                      }
                    }
                  }),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(
                    Icons.visibility_off_rounded,
                    color: colors.primary,
                  ),
                  title: const Text('Secret / Stealth Mode'),
                  subtitle: const Text(
                    'Silently close YouTube to Home Screen without showing any parental dashboard info',
                  ),
                  value: settings.stealthModeEnabled,
                  onChanged: controller.setStealthModeEnabled,
                ),
              ],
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
                    'Appearance',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('System'),
                        selected: controller.themeMode == ThemeMode.system,
                        onSelected: (_) =>
                            controller.setThemeMode(ThemeMode.system),
                      ),
                      ChoiceChip(
                        label: const Text('Light'),
                        selected: controller.themeMode == ThemeMode.light,
                        onSelected: (_) =>
                            controller.setThemeMode(ThemeMode.light),
                      ),
                      ChoiceChip(
                        label: const Text('Dark'),
                        selected: controller.themeMode == ThemeMode.dark,
                        onSelected: (_) =>
                            controller.setThemeMode(ThemeMode.dark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.security_rounded, color: colors.primary),
                  title: const Text('Permission Diagnostics'),
                  subtitle: const Text('Review platform permissions & health'),
                  onTap: () => Navigator.of(context)
                      .pushNamed('/permissions', arguments: true),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      Icon(Icons.delete_outline_rounded, color: colors.primary),
                  title: const Text("Reset Today's Usage"),
                  subtitle: const Text("Clear today's YouTube timer"),
                  onTap: () => _runWithPin(
                    context,
                    () => _confirmReset(context, all: false),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      Icon(Icons.delete_forever_rounded, color: colors.error),
                  title: const Text('Reset All Usage History'),
                  subtitle:
                      const Text('Delete daily, weekly, and monthly records'),
                  onTap: () => _runWithPin(
                    context,
                    () => _confirmReset(context, all: true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cross-Platform Architecture & Limits',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'On Android, monitoring & blocking use AccessibilityService + UsageStatsManager locally. On iPhone, Apple requires Screen Time (FamilyControls, ManagedSettings, DeviceActivity) with an approved Apple Family Controls entitlement. Without OS-level MDM or Family Link/Screen Time Passcode, a child with System Settings access can disable permissions.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
