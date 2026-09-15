/// «حال امروز من» — wellbeing check-in (spec screen 24).
library;

import 'package:flutter/material.dart';

import '../../core/jalali/jalali.dart';
import '../../data/models.dart';
import '../../domain/safety/safety.dart';
import '../widgets/common.dart';

class WellbeingScreen extends StatefulWidget {
  const WellbeingScreen({super.key});
  @override
  State<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends State<WellbeingScreen> {
  int? hunger;
  int? energy;
  int? mood;
  int? sleep;
  bool headache = false, dizziness = false, weakness = false;
  final _note = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      final w = AppScope.of(context).wellbeingFor(todayKey());
      if (w != null) {
        hunger = w.hunger;
        energy = w.energy;
        mood = w.mood;
        sleep = w.sleepQuality;
        headache = w.headache;
        dizziness = w.dizziness;
        weakness = w.weakness;
        _note.text = w.note ?? '';
      }
    }
  }

  bool _loaded = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (hunger == null || energy == null || mood == null || sleep == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('همه موارد را کامل کن.')));
      return;
    }
    await AppScope.of(context).logWellbeing(WellbeingEntry(
      dateKey: todayKey(),
      hunger: hunger!,
      energy: energy!,
      mood: mood!,
      sleepQuality: sleep!,
      headache: headache,
      dizziness: dizziness,
      weakness: weakness,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ));
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('حال امروز من — ${JalaliDate.today().monthName}')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(
              child: AppImage('wellbeing_mood_orbs', height: 130)),
          _group('میزان گرسنگی', hunger, (v) => setState(() => hunger = v),
              ['خیلی', 'زیاد', 'معمولی', 'کم', 'نیست']),
          _group('سطح انرژی', energy, (v) => setState(() => energy = v),
              ['بی‌حال', 'کم', 'معمولی', 'خوب', 'عالی']),
          _group('خلق‌وخو', mood, (v) => setState(() => mood = v),
              ['بد', 'ضعیف', 'معمولی', 'خوب', 'عالی']),
          _group('کیفیت خواب', sleep, (v) => setState(() => sleep = v),
              ['خیلی بد', 'بد', 'معمولی', 'خوب', 'عالی']),
          const DecorDivider(label: 'علائم'),
          SwitchListTile(value: headache, onChanged: (v) => setState(() => headache = v), title: const Text('سردرد'), dense: true),
          SwitchListTile(value: dizziness, onChanged: (v) => setState(() => dizziness = v), title: const Text('سرگیجه'), dense: true),
          SwitchListTile(value: weakness, onChanged: (v) => setState(() => weakness = v), title: const Text('ضعف'), dense: true),
          const SizedBox(height: 10),
          TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'یادداشت (اختیاری)')),
          const SizedBox(height: 12),
          Text(SafetyCopy.notice,
              style: const TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('ثبت')),
        ],
      ),
    );
  }

  Widget _group(String label, int? value, ValueChanged<int> on, List<String> names) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < 5; i++)
                ChoiceChip(
                  label: Text(names[i]),
                  selected: (value ?? -1) == i + 1,
                  onSelected: (_) => on(i + 1),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
