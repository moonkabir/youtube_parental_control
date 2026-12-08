import 'package:flutter/material.dart';
import 'package:youtube_parental_control/domain/models/temporary_unlock.dart';

Future<UnlockDuration?> showTemporaryUnlockDialog(BuildContext context) {
  return showDialog<UnlockDuration>(
    context: context,
    builder: (_) => const _TemporaryUnlockDialog(),
  );
}

class _TemporaryUnlockDialog extends StatefulWidget {
  const _TemporaryUnlockDialog();

  @override
  State<_TemporaryUnlockDialog> createState() => _TemporaryUnlockDialogState();
}

class _TemporaryUnlockDialogState extends State<_TemporaryUnlockDialog> {
  UnlockDuration _selected = UnlockDuration.fifteenMinutes;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Temporary YouTube Unlock'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Grant temporary access without modifying daily limits or sleep hours.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          ...UnlockDuration.values.map((duration) {
            return RadioListTile<UnlockDuration>(
              value: duration,
              groupValue: _selected,
              onChanged: (v) {
                if (v != null) setState(() => _selected = v);
              },
              title: Text(duration.label),
              contentPadding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            );
          }),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('Unlock Now'),
        ),
      ],
    );
  }
}
