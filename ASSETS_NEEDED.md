# Image assets to generate (for Codex)

> **Status (2026-09-25):** all Group A food tiles and Group B decoration keys
> below have been generated and wired. The *current* list of missing images —
> 153 new food thumbnails from the v1.1.0 dataset expansion plus 2 reward
> garden-theme overlays — is generated at
> `C:\Users\PC\Desktop\roozehyar_images_needed.md` (regenerate it from
> `assets/data/foods/*.json` if the dataset changes). `backup_lock_phone.png`
> was removed together with the backup feature. The reference lists below are
> kept for history only.

This file lists every image the Roozehyar app should use to visually match the
design concepts in `IRANIAN_OFFLINE_FASTING_KETO_UI_CONCEPTS`. Three groups:

1. **Already generated & wired** — no action needed (reference at the end).
2. **Food thumbnails** — one small square cutout per Iranian food in the local
   database that currently has **no** image. These are the biggest visual gap:
   the food diary, add-meal list, suggestions, and search rows should all show
   a real dish photo like the concepts (screens 9, 10, 11, 15, 19, 20) instead
   of a generic macro symbol.
3. **UI / decoration & scene images** — a short list that makes the shell
   (arch header, onboarding, missions garden, progress path, rewards,
   wellbeing, ramadan) match the premium editorial look of the concepts.

## Style requirements (apply to ALL generated images)

- Transparent-background PNG, square 512×512 for food, portrait 1024×1024 for
  scenes. Center the object, small even margin, no text, no numbers, no UI chrome.
- Soft premium editorial lighting on warm cream base; deep emerald / teal
  enamel, cobalt Persian-tile accents, brushed-gold trim, restrained sparkle,
  jasmine/leaf foliage, saffron-red accents (matches `GRAPHIC_ASSETS/README.md`).
- Food must look Iranian-keto realistic: served in simple ceramic/metal dishes,
  visible protein + fat, no sugary garnish, appetizing but honest portions.
- No embedded Persian text (keeps copy editable + RTL-safe).
- Save output into `roozehyar/assets/img/` with the EXACT filenames below
  (these are what the code already references once wired).
- Keep each file under ~250 KB (8-bit PNG) — 135 food tiles inflate APK size;
  if many are added, switch food DB to load lazily by folder.

## Group A — Food thumbnails (NOT yet generated; currently fall back to a symbol)

Each row: suggested filename · Persian food name (already present in
`lib/data/food_db.dart`; wiring a `image: '<name>'` per entry is a one-line edit
after generation).

| # | File | Food (fa) |
|---|------|-----------|
| 1 | `food_nan_sangak.png` | نان سنگک |
| 2 | `food_nan_barbari.png` | نان بربری |
| 3 | `food_nan_taftoon.png` | نان تافتون |
| 4 | `food_nan_lavash.png` | نان لواش |
| 5 | `food_nan_fantari.png` | نان فانتزی |
| 6 | `food_nan_jaw.png` | نان جو |
| 7 | `food_chelo.png` | چلو (برنج سفید پخته) |
| 8 | `food_kateh.png` | کته |
| 9 | `food_tahdig.png` | ته‌دیگ |
| 10 | `food_zereshk_polo.png` | زرشک‌پلو |
| 11 | `food_adass_polo.png` | عدس‌پلو |
| 12 | `food_loobia_polo.png` | لوبیاپلو |
| 13 | `food_baghali_polo.png` | باقالی‌پلو |
| 14 | `food_sabzi_polo.png` | سبزی‌پلو |
| 15 | `food_halim.png` | حلیم بادمجان |
| 16 | `food_halim_gandom.png` | حلیم گندم |
| 17 | `food_gheimeh.png` | خورش قیمه |
| 18 | `food_gheimeh_bademjan.png` | قیمه بادمجان |
| 19 | `food_fesenan.png` | فسنجان |
| 20 | `food_karafs.png` | خورش کرفس |
| 21 | `food_aloo_bahar.png` | خورش آلبالو |
| 22 | `food_sir_gholme.png` | سیرقلیه (گیلانی) |
| 23 | `food_baghali_gatuk.png` | باقالاتوکم (آذری) |
| 24 | `food_dopiyacheh_aa.png` | دوپیازه آلو (کردی) |
| 25 | `food_gheimeh_yakh.png` | قیمه باقالا |
| 26 | `food_mormazah.png` | مرغزرشک |
| 27 | `food_ash_doogh.png` | آش دوغ (کشک) |
| 28 | `food_abgoosht.png` | آبگوشت (دیزی) |
| 29 | `food_kashk_bademjan.png` | کشک بادمجان |
| 30 | `food_mirza_ghasemi.png` | میرزاقاسمی (گیلانی) |
| 31 | `food_vavishka.png` | واویشکا (آذری) |
| 32 | `food_shole_zard.png` | شله‌زرد |
| 33 | `food_ash_shir.png` | آش شیره |
| 34 | `food_sup_jow.png` | سوپ جو |
| 35 | `food_sup_sabzij.png` | سوپ سبزیجات |
| 36 | `food_koobideh.png` | کوبیده |
| 37 | `food_kabab_barreh.png` | کباب بره |
| 38 | `food_morghe_bartar.png` | سینه مرغ کبابی/آب‌پز |
| 39 | `food_mah_sorkh_karde.png` | ماهی سرخ‌شده (قزل‌آلا) |
| 40 | `food_zereeshk_morgh_polo.png` | زرشک‌پلو با مرغ |
| 41 | `food_kotlet.png` | کتلت گوشت |
| 42 | `food_koofteh.png` | کوفته تبریزی |
| 43 | `food_shishlik.png` | شیشلیک |
| 44 | `food_sanjabishe_morgh.png` | ساندویچ مرغ |
| 45 | `food_hamburger.png` | همبرگر |
| 46 | `food_soh_havardijeh.png` | سوسیس |
| 47 | `food_kalam_soh.png` | کالباس |
| 48 | `food_nimroo.png` | نیمرو (با روغن) |
| 49 | `food_masto_sir.png` | ماست و سیر |
| 50 | `food_mast_chekideh.png` | ماست چکیده |
| 51 | `food_kashk.png` | کشک |
| 52 | `food_panir_safed.png` | پنیر سفید (لیقوان/تازه) |
| 53 | `food_panir_parch.png` | پنیر پیتزا (موتزارلا) |
| 54 | `food_doogh_khiar.png` | دوغ خیار |
| 55 | `food_shireh_angoor.png` | شیره انگور |
| 56 | `food_shireh_halim.png` | شیره خرما |
| 57 | `food_rob_anar.png` | رب انار |
| 58 | `food_khiar.png` | خیار |
| 59 | `food_kahoo.png` | کاهو |
| 60 | `food_gojeh_sabze.png` | گوجه سبز/فرنگی |
| 61 | `food_khiar_sabzi.png` | خیار سبزی خوردن |
| 62 | `food_esfenaj.png` | اسفناج پخته |
| 63 | `food_poroo_karafs.png` | کرفس‌پلو با مرغ |
| 64 | `food_morgh_mahiyeh.png` | قورمه‌کباب‌سبزی‌باگوشت |
| 65 | `food_baanoo.png` | بانو (سالاد تن‌ماهی) |
| 66 | `food_ton_mahi.png` | تن‌ماهی (روغن‌گرفته) |
| 67 | `food_salad_shirazi.png` | سالاد شیرازی |
| 68 | `food_zeytoon_parvardeh.png` | زیتون‌پرورده |
| 69 | `food_ghalam_giymeh.png` | قلم‌گوشت |
| 70 | `food_ghalam_morgh.png` | پای مرغ |
| 71 | `food_morgh.png` | مرغ (خورشتی/آب‌پز با استخوان) |
| 72 | `food_goosht_galeh.png` | گوشت گوسفندی پخته |
| 73 | `food_goosht_gav.png` | گوشت گوساله پخته |
| 74 | `food_jigar.png` | جوجه‌جگر/جگر |
| 75 | `food_adas.png` | عدس پخته |
| 76 | `food_adas_polo_sade.png` | عدسی |
| 77 | `food_loobia.png` | لوبیا چیتی پخته |
| 78 | `food_baghala.png` | باقلا پخته |
| 79 | `food_nakhod.png` | نخود پخته |
| 80 | `food_ghormeh_lobia.png` | قورمه‌لوبیا |
| 81 | `food_gardu.png` | گردو |
| 82 | `food_badam.png` | بادام |
| 83 | `food_pesteh.png` | پسته |
| 84 | `food_fandoq.png` | فندق |
| 85 | `food_tokhme_kharshad.png` | تخمه آفتابگردان |
| 86 | `food_tokhme_hendoneh.png` | تخمه هندوانه |
| 87 | `food_badam_hindi.png` | بادام هندی |
| 88 | `food_keshmesh.png` | کشمش |
| 89 | `food_moraba_almaloo.png` | مرغ/مرمتاد/مربای آلبالو |
| 90 | `food_seeb.png` | سیب |
| 91 | `food_moz.png` | موز |
| 92 | `food_porteghal.png` | پرتقال |
| 93 | `food_hendooneh.png` | هندوانه |
| 94 | `food_biye.png` | گلابی/بیجیر |
| 95 | `food_albaloo.png` | آلبالو |
| 96 | `food_angoor.png` | انگور |
| 97 | `food_shirini.png` | شیرینی خامه‌ای |
| 98 | `food_baqlava.png` | بقلوا (مقطعی) |
| 99 | `food_solen.png` | سوهان/سولن (گز و سوهان) |
| 100 | `food_bamieh.png` | بامیه |
| 101 | `food_zolbia.png` | زولبیا |
| 102 | `food_bastani.png` | بستنی |
| 103 | `food_cake.png` | کیک |
| 104 | `food_halva.png` | حلوا (کنجد/آردی) |
| 105 | `food_roghan_zeytoon.png` | روغن زیتون |
| 106 | `food_roghan_kanaji.png` | روغن کانولا |
| 107 | `food_krm_morgh.png` | روغن حیوانی |
| 108 | `food_krm.png` | کره |
| 109 | `food_zard_chokeh.png` | زرده تخم‌مرغ پخته |
| 110 | `food_sefid_chokeh.png` | سفیده تخم‌مرغ پخته |
| 111 | `food_zaferan.png` | زعفران (دم‌کرده) |
| 112 | `food_chai_shirin.png` | چای شیرین |
| 113 | `food_chai_badoon_qand.png` | چای بدون قند |
| 114 | `food_ghand.png` | قند |
| 115 | `food_shakar.png` | شکر |
| 116 | `food_abrisham_sardi.png` | شربت آبلیمو/سکنجبین |
| 117 | `food_ab.png` | آب |
| 118 | `food_moosha_siah.png` | نوشابه (کولا) |
| 119 | `food_moosha_energy.png` | نوشابه انرژی‌زا |
| 120 | `food_abive_frangi.png` | آب‌میوه (پرتقال/سیب) |
| 121 | `food_soh_behdashti.png` | قهوه (اسپرسو/دمنوش) |
| 122 | `food_chips.png` | چیپس |
| 123 | `food_biskit.png` | بیسکویت/کیک بسته‌بندی |
| 124 | `food_shokolat_shir.png` | شکلات شیری |
| 125 | `food_shokolat_talkh.png` | شکلات تلخ |
| 126 | `food_panir_packaged.png` | پنیر بسته‌بندی (ماتریس/پاک) |
| 127 | `food_mast_bande.png` | ماست بسته‌بندی |
| 128 | `food_kafghal.png` | کافه‌کرم/قهوه‌کرم |
| 129 | `food_harise.png` | حریره/حریره‌برنجی |
| 130 | `food_halim_keto.png` | حلیم کتویی (گوشت و آجیل) |
| 131 | `food_ovmlet_gharanchi.png` | املت قارچ و پنیر |
| 132 | `food_morgh_zaferani.png` | مرغ زعفرانی گریل |
| 133 | `food_kharesh_bademjan.png` | مسگن/بادمجان کبابی |
| 134 | `food_bademjan_mirza.png` | بادمجان (معمولی پخته) |
| 135 | `food_ghalam_rogan.png` | قلم روغن (کره‌پز) |

## Group B — UI / scene / decoration images (NOT yet generated)

| # | File | Used in screen | What it should show |
|---|------|----------------|---------------------|
| 1 | `header_tile_pattern.png` | Arch header on every main screen (05,09,22,25) | Seamless deep-emerald Persian-tile band texture with faint gold geometry, tiles the bottom of the arched app bar (the app already draws the gradient; this is the optional overlay pattern). |
| 2 | `nav_home_leaf.png` | Bottom nav (today) | Tiny emerald leaf mark (or keep Material icon). Optional if icons stay vector. |
| 3 | `mission_checkin_bell.png` | Missions 05 mini-card | Gold-ringed bell/checklist glyph for the "ثبت وعده" daily mission marker. |
| 4 | `mission_water_drop.png` | Missions / water widget | Cobalt water-drop badge for the "+آب" mission + drink-water card. |
| 5 | `mission_walk_foot.png` | Missions | Foot/step glyph for the "قدم زدن" habit mission. |
| 6 | `garden_scene_full.png` | Missions & rewards (25, 26) | Wide Persian garden at 6 growth stages in one strip — already have garden_stage_0..5; only generate if a single panoramic garden hero is preferred. |
| 7 | `reward_trophy_shelf.png` | Rewards (26) | Gold trophy + folded "scene cards" shelf hero. |
| 8 | `wellbeing_energy_ring.png` | Wellbeing (24) | Saffron lightning-in-ring emblem for the energy check-in. (sleep_moon_cloud + mood orbs exist.) |
| 9 | `progress_path_scene.png` | Progress (22) | Winding garden path with 6 stepping-stone milestones — replaces the plain line chart banner; matches concepts' path metaphor (have progress_path_plant_steps; only if a fresh composition is wanted). |
| 10 | `onboarding_safety_shield.png` | Health/safety (03) | Emerald shield-with-heart over a tiled arch — exists as health_shield_heart; generate a larger hero variant only if onboarding feels sparse. |
| 11 | `ramadan_lantern_night.png` | Ramadan (28) | Night sky with crescent + fanoos lantern above an iftari table — moon_lantern/dates/iftari/suhoor already exist; only a single combined night-scene hero is missing. |
| 12 | `garden_ornament_corner_pair.png` | Section dividers (05, 22, 25) | Mirrored pair of tile-corner ornaments to flank section titles (currently done with CSS diamonds; only if the flat look is unwanted). |

## Group C — Already generated & wired (reference; NO action needed)

`app_icon_crescent_bowl`, `backup_lock_phone`, `custom_recipe_persian_pot`,
`cute_pebble_mascot`, `empty_meal_cloche`, `fasting_end_sunrise_crescent`,
`fasting_start_phases_clock`, `fasting_timer_crescent_clock`, `garden_stage_0..5`,
`ghormeh_sabzi_bowl`, `goal_balance_stones`, `goal_sprout_bowl`,
`goal_weight_scale`, `gold_sparkle_particles`, `greek_salad_bowl`,
`grocery_basket`, `health_condition_icon_set`, `health_shield_heart`,
`herbal_tea_glass`, `hunger_bowl_slider`, `jasmine_leaf_vine`,
`joojeh_kabab_plate`, `keto_egg_avocado_walnut_bowl`, `leaf_brand_emblem`,
`leaf_person_silhouette`, `learning_hourglass`, `learning_open_book_keto`,
`macro_nutrition_symbols`, `mast_o_khiar_bowl`, `missions_garden_steps`,
`offline_pantry_cabinet`, `persian_divider_flourish`,
`persian_garden_archway_background`, `privacy_shield_lock`,
`progress_path_plant_steps`, `ramadan_dates_water`, `ramadan_iftari_spread`,
`ramadan_moon_lantern`, `ramadan_night_mosque_background`,
`ramadan_suhoor_platter`, `recipe_ingredients_cluster`, `reward_avatar_set`,
`reward_chest`, `reward_scene_card_set`, `saffron_rice_stew_platter`,
`salmon_salad_plate`, `serving_ladle_stew`, `settings_gear_sun`,
`shopping_ingredient_mini_set`, `sleep_moon_cloud`, `tile_ornament_corner`,
`today_energy_orb`, `vegetable_omelet_plate`, `welcome_keto_feast_hero`,
`wellbeing_mood_orbs`, `energy_saffron_lightning`, `voice_microphone_herbs`,
`photo_food_recognition_camera`, `barcode_scanner_yogurt_cup`.

> The last three (voice / photo / barcode) already exist in
> `roozehyar/assets/img/` but the add-meal screen still uses plain Material
> icons — wiring them there is a code task, not a generation task.

## After generation — one-line code wiring

For each Group A food, open `roozehyar/lib/data/food_db.dart`, find the
`Food(id: '<the-food-id>', ...)` entry and add `image: '<filename-without-.png>'`
inside the constructor. The diary/search/suggestion/detail rows then render the
real thumbnail instead of `macro_nutrition_symbols` automatically.
Group B: reference new files via `AppImage('<name>', height: n)`.
