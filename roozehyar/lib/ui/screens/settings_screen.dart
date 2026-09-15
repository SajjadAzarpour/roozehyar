/// «تنظیمات» — targets editing, unit calibration, digits, theme, privacy,
/// backup/restore, full data deletion. (spec screens 29–31)
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'backup_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final p = s.data.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const DecorDivider(label: 'هدف‌های من'),
          SoftCard(
            child: Column(
              children: [
                _EditRow( 'کالری روزانه', p.goalKcal.round().toString(),
                    (v) => _setKcal(context, s, v)),
                _EditRow( 'پروتئین (گرم)',
                    p.macroTargets.protein.round().toString(),
                    (v) => _setMacro(context, s, 'p', v)),
                _EditRow( 'چربی (گرم)',
                    p.macroTargets.fat.round().toString(),
                    (v) => _setMacro(context, s, 'f', v)),
                _EditRow( 'کربوهیدرات خالص (گرم)',
                    p.macroTargets.netCarbs.round().toString(),
                    (v) => _setMacro(context, s, 'nc', v)),
                _EditRow( 'فیبر (گرم)',
                    p.macroTargets.fiber.round().toString(),
                    (v) => _setMacro(context, s, 'fb', v)),
                _EditRow( 'هدف آب (میلی‌لیتر)',
                    p.macroTargets.waterMl.round().toString(),
                    (v) => _setMacro(context, s, 'w', v)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const DecorDivider(label: 'نمایش'),
          SwitchListTile(
            value: s.data.persianDigits,
            onChanged: (v) => s.setPersianDigits(v),
            title: const Text('اعداد فارسی'),
            dense: true,
          ),
          SwitchListTile(
            value: s.data.darkMode,
            onChanged: (v) => s.setDarkMode(v),
            title: const Text('حالت شب'),
            dense: true,
          ),
          const DecorDivider(label: 'کالیبراسیون قاشق‌ها'),
          SoftCard(
            child: Column(
              children: [
                const Text('وزن قاشق‌های خودت رو تنظیم کن (گرم)',
                    style: TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                for (final u in _servingUnits)
                  ListTile(
                    dense: true,
                    title: Text(u.nameFa),
                    trailing: TextButton(
                      onPressed: () => _calibrate(context, s, u.id, u.nameFa),
                      child: Text(
                          '${Fmt.n((p.calibration[u.id] ?? u.grams).round())} g'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const DecorDivider(label: 'حریم خصوصی و داده'),
          SoftCard(
            onTap: () => pushScoped(context, const BackupScreen()),
            child: Row(
              children: [
                const AppImage('backup_lock_phone', height: 46),
                const SizedBox(width: 12),
                const Expanded(child: Text('پشتیبان‌گیری و بازیابی')),
                const Icon(Icons.chevron_left),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SoftCard(
            onTap: () => _privacyNotice(context),
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AppImage('privacy_shield_lock', height: 46),
              title: Text('حریم خصوصی'),
              subtitle: Text('اطلاعات فقط روی همین گوشی ذخیره می‌شود'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.saffron),
            onPressed: () => _erase(context, s),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('حذف کامل اطلاعات'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _calibrate(BuildContext context, AppState s, String unitId,
      String name) async {
    final c = TextEditingController(text: (s.data.profile.calibration[unitId] ?? _unitGrams(unitId)).toStringAsFixed(0));
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$name (گرم)'),
        content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('ثبت')),
        ],
      ),
    );
    final g = double.tryParse(v ?? '');
    if (g != null && g > 0) await s.calibrateUnit(unitId, g);
  }

  double _unitGrams(String id) => _servingUnits
      .firstWhere((e) => e.id == id,
          orElse: () => (id: '', nameFa: '', grams: 0))
      .grams;

  static final _servingUnits = <({String id, String nameFa, double grams})>[
    (id: 'qashogh_tea', nameFa: 'قاشق چای‌خوری', grams: 3),
    (id: 'qashogh_morabba', nameFa: 'قاشق مرباخوری', grams: 6),
    (id: 'qashogh_ghaza', nameFa: 'قاشق غذاخوری', grams: 12),
    (id: 'kafgire', nameFa: 'کفگیر', grams: 60),
    (id: 'malaqeh', nameFa: 'ملاقه', grams: 40),
    (id: 'piyaleh', nameFa: 'پیاله', grams: 220),
    (id: 'caseh', nameFa: 'کاسه', grams: 250),
    (id: 'ostokan', nameFa: 'استکان', grams: 200),
    (id: 'livân', nameFa: 'لیوان', grams: 240),
    (id: 'sekh', nameFa: 'سیخ', grams: 130),
    (id: 'boresh', nameFa: 'برش', grams: 60),
    (id: 'takah', nameFa: 'تکه', grams: 40),
    (id: 'loghmeh', nameFa: 'لقمه', grams: 30),
    (id: 'kaf_dast', nameFa: 'کف دست نان', grams: 30),
  ];

  void _privacyNotice(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حریم خصوصی'),
        content: const SingleChildScrollView(
          child: Text(
            'روزیار هیچ اطلاعاتی را از دستگاه تو خارج نمی‌کند.\n\n'
            '• هیچ سرور، حساب کاربری یا اینترنتی استفاده نمی‌شود.\n'
            '• تمام داده‌ها (غذاها، فست‌ها، وزن، حال) فقط در حافظه داخلی همین '
            'گوشی ذخیره می‌شوند.\n'
            '• فایل پشتیبان با رمز خودت رمزنگاری می‌شود (AES-256) و فقط با '
            'انتخاب خودت ساخته می‌شود.\n'
            '• هیچ ردیاب، تبلیغات یا تحلیلگر ثالثی در برنامه نیست.\n'
            '• با «حذف کامل اطلاعات» همه‌چیز برای همیشه پاک می‌شود.',
            style: TextStyle(height: 1.9, fontSize: 13),
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('باشه')),
        ],
      ),
    );
  }

  Future<void> _erase(BuildContext context, AppState s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کامل اطلاعات؟'),
        content: const Text(
            'همه غذاها، فست‌ها، وزن‌ها و تنظیمات برای همیشه پاک می‌شوند. این '
            'کار قابل بازگشت نیست.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.saffron),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف کن')),
        ],
      ),
    );
    if (ok == true) {
      await s.eraseEverything();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('همه اطلاعات پاک شد.')));
      }
    }
  }
}

Future<void> _setKcal(BuildContext context, AppState s, String v) async {
  final kcal = double.tryParse(v);
  if (kcal == null) return;
  final floor = s.data.profile.body.sex == Sex.male ? 1500.0 : 1200.0;
  final use = (kcal < floor ? floor : kcal).toDouble();
  if (kcal < floor && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('حداقل امن ${Fmt.n(floor)} کیلوکالری است.')));
  }
  final t = s.targets;
  final newTargets = MacroTargets(
      kcal: use,
      protein: t.protein,
      fat: t.fat,
      netCarbs: t.netCarbs,
      fiber: t.fiber,
      waterMl: t.waterMl);
  await s.setMacros(newTargets, use);
}

Future<void> _setMacro(BuildContext context, AppState s, String which, String v) async {
  final val = double.tryParse(v);
  if (val == null || val < 0) return;
  final t = s.targets;
  final newTargets = MacroTargets(
    kcal: t.kcal,
    protein: which == 'p' ? val : t.protein,
    fat: which == 'f' ? val : t.fat,
    netCarbs: which == 'nc' ? val : t.netCarbs,
    fiber: which == 'fb' ? val : t.fiber,
    waterMl: which == 'w' ? val : t.waterMl,
  );
  await s.setMacros(newTargets, t.kcal);
}

class _EditRow extends StatelessWidget {
  const _EditRow(this.label, this.value, this.onSubmit);
  final String label;
  final String value;
  final void Function(String) onSubmit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: Text(Fmt.num(value),
          style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: () async {
        final c = TextEditingController(text: value);
        final v = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(label),
            content: TextField(
                controller: c,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('انصراف')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, c.text),
                  child: const Text('ثبت')),
            ],
          ),
        );
        if (v != null) onSubmit(v);
      },
    );
  }
}
