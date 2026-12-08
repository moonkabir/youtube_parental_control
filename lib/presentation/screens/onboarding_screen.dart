import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';

class _OnboardingPageData {
  final IconData icon;
  final String title;
  final String description;

  const _OnboardingPageData({
    required this.icon,
    required this.title,
    required this.description,
  });
}

const _pages = [
  _OnboardingPageData(
    icon: Icons.timer_rounded,
    title: 'Smart Foreground Tracking',
    description:
        'Tracks only active on-screen YouTube time—not background playback or screen-off time—and resets automatically at midnight.',
  ),
  _OnboardingPageData(
    icon: Icons.bedtime_rounded,
    title: 'Daily Limits & Sleep Guard',
    description:
        'Set daily allowances (15m–12h), customize limits per weekday, and block YouTube automatically during bedtime hours.',
  ),
  _OnboardingPageData(
    icon: Icons.lock_rounded,
    title: 'Parent PIN & Quick Unlocks',
    description:
        'Protect controls with a private PIN and grant 5m, 15m, 30m, or 1h temporary passes without altering your schedule.',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await context.read<AppController>().completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/permissions', arguments: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isLast = _currentPage == _pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('Skip'),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (idx) => setState(() => _currentPage = idx),
                  itemBuilder: (context, idx) {
                    final page = _pages[idx];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(32),
                          ),
                          child: Icon(page.icon, size: 60, color: colors.primary),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          page.title,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          page.description,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pages.length, (i) {
                  final active = i == _currentPage;
                  return Container(
                    width: active ? 12 : 8,
                    height: active ? 12 : 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? colors.primary : colors.surfaceContainerHighest,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () {
                    if (isLast) {
                      _finish();
                    } else {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Text(isLast ? 'Set Up Permissions' : 'Next'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
