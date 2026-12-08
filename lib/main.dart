import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_parental_control/domain/models/restriction_status.dart';
import 'package:youtube_parental_control/presentation/screens/app_settings_screen.dart';
import 'package:youtube_parental_control/presentation/screens/blocking_screen.dart';
import 'package:youtube_parental_control/presentation/screens/dashboard_screen.dart';
import 'package:youtube_parental_control/presentation/screens/onboarding_screen.dart';
import 'package:youtube_parental_control/presentation/screens/permission_setup_screen.dart';
import 'package:youtube_parental_control/presentation/screens/pin_setup_screen.dart';
import 'package:youtube_parental_control/presentation/screens/screen_time_settings_screen.dart';
import 'package:youtube_parental_control/presentation/screens/sleep_schedule_settings_screen.dart';
import 'package:youtube_parental_control/presentation/screens/splash_screen.dart';
import 'package:youtube_parental_control/presentation/screens/usage_statistics_screen.dart';
import 'package:youtube_parental_control/presentation/state/app_controller.dart';
import 'package:youtube_parental_control/presentation/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppController(),
      child: const YouTubeParentalControlApp(),
    ),
  );
}

class YouTubeParentalControlApp extends StatelessWidget {
  const YouTubeParentalControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<AppController, ThemeMode>(
      (c) => c.themeMode,
    );

    return MaterialApp(
      title: 'YouTube Parental Control',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      initialRoute: '/',
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/':
            return MaterialPageRoute(builder: (_) => const SplashScreen());
          case '/onboarding':
            return MaterialPageRoute(builder: (_) => const OnboardingScreen());
          case '/permissions':
            final canBack = (settings.arguments as bool?) ?? false;
            return MaterialPageRoute(
              builder: (_) => PermissionSetupScreen(canNavigateBack: canBack),
            );
          case '/dashboard':
            return MaterialPageRoute(builder: (_) => const DashboardScreen());
          case '/statistics':
            return MaterialPageRoute(
              builder: (_) => const UsageStatisticsScreen(),
            );
          case '/screen_time':
            return MaterialPageRoute(
              builder: (_) => const ScreenTimeSettingsScreen(),
            );
          case '/sleep_schedule':
            return MaterialPageRoute(
              builder: (_) => const SleepScheduleSettingsScreen(),
            );
          case '/pin_setup':
            return MaterialPageRoute(builder: (_) => const PinSetupScreen());
          case '/settings':
            return MaterialPageRoute(builder: (_) => const AppSettingsScreen());
          case '/blocking':
            final blocked = settings.arguments as RestrictionBlocked?;
            return MaterialPageRoute(
              builder: (_) => BlockingScreen(
                blockedStatus: blocked ??
                    RestrictionBlocked(
                      reason: BlockReason.dailyLimitReached,
                      usedSeconds: 0,
                      limitSeconds: 360 * 60,
                      isDailyLimitEnabled: true,
                      nextAvailableEpochMs:
                          DateTime.now().millisecondsSinceEpoch + 3600000,
                    ),
              ),
            );
          default:
            return MaterialPageRoute(builder: (_) => const DashboardScreen());
        }
      },
    );
  }
}
