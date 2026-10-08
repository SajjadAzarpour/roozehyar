import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_sounds.dart';
import '../domain/welcome/welcome_tip.dart';
import '../domain/welcome/welcome_tip_repository.dart';
import '../state/app_state.dart';
import 'motion.dart';
import 'screens/welcome_tips_screen.dart';

/// Tracks real routes so entry content can wait for an existing dialog to close.
class WelcomeRouteObserver extends NavigatorObserver {
  final List<Route<dynamic>> _routes = [];
  VoidCallback? onChanged;
  Route<dynamic>? get current => _routes.lastOrNull;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // The access gate can dispose and later recreate the app's Navigator.
    _routes.removeWhere((existing) => existing.navigator != route.navigator);
    _routes.add(route);
    onChanged?.call();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    onChanged?.call();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    onChanged?.call();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    }
    onChanged?.call();
  }
}

/// One welcome pair per entry, after onboarding and inside paid-access gating.
/// Inactive system overlays are ignored; leaving to the background marks a new
/// entry. A still-open welcome page is refreshed instead of stacking another.
class WelcomeTipsCoordinator extends StatefulWidget {
  const WelcomeTipsCoordinator({
    super.key,
    required this.state,
    required this.repository,
    required this.navigatorKey,
    required this.routeObserver,
    required this.child,
  });

  final AppState state;
  final WelcomeTipRepository repository;
  final GlobalKey<NavigatorState> navigatorKey;
  final WelcomeRouteObserver routeObserver;
  final Widget child;

  @override
  State<WelcomeTipsCoordinator> createState() => _WelcomeTipsCoordinatorState();
}

class _WelcomeTipsCoordinatorState extends State<WelcomeTipsCoordinator>
    with WidgetsBindingObserver {
  bool _foreground = true;
  bool _pendingEntry = true;
  bool _loading = false;
  bool _scheduled = false;
  int _generation = 0;
  MaterialPageRoute<void>? _tipRoute;
  ValueNotifier<WelcomeTipPair>? _pair;
  Timer? _entranceSound;

  @override
  void initState() {
    super.initState();
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    widget.state.addListener(_schedule);
    widget.state.subscription.addListener(_schedule);
    widget.routeObserver.onChanged = _schedule;
    _schedule();
  }

  @override
  void didUpdateWidget(covariant WelcomeTipsCoordinator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_schedule);
      oldWidget.state.subscription.removeListener(_schedule);
      widget.state.addListener(_schedule);
      widget.state.subscription.addListener(_schedule);
    }
    if (oldWidget.routeObserver != widget.routeObserver) {
      oldWidget.routeObserver.onChanged = null;
      widget.routeObserver.onChanged = _schedule;
    }
    if (oldWidget.state != widget.state ||
        oldWidget.repository != widget.repository) {
      _pendingEntry = true;
      _generation++;
    }
    _schedule();
  }

  bool get _eligible =>
      mounted &&
      _foreground &&
      _pendingEntry &&
      widget.state.data.onboarded &&
      widget.state.subscription.canAccess &&
      !widget.state.subscription.isBusy;

  void _schedule() {
    if (!mounted || _scheduled || _loading || !_pendingEntry) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) unawaited(_present());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _present() async {
    if (!_eligible || _loading) return;
    final navigator = widget.navigatorKey.currentState;
    final current = widget.routeObserver.current;
    if (navigator == null || current == null || current is PopupRoute) return;
    if (_tipRoute != null && !_tipRoute!.isCurrent) return;
    final generation = _generation;
    _loading = true;
    WelcomeTipPair pair;
    try {
      pair = await widget.repository.nextPair();
    } catch (_) {
      // Tip content never prevents the user from reaching the application.
      if (generation == _generation) _pendingEntry = false;
      _loading = false;
      if (generation != _generation) _schedule();
      return;
    }
    _loading = false;
    if (!_eligible ||
        generation != _generation ||
        widget.routeObserver.current is PopupRoute) {
      _schedule();
      return;
    }
    _pendingEntry = false;
    if (_tipRoute != null && _tipRoute!.isCurrent) {
      _pair!.value = pair;
      _playEntrance(_tipRoute!, generation);
      return;
    }
    final pairs = ValueNotifier(pair);
    _pair = pairs;
    late final MaterialPageRoute<void> route;
    route = MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/welcome-tips'),
      fullscreenDialog: true,
      builder: (_) => ValueListenableBuilder<WelcomeTipPair>(
        valueListenable: pairs,
        builder: (_, value, _) => WelcomeTipsScreen(
          pair: value,
          onContinue: () {
            if (route.isCurrent) {
              Motion.dismiss();
              navigator.pop();
            }
          },
        ),
      ),
    );
    _tipRoute = route;
    unawaited(
      navigator.push(route).then((_) {
        if (!mounted || _tipRoute != route) return;
        _tipRoute = null;
        _pair = null;
        _entranceSound?.cancel();
        unawaited(route.completed.then((_) => pairs.dispose()));
        _schedule();
      }),
    );
    _playEntrance(route, generation);
  }

  void _playEntrance(MaterialPageRoute<void> route, int generation) {
    _entranceSound?.cancel();
    _entranceSound = Timer(const Duration(milliseconds: 160), () {
      if (mounted &&
          _foreground &&
          route.isCurrent &&
          generation == _generation) {
        unawaited(AppSounds.instance.play(UiSound.favorite));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.paused) {
      _pendingEntry = true;
      _generation++;
    }
    if (!_foreground) _entranceSound?.cancel();
    if (_foreground) _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.state.removeListener(_schedule);
    widget.state.subscription.removeListener(_schedule);
    widget.routeObserver.onChanged = null;
    _entranceSound?.cancel();
    _pair?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
