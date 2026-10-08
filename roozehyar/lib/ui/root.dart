/// Persian RTL navigation with a dedicated meal action and preserved tabs.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ui/theme.dart';
import '../state/app_state.dart';
import 'motion.dart';
import 'widgets/common.dart';
import 'screens/add_meal_screen.dart';
import 'screens/fasting_screen.dart';
import 'screens/home_screen.dart';
import 'screens/more_screen.dart';
import 'screens/onboarding.dart';
import 'screens/progress_screen.dart';

class RootShell extends StatelessWidget {
  const RootShell({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    if (!AppScope.of(context).data.onboarded) {
      return const OnboardingFlow();
    }
    return const _MainShell();
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _index = 0;
  Timer? _clock;
  late final AnimationController _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  // Mount destinations on first visit and keep their scroll/form state.
  final List<Widget?> _pages = [const HomeScreen(), null, null, null];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startClock();
  }

  void _syncClock() {
    if (mounted) AppScope.maybeOf(context)?.refreshClock();
  }

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _syncClock());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncClock();
      _startClock();
    } else {
      _clock?.cancel();
      _clock = null;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _transition.dispose();
    super.dispose();
  }

  void _go(int index) {
    _syncClock();
    if (index == _index) return;
    Motion.navigate();
    setState(() {
      _index = index;
      _pages[index] ??= switch (index) {
        1 => const FastingScreen(),
        2 => const ProgressScreen(),
        _ => const MoreScreen(),
      };
    });
    if (Motion.reduced(context)) {
      _transition.value = 1;
    } else {
      _transition.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduced = Motion.reduced(context);
    return Scaffold(
      body: AnimatedBuilder(
        animation: _transition,
        builder: (context, child) {
          final t = reduced
              ? 1.0
              : Curves.easeOutCubic.transform(_transition.value);
          return Opacity(
            opacity: 0.6 + 0.4 * t,
            child: Transform.translate(
              offset: Offset(0, 8 * (1 - t)),
              child: child,
            ),
          );
        },
        child: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _pages.length; i++)
              TickerMode(
                enabled: i == _index,
                child: ExcludeFocus(
                  excluding: i != _index,
                  child: _pages[i] ?? const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 620),
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.emeraldDark.withValues(
                    alpha: dark ? 0.25 : 0.10,
                  ),
                  blurRadius: 24,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: dark ? const Color(0xFF182B25) : AppTheme.marble,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
                side: BorderSide(
                  color: AppTheme.goldLight.withValues(
                    alpha: dark ? 0.24 : 0.55,
                  ),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  children: [
                    _DockItem(
                      key: const ValueKey('nav-home'),
                      label: 'امروز',
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      selected: _index == 0,
                      onTap: () => _go(0),
                    ),
                    _DockItem(
                      key: const ValueKey('nav-fasting'),
                      label: 'فست من',
                      icon: Icons.nights_stay_outlined,
                      activeIcon: Icons.nights_stay_rounded,
                      selected: _index == 1,
                      onTap: () => _go(1),
                    ),
                    _DockItem(
                      key: const ValueKey('nav-add-meal'),
                      label: 'ثبت غذا',
                      icon: Icons.add_rounded,
                      primary: true,
                      onTap: () => pushScoped(context, const AddMealScreen()),
                    ),
                    _DockItem(
                      key: const ValueKey('nav-progress'),
                      label: 'پیشرفت',
                      icon: Icons.insights_outlined,
                      activeIcon: Icons.insights_rounded,
                      selected: _index == 2,
                      onTap: () => _go(2),
                    ),
                    _DockItem(
                      key: const ValueKey('nav-more'),
                      label: 'بیشتر',
                      icon: Icons.grid_view_outlined,
                      activeIcon: Icons.grid_view_rounded,
                      selected: _index == 3,
                      onTap: () => _go(3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    super.key,
    required this.label,
    required this.icon,
    this.activeIcon,
    this.selected = false,
    this.primary = false,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final bool selected;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? AppTheme.goldLight : AppTheme.emeraldDark;
    final color = selected || primary
        ? accent
        : AppTheme.secondaryText(context);
    final duration = Motion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Expanded(
      child: Semantics(
        button: true,
        selected: primary ? null : selected,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            onTap: onTap,
            excludeFromSemantics: true,
            borderRadius: BorderRadius.circular(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      width: primary ? 48 : 46,
                      height: primary ? 48 : 36,
                      decoration: BoxDecoration(
                        color: primary
                            ? accent
                            : selected
                            ? accent.withValues(alpha: dark ? 0.15 : 0.10)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(primary ? 18 : 14),
                      ),
                      child: Icon(
                        selected ? (activeIcon ?? icon) : icon,
                        color: primary
                            ? (dark ? AppTheme.ink : Colors.white)
                            : color,
                        size: primary ? 30 : 24,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: color,
                        fontSize: 11,
                        height: 1.25,
                        fontWeight: selected || primary
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
