/// End-of-fast check-in: hunger / energy / mood / sleep + symptom toggles.
/// Records "why a fast ended early" without judgment (spec §5.2).
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../domain/fasting/fasting.dart';
import '../widgets/common.dart';

class FastCheckinScreen extends StatefulWidget {
  const FastCheckinScreen({super.key});
  @override
  State<FastCheckinScreen> createState() => _FastCheckinScreenState();
}

class _FastCheckinScreenState extends State<FastCheckinScreen> {
  int hunger = 3, energy = 3, mood = 3, sleep = 3;
  bool headache = false, dizziness = false, weakness = false;

  static const _labels = {
    'hunger': 'میزان گرسنگی',
    'energy': 'سطح انرژی',
    'mood': 'خلق‌وخو',
    'sleep': 'کیفیت خواب',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'حال آخر فست',
        subtitle: 'بدون قضاوت — فقط برای خودت',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_fasting',
        decorationAsset: 'page_decor_fasting',
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Center(child: AppImage('hunger_bowl_slider', height: 110)),
            const SizedBox(height: 8),
            _slider('hunger', 5, hunger, (v) => setState(() => hunger = v)),
            _slider('energy', 5, energy, (v) => setState(() => energy = v)),
            _slider('mood', 5, mood, (v) => setState(() => mood = v)),
            _slider('sleep', 5, sleep, (v) => setState(() => sleep = v)),
            const SizedBox(height: 8),
            const Text('علائم', style: TextStyle(fontWeight: FontWeight.w600)),
            SwitchListTile(
              value: headache,
              onChanged: (v) => setState(() => headache = v),
              title: const Text('سردرد'),
              dense: true,
            ),
            SwitchListTile(
              value: dizziness,
              onChanged: (v) => setState(() => dizziness = v),
              title: const Text('سرگیجه'),
              dense: true,
            ),
            SwitchListTile(
              value: weakness,
              onChanged: (v) => setState(() => weakness = v),
              title: const Text('ضعف'),
              dense: true,
            ),
            const SizedBox(height: 6),
            Text(
              CheckIn.safetyMessageFa,
              style: const TextStyle(fontSize: 12, height: 1.6),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                CheckIn(
                  hunger: hunger,
                  energy: energy,
                  mood: mood,
                  sleepQuality: sleep,
                  headache: headache,
                  dizziness: dizziness,
                  weakness: weakness,
                ),
              ),
              child: const Text('ثبت و پایان'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slider(String key, int max, int value, ValueChanged<int> on) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_labels[key]!, style: const TextStyle(fontSize: 13)),
        Row(
          children: [
            Expanded(
              child: Slider(
                min: 1,
                max: max.toDouble(),
                divisions: max - 1,
                value: value.toDouble(),
                label: Fmt.n(value),
                onChanged: (v) => on(v.round()),
              ),
            ),
            Text(
              '${Fmt.n(value)} از ${Fmt.n(max)}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }
}
