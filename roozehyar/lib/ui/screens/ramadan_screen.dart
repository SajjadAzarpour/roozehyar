/// «حالت رمضان» — locally-computed adhān times, سحری/افطاری categories,
/// Jalali+Hijri display, hydration window. Religious fasting is kept separate
/// from wellness fasting (spec §5.10).
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../core/ui/theme.dart';
import '../../domain/ramadan/ramadan.dart';
import '../widgets/common.dart';
import 'add_meal_screen.dart';

class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key});
  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  late PrayerMethod _method = _resolveMethod();

  PrayerMethod _resolveMethod() {
    final id = AppScope.of(context).data.profile.prayerMethod;
    return PrayerMethod.values.firstWhere((m) => m.name == id,
        orElse: () => PrayerMethod.tehran);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final p = s.data.profile;
    final today = DateTime.now();
    final times = ramadanTimes(
      date: today,
      lat: p.lat,
      lng: p.lng,
      tzOffsetHours: p.tzOffset,
      method: _method,
      fajrOffsetMin: p.fajrOffsetMin,
      maghribOffsetMin: p.maghribOffsetMin,
    );
    final now = DateTime.now();
    final fastingNow =
        now.isAfter(times.fajr) && now.isBefore(times.maghrib);
    final toIftar = times.maghrib.difference(now);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('حالت رمضان'),
        backgroundColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          Image.asset(Assets.img('ramadan_night_mosque_background'),
              fit: BoxFit.cover, opacity: AlwaysStoppedAnimation(0.35)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SoftCard(
                  child: Row(
                    children: [
                      const AppImage('ramadan_moon_lantern', height: 56),
                      const SizedBox(width: 12),
                      Expanded(
                          child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: p.ramadanActive,
                        onChanged: (v) => s.setRamadan(active: v),
                        title: const Text('فعال‌سازی',
                            style: TextStyle(fontSize: 15)),
                      )),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SoftCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                          fastingNow
                              ? 'در حال روزه‌داری — تا افطار ${Fmt.clock(toIftar)}'
                              : 'افطار/سحری — وقت آزاد برای غذا',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppTheme.goldLight)),
                      const SizedBox(height: 14),
                      _timeRow('اذان صبح (سحری تمام)', times.fajr, Icons.dark_mode),
                      _timeRow('طلوع آفتاب', times.sunrise, Icons.wb_sunny),
                      _timeRow('ظهر شرعی', times.midday, Icons.brightness_high),
                      _timeRow('اذان مغرب (افطار)', times.maghrib, Icons.nightlight),
                      const SizedBox(height: 6),
                      Text('طول روزه امروز: ${Fmt.durationFa(times.fastingLength)}',
                          style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('موقعیت و روش محاسبه (آفلاین)',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                              child: Text('عرض جغرافیایی: ${Fmt.n(p.lat.toStringAsFixed(2))}',
                                  style: const TextStyle(fontSize: 13))),
                          Expanded(
                              child: Text('طول: ${Fmt.n(p.lng.toStringAsFixed(2))}',
                                  style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final m in PrayerMethod.values)
                            ChoiceChip(
                              label: Text(m.labelFa),
                              selected: _method == m,
                              onSelected: (_) {
                                setState(() => _method = m);
                                s.setRamadan(method: m.name);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _adjRow('تنظیم اذان صبح (دقیقه)', p.fajrOffsetMin,
                          (v) => s.setRamadan(fajrAdj: v)),
                      _adjRow('تنظیم افطار (دقیقه)', p.maghribOffsetMin,
                          (v) => s.setRamadan(maghribAdj: v)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SoftCard(
                        child: Column(
                          children: [
                            const AppImage('ramadan_suhoor_platter',
                                height: 92),
                            const SizedBox(height: 6),
                            Text('سحری',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppTheme.goldLight)),
                            const Text('پروتئین، سبزی و نان سبوس‌دار',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11, height: 1.6)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SoftCard(
                        child: Column(
                          children: [
                            const AppImage('ramadan_iftari_spread',
                                height: 92),
                            const SizedBox(height: 6),
                            Text('افطاری',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppTheme.goldLight)),
                            const Text('خرما و آب، سپس غذای اصلی',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11, height: 1.6)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _log(context, MealType.sahari),
                        icon: const Icon(Icons.breakfast_dining),
                        label: const Text('ثبت سحری'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.gold,
                            foregroundColor: Colors.white),
                        onPressed: () => _log(context, MealType.iftari),
                        icon: const Icon(Icons.restaurant),
                        label: const Text('ثبت افطاری'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SoftCard(
                  child: Row(
                    children: [
                      const AppImage('ramadan_dates_water', height: 56),
                      const SizedBox(width: 12),
                      const Expanded(
                          child: Text(
                              'افطاری را با خرما و آب باز کن. برنامه روزه '
                              'سلامتی طولانی‌تر از فاصله افطار تا سحر را '
                              'توصیه نمی‌کند.',
                              style: TextStyle(fontSize: 12, height: 1.8))),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _log(BuildContext context, MealType type) {
    pushScoped(context, AddMealScreen(initialType: type));
  }

  Widget _timeRow(String label, DateTime t, IconData icon) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppTheme.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
            Text(Fmt.timeOfDay(t),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _adjRow(String label, int value, ValueChanged<int> on) {
    final c = TextEditingController(text: '$value');
    return ListTile(
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 13)),
      trailing: Text(Fmt.n('$value')),
      onTap: () async {
        final v = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(label),
            content: TextField(
                controller: c,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(signed: true)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('ثبت')),
            ],
          ),
        );
        final i = int.tryParse(v ?? '');
        if (i != null) on(i);
      },
    );
  }
}
