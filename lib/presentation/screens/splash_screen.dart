import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final controller = context.read<AppController>();
    await controller.initialize();
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    if (!controller.onboardingCompleted) {
      Navigator.of(context).pushReplacementNamed('/onboarding');
    } else if (!controller.permissionStatus.allRequiredGranted) {
      Navigator.of(context).pushReplacementNamed('/permissions', arguments: false);
    } else {
      Navigator.of(context).pushReplacementNamed('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.shield_rounded, size: 52, color: colors.primary),
              ),
              const SizedBox(height: 20),
              Text(
                'YouTube Parental Control',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Healthy screen-time habits for your family',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
