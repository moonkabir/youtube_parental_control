import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/domain/models/restriction_status.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';
import 'package:youtube_parental_control/presentation/widgets/pin_prompt_dialog.dart';
import 'package:youtube_parental_control/presentation/widgets/temporary_unlock_dialog.dart';

class BlockingScreen extends StatelessWidget {
  final RestrictionBlocked blockedStatus;

  const BlockingScreen({
    super.key,
    required this.blockedStatus,
  });

  Future<void> _handleParentUnlock(BuildContext context) async {
    final controller = context.read<AppController>();
    if (!controller.settings.isPinEnabled) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Parent PIN Required'),
          content: const Text(
            'Set up a Parent PIN in App Settings before using temporary unlock from the block screen.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final verified = await showPinPromptDialog(
      context,
      title: 'Parent Unlock',
      subtitle: 'Enter your Parent PIN to grant temporary YouTube access.',
      onVerify: controller.verifyPin,
    );
    if (!verified || !context.mounted) return;

    final duration = await showTemporaryUnlockDialog(context);
    if (duration != null && context.mounted) {
      await controller.grantTemporaryUnlock(duration);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isSleep = blockedStatus.reason == BlockReason.sleepHours;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 12),
              Column(
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isSleep
                          ? Icons.bedtime_rounded
                          : Icons.hourglass_bottom_rounded,
                      size: 54,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Time to take a break!',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'YouTube is currently unavailable.',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      switch (blockedStatus.reason) {
                        BlockReason.sleepHours =>
                          'YouTube is restricted during sleeping hours.',
                        BlockReason.dailyLimitReached =>
                          'Daily screen-time limit reached.',
                        BlockReason.sessionBreak =>
                          'Time for a break after continuous watching.',
                      },
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: colors.onErrorContainer,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          _InfoRow(
                            label: 'Daily usage',
                            value: TimeFormatter.formatDuration(
                              blockedStatus.usedSeconds,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _InfoRow(
                            label: 'Daily allowance',
                            value: blockedStatus.isDailyLimitEnabled
                                ? TimeFormatter.formatDuration(
                                    blockedStatus.limitSeconds,
                                  )
                                : 'No limit',
                          ),
                          const SizedBox(height: 12),
                          _InfoRow(
                            label: 'Next available',
                            value: TimeFormatter.formatNextAvailable(
                              blockedStatus.nextAvailableEpochMs,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.home_rounded),
                      label: const Text('Return to Dashboard'),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _handleParentUnlock(context),
                    icon: const Icon(Icons.lock_open_rounded, size: 18),
                    label: const Text('Parent Unlock'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
