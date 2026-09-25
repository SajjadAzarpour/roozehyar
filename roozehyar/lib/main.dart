import 'package:flutter/material.dart';

import 'core/format.dart';
import 'core/notifications.dart';
import 'core/ui/theme.dart';
import 'state/app_state.dart';
import 'domain/vision/food_classifier.dart';
import 'domain/vision/tflite_food_classifier.dart';
import 'ui/root.dart';
import 'ui/widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Notifier.instance.init();
  final state = await AppState.boot();
  FoodClassifierDataSource.foods = () => AppState.foods;
  FoodClassifier.instance = TfliteFoodClassifier();
  Fmt.persianDigits = state.data.persianDigits;
  runApp(RoozehyarApp(state: state));
}

class RoozehyarApp extends StatefulWidget {
  const RoozehyarApp({super.key, required this.state});
  final AppState state;

  @override
  State<RoozehyarApp> createState() => _RoozehyarAppState();
}

class _RoozehyarAppState extends State<RoozehyarApp> {
  @override
  void initState() {
    super.initState();
    widget.state.addListener(_syncPrefs);
  }

  void _syncPrefs() {
    Fmt.persianDigits = widget.state.data.persianDigits;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'روزیار',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: widget.state.data.darkMode ? ThemeMode.dark : ThemeMode.light,
      darkTheme: AppTheme.dark(),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AppScope(
        state: widget.state,
        child: RootShell(state: widget.state),
      ),
    );
  }
}
