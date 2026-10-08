import 'package:flutter/material.dart';

import 'core/format.dart';
import 'core/app_sounds.dart';
import 'core/app_music.dart';
import 'core/notifications.dart';
import 'core/ui/theme.dart';
import 'state/app_state.dart';
import 'domain/vision/food_classifier.dart';
import 'domain/vision/tflite_food_classifier.dart';
import 'domain/subscription/subscription_access.dart';
import 'domain/welcome/welcome_tip.dart';
import 'domain/welcome/welcome_tip_repository.dart';
import 'ui/root.dart';
import 'ui/subscription_gate.dart';
import 'ui/welcome_tips_coordinator.dart';
import 'ui/widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final access = await SubscriptionAccess.boot();
  await Notifier.instance.init();
  final state = await AppState.boot(subscription: access);
  WelcomeTipRepository? welcomeTips;
  try {
    welcomeTips = WelcomeTipRepository(catalog: await WelcomeTipCatalog.load());
  } catch (_) {
    // A damaged optional content asset must not prevent access to saved data.
    debugPrint('Welcome tip content could not be loaded.');
  }
  FoodClassifierDataSource.foods = () => AppState.foods;
  FoodClassifier.instance = TfliteFoodClassifier();
  Fmt.persianDigits = state.data.persianDigits;
  runApp(RoozehyarApp(state: state, welcomeTips: welcomeTips));
}

class RoozehyarApp extends StatefulWidget {
  const RoozehyarApp({super.key, required this.state, this.welcomeTips});
  final AppState state;
  // Entry content is preloaded by main; isolated preview hosts may omit it.
  final WelcomeTipRepository? welcomeTips;

  @override
  State<RoozehyarApp> createState() => _RoozehyarAppState();
}

class _RoozehyarAppState extends State<RoozehyarApp> {
  late bool _darkMode;
  late bool _persianDigits;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _welcomeRoutes = WelcomeRouteObserver();

  @override
  void initState() {
    super.initState();
    _readPrefs();
    AppSounds.instance.attach(enabled: widget.state.data.soundEnabled);
    AppMusic.instance.attach(
      enabled: widget.state.data.musicEnabled,
      trackId: widget.state.data.musicTrackId,
      volume: widget.state.data.musicVolume,
    );
    widget.state.addListener(_syncPrefs);
  }

  void _readPrefs() {
    _darkMode = widget.state.data.darkMode;
    _persianDigits = widget.state.data.persianDigits;
    Fmt.persianDigits = _persianDigits;
    AppSounds.instance.configure(enabled: widget.state.data.soundEnabled);
    _syncMusic();
  }

  @override
  void didUpdateWidget(covariant RoozehyarApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_syncPrefs);
      widget.state.addListener(_syncPrefs);
      _readPrefs();
    }
  }

  void _syncPrefs() {
    AppSounds.instance.configure(enabled: widget.state.data.soundEnabled);
    _syncMusic();
    // Timer/data changes already reach screens through AppScope. Only rebuild
    // MaterialApp when a global visual preference actually changes.
    if (_darkMode != widget.state.data.darkMode ||
        _persianDigits != widget.state.data.persianDigits) {
      if (mounted) setState(_readPrefs);
    }
  }

  void _syncMusic() {
    final data = widget.state.data;
    AppMusic.instance.configure(
      enabled: data.musicEnabled,
      trackId: data.musicTrackId,
      volume: data.musicVolume,
    );
  }

  @override
  void dispose() {
    widget.state.removeListener(_syncPrefs);
    AppSounds.instance.detach();
    AppMusic.instance.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'فستینو',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      navigatorObservers: [_welcomeRoutes],
      theme: AppTheme.light(),
      themeMode: widget.state.data.darkMode ? ThemeMode.dark : ThemeMode.light,
      darkTheme: AppTheme.dark(),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: AppScope(
          state: widget.state,
          child: SubscriptionGate(
            access: widget.state.subscription,
            child: widget.welcomeTips == null
                ? child ?? const SizedBox.shrink()
                : WelcomeTipsCoordinator(
                    state: widget.state,
                    repository: widget.welcomeTips!,
                    navigatorKey: _navigatorKey,
                    routeObserver: _welcomeRoutes,
                    child: child ?? const SizedBox.shrink(),
                  ),
          ),
        ),
      ),
      home: AppScope(
        state: widget.state,
        child: RootShell(state: widget.state),
      ),
    );
  }
}
