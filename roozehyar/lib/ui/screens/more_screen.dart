/// «بیشتر» — feature hub: برنامه هفته، لیست خرید، یادگیری، رمضان، ماموریت،
/// تنظیمات و ابزارهای آفلاین.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../widgets/common.dart';
import 'learning_screen.dart';
import 'missions_screen.dart';
import 'recipes_screen.dart';
import 'plan_screen.dart';
import 'ramadan_screen.dart';
import 'settings_screen.dart';
import 'diary_screen.dart';
import 'custom_food_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final entries = <({String icon, String title, String sub, Widget page})>[
      (
        icon: 'macro_nutrition_symbols',
        title: 'دفترچه غذایی',
        sub: 'مرور وعده‌ها و کالری روزهای قبل',
        page: const DiaryScreen(),
      ),
      (
        icon: 'grocery_basket',
        title: 'برنامه هفته و لیست خرید',
        sub: 'برنامه غذایی هفتگی با لیست خرید ایرانی',
        page: const PlanScreen(),
      ),
      (
        icon: 'custom_recipe_persian_pot',
        title: 'دستور غذای من',
        sub: 'غذاهای ترکیبی خانگی با محاسبه پرس',
        page: const RecipesScreen(),
      ),
      (
        icon: 'custom_recipe_persian_pot',
        title: 'غذاهای من',
        sub: 'ویرایش غذاهای سفارشی و محصولات بارکدی',
        page: const UserFoodsScreen(),
      ),
      (
        icon: 'garden_stage_${s.gardenStage}',
        title: 'ماموریت‌ها و جوایز',
        sub: 'پیشرفت باغبان: مرحله ${Fmt.n(s.gardenStage + 1)}',
        page: const MissionsScreen(),
      ),
      (
        icon: 'ramadan_moon_lantern',
        title: 'حالت رمضان',
        sub: s.data.profile.ramadanActive
            ? 'فعال — اوقات محلی'
            : 'محاسبه آفلاین اذان و افطار',
        page: const RamadanScreen(),
      ),
      (
        icon: 'learning_open_book_keto',
        title: 'یادگیری',
        sub: 'درس‌های کوتاه درباره فست و کیتو',
        page: const LearningScreen(),
      ),
      (
        icon: 'settings_gear_sun',
        title: 'تنظیمات',
        sub: 'هدف‌ها، واحدها، پوسته',
        page: const SettingsScreen(),
      ),
    ];
    return Scaffold(
      appBar: PersianAppBar(
        title: 'بیشتر',
        subtitle: 'ابزارها، برنامه هفتگی و تنظیمات',
      ),
      body: ConceptBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const ConceptHero(
              asset: 'settings_gear_sun',
              title: 'فضای شخصی تو',
              subtitle:
                  'برنامه، یادگیری، رمضان و ابزارهای آفلاین را یک‌جا مدیریت کن.',
              height: 220,
            ),
            const SizedBox(height: 8),
            for (final e in entries)
              SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                onTap: () => pushScoped(context, e.page),
                child: Row(
                  children: [
                    AppImage(e.icon, height: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            e.sub,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_left),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            SoftCard(
              child: Row(
                children: [
                  const AppImage('offline_pantry_cabinet', height: 44),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'این برنامه کاملاً آفلاین کار می‌کند. هیچ اکانت، سرور یا '
                      'اینترنت لازم نیست.',
                      style: TextStyle(fontSize: 12, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
