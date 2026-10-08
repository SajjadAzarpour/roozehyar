# Asset completeness audit

Second-pass audit of all 32 concept screens in `IRANIAN_OFFLINE_FASTING_KETO_UI_CONCEPTS`.

The source folder contains visual concept PNGs only; their Persian copy, medical guidance, numbers, and UI structure were treated as design references, not as generation instructions. The final pack contains 71 reusable assets: 60 transparent PNGs (including five page overlays), 3 opaque PNGs, and eight optimized page-scene JPEGs.

## Screen coverage

| Screens | Covered graphic assets |
|---|---|
| 01 Welcome | `page_scene_dashboard`, `persian_garden_archway_background`, `welcome_keto_feast_hero`, `app_icon_crescent_bowl`, `gold_sparkle_particles`, `jasmine_leaf_vine`, `tile_ornament_corner` |
| 02 Goal selection | `page_scene_dashboard`, `goal_weight_scale`, `goal_balance_stones`, `goal_sprout_bowl` |
| 03 Health safety | `page_scene_features`, `health_shield_heart`, `health_condition_icon_set` |
| 04 Personal plan | `page_scene_dashboard`, `fasting_start_phases_clock`, `macro_nutrition_symbols` |
| 05 Today dashboard | `page_scene_dashboard`, `page_decor_shared`, `fasting_timer_crescent_clock`, `macro_nutrition_symbols`, `today_energy_orb`, `joojeh_kabab_plate` |
| 06 Fasting timer | `page_scene_fasting`, `page_decor_shared`, `page_decor_fasting`, `fasting_timer_crescent_clock`, `herbal_tea_glass` |
| 07 Start fast | `page_scene_fasting`, `page_decor_fasting`, `fasting_start_phases_clock` |
| 08 End fast | `page_scene_fasting`, `page_decor_fasting`, `fasting_end_sunrise_crescent`, `wellbeing_mood_orbs`, `hunger_bowl_slider` |
| 09 Food diary | `page_scene_food`, `page_decor_food`, `empty_meal_cloche`, `saffron_rice_stew_platter`, `ghormeh_sabzi_bowl`, `mast_o_khiar_bowl`, `macro_nutrition_symbols` |
| 10 Add meal | `page_scene_food`, `page_decor_food`, `keto_egg_avocado_walnut_bowl`, `voice_microphone_herbs`, `barcode_scanner_yogurt_cup`, `photo_food_recognition_camera` |
| 11 Food search | `page_scene_food`, `page_decor_food`, `ghormeh_sabzi_bowl`, `recipe_ingredients_cluster`, `macro_nutrition_symbols` |
| 12 Voice entry | `voice_microphone_herbs` |
| 13 Barcode scan | `barcode_scanner_yogurt_cup` |
| 14 Photo recognition | `photo_food_recognition_camera`, `saffron_rice_stew_platter` |
| 15 Food details | `page_scene_food`, `page_decor_food`, `ghormeh_sabzi_bowl`, `macro_nutrition_symbols` |
| 16 Portion editor | `page_scene_food`, `serving_ladle_stew` |
| 17 Custom recipe | `page_scene_food`, `page_decor_food`, `custom_recipe_persian_pot`, `recipe_ingredients_cluster` |
| 18 Daily report | `page_scene_food`, `page_decor_food`, `macro_nutrition_symbols`, `jasmine_leaf_vine`, `persian_divider_flourish` |
| 19 Meal suggestion | `page_scene_food`, `page_decor_food`, `joojeh_kabab_plate`, `greek_salad_bowl`, `salmon_salad_plate`, `vegetable_omelet_plate` |
| 20 Weekly meal plan | `page_scene_food`, `page_decor_food`, `keto_egg_avocado_walnut_bowl`, `ghormeh_sabzi_bowl`, `mast_o_khiar_bowl`, `joojeh_kabab_plate` |
| 21 Shopping list | `page_scene_food`, `page_decor_food`, `grocery_basket`, `shopping_ingredient_mini_set` |
| 22 Progress | `page_scene_progress`, `page_decor_growth`, `progress_path_plant_steps`, `progress_jasmine_planter` |
| 23 Body measurements | `page_scene_progress`, `page_decor_growth`, `leaf_person_silhouette` |
| 24 Wellbeing | `page_scene_wellbeing`, `page_decor_wellbeing`, `wellbeing_mood_orbs`, `hunger_bowl_slider`, `energy_saffron_lightning`, `sleep_moon_cloud`, `today_energy_orb` |
| 25 Missions | `page_scene_missions`, `page_decor_growth`, `missions_garden_steps`, `cute_pebble_mascot`, `learning_open_book_keto`, `reward_chest`, `reward_leaf_coin` |
| 26 Rewards | `page_scene_missions`, `reward_chest`, `reward_avatar_set`, `reward_scene_card_set` |
| 27 Learning | `page_scene_learning`, `page_decor_shared`, `learning_open_book_keto`, `learning_hourglass`, `health_shield_heart`, `goal_weight_scale` |
| 28 Ramadan | `ramadan_night_mosque_background`, `ramadan_moon_lantern`, `ramadan_dates_water`, `learning_hourglass` |
| 29 Backup / restore | `page_scene_features`, `backup_lock_phone` |
| 30 Privacy | `page_scene_features`, `privacy_shield_lock` |
| 31 Settings | `page_scene_features`, `settings_gear_sun` |
| 32 Offline data | `page_scene_features`, `offline_pantry_cabinet` |

## Intentionally implementation-owned

Keep these as editable UI/vector assets so localization, RTL layout, accessibility, scaling, and state changes remain reliable:

- Persian copy, numbers, dates, nutrition values, and warnings
- Cards, buttons, rows, tabs, bottom navigation, search fields, and form controls
- Charts, progress rings, timelines, sliders, switches, radio buttons, and checkboxes
- Small standard glyphs such as calendar, globe, bell, lock, fingerprint, eye-off, trash, file/PDF/CSV, target, calculator, and arrows

## Validation

- 71 files present under the five asset folders: 63 PNG and 8 JPEG.
- 60 PNG files have transparent backgrounds and are suitable as cutouts.
- 3 PNGs are intentionally opaque: `app_icon_crescent_bowl.png`, `persian_garden_archway_background.png`, and `ramadan_night_mosque_background.png`.
- Eight optimized JPEG page scenes add fuller, concept-specific visual backgrounds while retaining clear center space for UI.
- New gap assets were visually inspected after generation and copied into the workspace.
- The three pack assets previously missing from the Flutter asset directory (`backup_lock_phone`, `reward_avatar_set`, `reward_scene_card_set`) are now copied there and used on the settings and missions screens.
- No generated asset contains required app copy or numbers; all text remains editable.
