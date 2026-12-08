import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_parental_control/data/security/pin_security_service.dart';

Future<bool> showPinPromptDialog(
  BuildContext context, {
  required Future<PinVerificationResult> Function(String pin) onVerify,
  String title = 'Enter Parent PIN',
  String subtitle = 'Enter your 4–6 digit parent PIN to continue.',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _PinPromptDialog(
      title: title,
      subtitle: subtitle,
      onVerify: onVerify,
    ),
  );
  return result ?? false;
}

class _PinPromptDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final Future<PinVerificationResult> Function(String pin) onVerify;

  const _PinPromptDialog({
    required this.title,
    required this.subtitle,
    required this.onVerify,
  });

  @override
  State<_PinPromptDialog> createState() => _PinPromptDialogState();
}

class _PinPromptDialogState extends State<_PinPromptDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _controller.text.trim();
    if (pin.length < 4 || pin.length > 6) return;
    setState(() {
      _checking = true;
      _error = null;
    });

    final res = await widget.onVerify(pin);
    if (!mounted) return;

    if (res is PinVerified || res is PinNotConfigured) {
      Navigator.of(context).pop(true);
    } else if (res is PinIncorrect) {
      setState(() {
        _checking = false;
        _error = 'Incorrect PIN. ${res.remainingAttempts} attempts left.';
      });
    } else if (res is PinLockedOut) {
      setState(() {
        _checking = false;
        _error = 'Too many attempts. Try again in ${res.remainingSeconds}s.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Parent PIN',
              counterText: '',
              border: const OutlineInputBorder(),
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: (!_checking && _controller.text.length >= 4) ? _submit : null,
          child: Text(_checking ? 'Checking...' : 'Unlock'),
        ),
      ],
    );
  }
}
