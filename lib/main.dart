import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_config.dart';
import 'core/app_services.dart';
import 'core/app_theme.dart';
import 'data/food_repository.dart';
import 'data/meal_repository.dart';
import 'data/auth_repository.dart';
import 'data/profile_repository.dart';
import 'data/pending_profile_store.dart';
import 'viewmodels/diary_viewmodel.dart';
import 'viewmodels/food_history_viewmodel.dart';
import 'viewmodels/food_viewmodel.dart';
import 'viewmodels/onboarding_viewmodel.dart';
import 'viewmodels/profile_viewmodel.dart';
import 'viewmodels/reaction_viewmodel.dart';
import 'viewmodels/recommendation_viewmodel.dart';
import 'viewmodels/session_viewmodel.dart';
import 'views/auth_view.dart';
import 'views/configuration_error_view.dart';
import 'views/main_shell.dart';
import 'views/onboarding_view.dart';
import 'views/reset_password_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? initializationError;
  String? startupWarning;
  AppServices? services;
  if (!AppConfig.hasSupabase) {
    initializationError = AppConfig.supabaseConfigurationError;
  } else {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
      );
    } catch (error) {
      initializationError = _supabaseInitializationError(error);
    }
    if (initializationError == null) {
      PendingProfileStore pendingProfileStore;
      try {
        pendingProfileStore = await PendingProfileStore.create();
      } catch (_) {
        pendingProfileStore = PendingProfileStore.memory();
        startupWarning =
            'Secure storage is unavailable. FoodTrack can still run, but '
            'unsynced profile changes may be lost if the app closes.';
      }
      services = AppServices(
        Supabase.instance.client,
        pendingProfileStore: pendingProfileStore,
      );
    }
  }
  runApp(
    FoodTrackApp(
      services: services,
      initializationError: initializationError,
      startupWarning: startupWarning,
    ),
  );
}

String _supabaseInitializationError(Object error) {
  var details = error
      .toString()
      .replaceAll(AppConfig.supabaseUrl, '<Supabase URL>')
      .replaceAll(AppConfig.supabaseAnonKey, '<redacted key>')
      .replaceAll(RegExp(r'https?://[^\s)]+'), '<URL>')
      .replaceAll(
        RegExp(r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b'),
        '<redacted JWT>',
      )
      .replaceAll(
        RegExp(r'Bearer\s+\S+', caseSensitive: false),
        'Bearer <redacted>',
      );
  if (details.length > 240) {
    details = '${details.substring(0, 240)}...';
  }
  return 'Supabase could not be initialized '
      '(${error.runtimeType}).\n$details';
}

class FoodTrackApp extends StatelessWidget {
  const FoodTrackApp({
    super.key,
    this.services,
    this.initializationError,
    this.startupWarning,
  });

  final AppServices? services;
  final String? initializationError;
  final String? startupWarning;

  @override
  Widget build(BuildContext context) {
    final configurationError =
        initializationError ??
        (services == null
            ? 'Supabase services are not initialized. ${AppConfig.supabaseConfigurationError}'
            : null);
    if (configurationError != null) {
      return MaterialApp(
        title: 'FoodTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        themeMode: ThemeMode.light,
        home: ConfigurationErrorView(message: configurationError),
      );
    }
    return MultiProvider(
      providers: [
        Provider.value(value: services!.authRepository),
        Provider.value(value: services!.accountRepository),
        ChangeNotifierProvider(
          create: (c) => SessionViewModel(c.read<AuthRepository>()),
        ),
        Provider.value(value: services!.foodRepository),
        Provider.value(value: services!.mealRepository),
        Provider.value(value: services!.profileRepository),
        ChangeNotifierProvider(
          create: (c) => ProfileViewModel(
            c.read<ProfileRepository>(),
            services!.client,
            services!.pendingProfileStore,
          ),
        ),
        ChangeNotifierProvider(create: (_) => OnboardingViewModel()),
        ChangeNotifierProxyProvider2<
          ProfileViewModel,
          SessionViewModel,
          DiaryViewModel
        >(
          create: (c) => DiaryViewModel(
            c.read<MealRepository>(),
            c.read<FoodRepository>(),
            services!.client,
          ),
          update: (_, profile, session, diary) {
            diary!.setUserId(session.userId);
            diary.setTimezone(profile.profile.timezone);
            return diary;
          },
        ),
        ChangeNotifierProxyProvider<SessionViewModel, FoodHistoryViewModel>(
          create: (c) => FoodHistoryViewModel(
            c.read<MealRepository>(),
            c.read<FoodRepository>(),
          ),
          update: (_, session, history) {
            history!.setUserId(session.userId);
            return history;
          },
        ),
        ChangeNotifierProxyProvider<SessionViewModel, FoodViewModel>(
          create: (c) => FoodViewModel(c.read<FoodRepository>()),
          update: (_, session, foods) {
            foods!.setUserId(session.userId);
            return foods;
          },
        ),
        ChangeNotifierProxyProvider<SessionViewModel, ReactionViewModel>(
          create: (c) => ReactionViewModel(c.read<FoodRepository>()),
          update: (_, session, reactions) {
            reactions!.setUserId(session.userId);
            return reactions;
          },
        ),
        ChangeNotifierProxyProvider3<
          ProfileViewModel,
          DiaryViewModel,
          SessionViewModel,
          RecommendationViewModel
        >(
          create: (c) => RecommendationViewModel(
            c.read<FoodRepository>(),
            services!.client,
          ),
          update: (_, profile, diary, session, recommendations) {
            recommendations!.setUserId(session.userId);
            recommendations.generate(profile.profile, diary);
            return recommendations;
          },
        ),
      ],
      child: MaterialApp(
        title: 'FoodTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        themeMode: ThemeMode.light,
        home: _StartupNotice(
          message: startupWarning,
          child: const _ProfileSaveLifecycle(child: _Root()),
        ),
      ),
    );
  }
}

class _StartupNotice extends StatefulWidget {
  const _StartupNotice({required this.message, required this.child});

  final String? message;
  final Widget child;

  @override
  State<_StartupNotice> createState() => _StartupNoticeState();
}

class _StartupNoticeState extends State<_StartupNotice> {
  bool _noticeScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final message = widget.message;
    if (message == null || _noticeScheduled) return;
    _noticeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 10),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ProfileSaveLifecycle extends StatefulWidget {
  const _ProfileSaveLifecycle({required this.child});
  final Widget child;

  @override
  State<_ProfileSaveLifecycle> createState() => _ProfileSaveLifecycleState();
}

class _ProfileSaveLifecycleState extends State<_ProfileSaveLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<ProfileViewModel>().onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shows onboarding until the profile is completed, then the main app.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionViewModel>();
    if (session.showPasswordRecovery) return const ResetPasswordView();
    if (!session.signedIn) return const AuthView();
    final profile = context.watch<ProfileViewModel>();
    if (profile.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (profile.loadState == ProfileLoadState.failed) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 40),
                const SizedBox(height: 12),
                Text(profile.loadError!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => profile.load(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return profile.onboarded ? const MainShell() : const OnboardingView();
  }
}
