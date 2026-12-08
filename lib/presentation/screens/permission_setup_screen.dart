import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';

class PermissionSetupScreen extends StatefulWidget {
  final bool canNavigateBack;

  const PermissionSetupScreen({
    super.key,
    this.canNavigateBack = false,
  });

  @override
  State<PermissionSetupScreen> createState() => _PermissionSetupScreenState();
}

class _PermissionSetupScreenState extends State<PermissionSetupScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppController>().reloadAll();
    });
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

  void _showAndroidRestrictedHelp() {
    final bridge = context.read<AppController>().bridge;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Android 13+ Restricted Settings'),
        content: const Text(
          'If Android grays out the Accessibility toggle for a sideloaded APK:\n\n'
          '1. Tap "Open App Info" below.\n'
          '2. Tap the three-dot menu (⋮) in the top right.\n'
          '3. Select "Allow restricted settings" and confirm.\n'
          '4. Return to Accessibility Settings and enable YouTube Screen Time Guard.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              bridge.openAppDetailsSettings();
            },
            child: const Text('Open App Info'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final status = controller.permissionStatus;
    final bridge = controller.bridge;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Permission Setup'),
        automaticallyImplyLeading: widget.canNavigateBack,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            Platform.isIOS
                ? 'On iPhone, Apple requires Screen Time (Family Controls) authorization and choosing YouTube from the system app picker.'
                : 'Grant these Android permissions so foreground monitoring and automatic YouTube blocking work reliably.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          if (Platform.isIOS) ...[
            _PermissionCard(
              icon: Icons.family_restroom_rounded,
              title: 'Apple Screen Time (FamilyControls)',
              badge: 'Required on iOS',
              description:
                  'Authorizes ManagedSettings & DeviceActivityMonitor to enforce limits and bedtime shields for YouTube.',
              granted: status.familyControlsAuthorized,
              actionLabel: status.familyControlsAuthorized
                  ? 'Authorized'
                  : 'Authorize Screen Time',
              onAction: () async {
                await bridge.requestIosFamilyControlsAuth();
                await controller.reloadAll();
              },
            ),
            const SizedBox(height: 12),
            _PermissionCard(
              icon: Icons.smart_display_rounded,
              title: 'Select YouTube App Token',
              badge: 'Required on iOS',
              description:
                  'iOS uses privacy-preserving app tokens. Select YouTube in Apple\'s FamilyActivityPicker.',
              granted: status.youtubeAppSelectedOnIos,
              actionLabel: status.youtubeAppSelectedOnIos
                  ? 'YouTube Selected'
                  : 'Choose YouTube App',
              onAction: () async {
                await bridge.presentIosYouTubePicker();
                await controller.reloadAll();
              },
            ),
          ] else ...[
            _PermissionCard(
              icon: Icons.accessibility_new_rounded,
              title: 'Accessibility Service',
              badge: 'Required',
              description:
                  'Detects when YouTube opens in the foreground and shows the blocking screen immediately when restricted.',
              granted: status.accessibilityEnabled,
              actionLabel:
                  status.accessibilityEnabled ? 'Enabled' : 'Open Accessibility',
              onAction: bridge.openAccessibilitySettings,
              secondaryLabel:
                  status.accessibilityEnabled ? null : 'Restricted Settings Help',
              onSecondary: _showAndroidRestrictedHelp,
            ),
            const SizedBox(height: 12),
            _PermissionCard(
              icon: Icons.query_stats_rounded,
              title: 'Usage Access',
              badge: 'Required',
              description:
                  'Reconciles foreground YouTube usage accurately across restarts and midnight rollovers.',
              granted: status.usageAccessGranted,
              actionLabel:
                  status.usageAccessGranted ? 'Granted' : 'Grant Usage Access',
              onAction: bridge.openUsageAccessSettings,
            ),
            const SizedBox(height: 12),
            _PermissionCard(
              icon: Icons.notifications_rounded,
              title: 'Notifications',
              badge: 'Recommended',
              description:
                  'Alerts parents when daily limits are reached or permissions are disabled.',
              granted: status.notificationsGranted,
              actionLabel:
                  status.notificationsGranted ? 'Allowed' : 'Allow Notifications',
              onAction: bridge.requestNotificationPermission,
            ),
            const SizedBox(height: 12),
            _PermissionCard(
              icon: Icons.battery_charging_full_rounded,
              title: 'Unrestricted Battery',
              badge: 'Recommended',
              description:
                  'Helps prevent aggressive OEM battery savers from delaying midnight resets or sleep restrictions.',
              granted: status.batteryOptimizationIgnored,
              actionLabel: status.batteryOptimizationIgnored
                  ? 'Unrestricted'
                  : 'Battery Settings',
              onAction: bridge.openBatteryOptimizationSettings,
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: () {
                if (widget.canNavigateBack) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/dashboard',
                    (route) => false,
                  );
                }
              },
              child: Text(
                status.allRequiredGranted
                    ? 'Continue to Dashboard'
                    : 'Continue Anyway (Partial Protection)',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String badge;
  final String description;
  final bool granted;
  final String actionLabel;
  final VoidCallback onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.badge,
    required this.description,
    required this.granted,
    required this.actionLabel,
    required this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      Text(
                        badge,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                if (granted)
                  Icon(Icons.check_circle_rounded, color: colors.secondary)
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.tertiaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Needed',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.onTertiaryContainer,
                          ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if (granted)
                  OutlinedButton(onPressed: onAction, child: Text(actionLabel))
                else
                  FilledButton(onPressed: onAction, child: Text(actionLabel)),
                if (secondaryLabel != null && onSecondary != null)
                  TextButton.icon(
                    onPressed: onSecondary,
                    icon: const Icon(Icons.info_outline_rounded, size: 16),
                    label: Text(secondaryLabel!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
