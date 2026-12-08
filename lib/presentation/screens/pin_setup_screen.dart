import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';

class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  String? _message;
  bool _isError = false;
  bool _saving = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePin() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    final controller = context.read<AppController>();
    final err = await controller.saveOrChangePin(
      currentPin: _currentCtrl.text.trim(),
      newPin: _newCtrl.text.trim(),
      confirmPin: _confirmCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      setState(() {
        _isError = true;
        _message = err;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _disablePin() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    final controller = context.read<AppController>();
    final err = await controller.disablePin(_currentCtrl.text.trim());
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      setState(() {
        _isError = true;
        _message = err;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPinEnabled = context.watch<AppController>().settings.isPinEnabled;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isPinEnabled ? 'Manage Parent PIN' : 'Create Parent PIN'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Your PIN prevents children from changing screen-time limits, sleep schedules, or granting temporary unlocks.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isPinEnabled) ...[
                    _PinInput(controller: _currentCtrl, label: 'Current PIN'),
                    const SizedBox(height: 12),
                  ],
                  _PinInput(
                    controller: _newCtrl,
                    label: isPinEnabled
                        ? 'New PIN (4–6 digits)'
                        : 'Enter PIN (4–6 digits)',
                  ),
                  const SizedBox(height: 12),
                  _PinInput(controller: _confirmCtrl, label: 'Confirm PIN'),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      style: TextStyle(
                        color: _isError ? colors.error : colors.secondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _saving ? null : _savePin,
                      child: Text(isPinEnabled ? 'Update PIN' : 'Save PIN'),
                    ),
                  ),
                  if (isPinEnabled) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _saving ? null : _disablePin,
                        child: const Text('Disable PIN Protection'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PinInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;

  const _PinInput({required this.controller, required this.label});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: true,
      maxLength: 6,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        border: const OutlineInputBorder(),
      ),
    );
  }
}
