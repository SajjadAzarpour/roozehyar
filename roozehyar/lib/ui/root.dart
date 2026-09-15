/// Root navigation: onboarding when not completed, else the main shell with
/// RTL bottom navigation (امروز، فست من، دفترچه، پیشرفت، بیشتر).
library;

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'motion.dart';
import 'widgets/common.dart';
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
      vsync: this, duration: const Duration(milliseconds: 260));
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
          final scale = Motion.reduced(context)
              ? 1.0
              : 0.985 + 0.015 * t;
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
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'امروز'),
          NavigationDestination(
              icon: Icon(Icons.dark_mode_outlined),
              selectedIcon: Icon(Icons.dark_mode),
              label: 'فست من'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'دفترچه'),
          NavigationDestination(
              icon: Icon(Icons.show_chart_outlined),
              selectedIcon: Icon(Icons.show_chart),
              label: 'پیشرفت'),
          NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view),
              label: 'بیشتر'),
        ],
      ),
    );
  }
}
