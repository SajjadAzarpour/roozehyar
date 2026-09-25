/// Root navigation: onboarding when not completed, else the main shell with
/// RTL bottom navigation (امروز، فست من، ثبت غذا، پیشرفت، بیشتر).
library;

import 'package:flutter/material.dart';

import '../core/ui/theme.dart';
import '../state/app_state.dart';
import 'motion.dart';
import 'widgets/common.dart';
import 'screens/add_meal_screen.dart';
import 'screens/diary_screen.dart';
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
    final scope = AppScope.of(context);
    if (!scope.data.onboarded) {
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
    with SingleTickerProviderStateMixin {
  int _index = 0;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  final _pages = const [
    HomeScreen(),
    FastingScreen(),
    DiaryScreen(),
    ProgressScreen(),
    MoreScreen(),
  ];

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _go(int i) {
    // The concept treats meal capture as the central primary action. Keep the
    // diary as a real destination behind the More hub, while this destination
    // opens the existing offline meal flow without disturbing tab selection.
    if (i == 2) {
      pushScoped(context, const AddMealScreen());
      return;
    }
    if (i == _index) return;
    Motion.selection();
    setState(() => _index = i);
    _pulse.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          // Dip slightly and lift back as the tab changes.
          final t = Curves.easeOut.transform(_pulse.value);
          final scale = Motion.reduced(context) ? 1.0 : 0.985 + 0.015 * t;
          return Opacity(
            opacity: 0.75 + 0.25 * t,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: IndexedStack(index: _index, children: _pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        animationDuration: const Duration(milliseconds: 260),
        onDestinationSelected: _go,
        destinations: const [
          NavigationDestination(
            icon: AppImage(
              'nav_home_leaf',
              height: 26,
              width: 26,
              cacheWidth: 84,
              fallback: Icon(Icons.home_outlined),
            ),
            selectedIcon: AppImage(
              'nav_home_leaf',
              height: 28,
              width: 28,
              cacheWidth: 84,
              fallback: Icon(Icons.home),
            ),
            label: 'امروز',
          ),
          NavigationDestination(
            icon: Icon(Icons.dark_mode_outlined),
            selectedIcon: Icon(Icons.dark_mode),
            label: 'فست من',
          ),
          NavigationDestination(
            icon: _AddMealNavIcon(selected: false),
            selectedIcon: _AddMealNavIcon(selected: true),
            label: 'ثبت غذا',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart),
            label: 'پیشرفت',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view),
            label: 'بیشتر',
          ),
        ],
      ),
    );
  }
}

class _AddMealNavIcon extends StatelessWidget {
  const _AddMealNavIcon({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 38,
      decoration: BoxDecoration(
        color: selected
            ? AppTheme.emerald
            : AppTheme.emerald.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(18),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AppTheme.emerald.withValues(alpha: 0.24),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Icon(Icons.add, color: selected ? Colors.white : AppTheme.emerald),
    );
  }
}
