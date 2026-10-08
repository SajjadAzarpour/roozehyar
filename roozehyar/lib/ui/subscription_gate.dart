import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/subscription/subscription_access.dart';
import 'screens/subscription_screen.dart';

/// Sits above the application's Navigator, so expiry also closes access to
/// pushed routes, dialogs and sheets. The user's data is retained underneath.
class SubscriptionGate extends StatefulWidget {
  const SubscriptionGate({
    super.key,
    required this.access,
    required this.child,
  });

  final SubscriptionAccess access;
  final Widget child;

  @override
  State<SubscriptionGate> createState() => _SubscriptionGateState();
}

class _SubscriptionGateState extends State<SubscriptionGate>
    with WidgetsBindingObserver {
  Timer? _clock;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.access.refreshClock();
    widget.access.addListener(_changed);
    _scheduleClock();
    unawaited(widget.access.refreshBilling());
  }

  @override
  void didUpdateWidget(covariant SubscriptionGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.access != widget.access) {
      oldWidget.access.removeListener(_changed);
      widget.access.refreshClock();
      widget.access.addListener(_changed);
      _scheduleClock();
      unawaited(widget.access.refreshBilling());
    }
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    _scheduleClock();
  }

  void _scheduleClock() {
    _clock?.cancel();
    if (!_foreground) return;
    var delay = const Duration(minutes: 1);
    final expiry = widget.access.isTrial
        ? widget.access.trialEndsAt
        : widget.access.expiresAt;
    if (widget.access.canAccess && expiry != null) {
      final untilExpiry = expiry.difference(widget.access.currentTimeUtc);
      if (untilExpiry < delay) delay = untilExpiry;
    }
    if (delay <= Duration.zero) delay = const Duration(milliseconds: 1);
    _clock = Timer(delay, () {
      widget.access.refreshClock();
      _scheduleClock();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    widget.access.refreshClock(persist: true);
    _scheduleClock();
    if (_foreground) unawaited(widget.access.refreshBilling());
  }

  @override
  void dispose() {
    _clock?.cancel();
    widget.access.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.access.canAccess) return widget.child;
    // A separate navigator gives the wall normal Material routing facilities
    // without exposing any route that was opened before the trial expired.
    return Navigator(
      key: const ValueKey('subscription-wall-navigator'),
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => SubscriptionScreen(access: widget.access, locked: true),
      ),
    );
  }
}
