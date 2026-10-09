// Offline verification (spec §12/§13): production code must not reference
//  any networking API. This static test fails if a network symbol appears in
//  lib/ sources.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/data/store.dart';

const forbidden = [
  'HttpClient',
  'RawSocket',
  'Socket(',
  'WebSocket',
  'package:http',
  'package:dio',
  'package:connectivity_plus',
  'package:web_socket_channel',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled food images', () {
    test('all curated core foods have an existing bundled image', () async {
      expect(
        bundledFoods.length,
        greaterThanOrEqualTo(140),
        reason: 'curated Dart core shrank unexpectedly',
      );
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      for (final food in bundledFoods) {
        expect(food.image, isNotNull, reason: food.id);
        expect(food.image, isNotEmpty, reason: food.id);
        final path = Assets.img(food.image!);
        expect(File(path).existsSync(), isTrue, reason: food.id);
        expect(assets, contains(path), reason: food.id);
      }
    });

    test('curated image mappings retain their intended dishes', () {
      const existing = {
        'ghormeh-sabzi': 'ghormeh_sabzi_bowl',
        'ash-reshteh': 'saffron_rice_stew_platter',
        'joojeh-kabab': 'joojeh_kabab_plate_v2',
        'mah-salmon': 'salmon_salad_plate',
        'tokhm-morgh': 'vegetable_omelet_plate',
        'omelet-sabzi': 'vegetable_omelet_plate',
        'masto-khiar': 'mast_o_khiar_bowl',
        'mast': 'keto_egg_avocado_walnut_bowl',
        'doogh': 'greek_salad_bowl',
        'salad-fasl': 'greek_salad_bowl',
        'keto-egg-avocado': 'keto_egg_avocado_walnut_bowl',
        'khorma': 'ramadan_dates_water',
      };
      final actual = {
        for (final food in bundledFoods)
          if (!(food.image?.startsWith('food_') ?? false)) food.id: food.image,
      };
      expect(actual, existing);
    });

    test(
      'food artwork files on disk all name real foods; core tiles complete',
      () async {
        final files = Directory('assets/img')
            .listSync()
            .whereType<File>()
            .map((file) => file.uri.pathSegments.last)
            .where((name) => name.startsWith('food_'))
            .map((name) => name.substring(0, name.lastIndexOf('.')))
            .toSet();
        final foods = await Store.loadFoods();
        final conventions = {
          for (final food in foods) 'food_${food.id.replaceAll('-', '_')}',
        };
        expect(
          files.length,
          greaterThanOrEqualTo(135),
          reason: 'curated core tiles went missing',
        );
        // Every dropped-in image must match the food_<id> convention of a
        // real food (core or shard) — catches typo'd filenames.
        expect(
          files.difference(conventions),
          isEmpty,
          reason: 'food artwork files with no matching food id',
        );
        // The curated core set must stay fully illustrated: conventional
        // tiles keep the food_<id> name and must exist on disk; the 12
        // hand-made keys are pinned by the mapping + decode tests above.
        for (final food in bundledFoods) {
          if (food.image!.startsWith('food_')) {
            expect(
              food.image,
              'food_${food.id.replaceAll('-', '_')}',
              reason: food.id,
            );
            expect(files, contains(food.image), reason: food.id);
          }
        }
      },
    );

    test(
      'all 394 bundled artwork assets decode with complete manifest coverage',
      () async {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        final images = manifest
            .listAssets()
            .where((path) => path.startsWith('assets/img/'))
            .toSet();
        final files = Directory('assets/img')
            .listSync()
            .whereType<File>()
            .map((file) => file.path.replaceAll('\\', '/'))
            .toSet();
        expect(images, hasLength(394), reason: 'bundled artwork was lost');
        expect(files, images, reason: 'artwork must all be packaged');
        expect(
          images,
          everyElement(endsWith('.webp')),
          reason: 'original PNG/JPG files must stay outside the APK',
        );
        final foods = await Store.loadFoods();
        expect(
          images,
          containsAll({
            for (final food in foods)
              if (food.image != null) Assets.img(food.image!),
            Assets.img('garden_theme_blossom'),
            Assets.img('garden_theme_night'),
          }),
          reason: 'core, shard and reward artwork must stay available',
        );
        const atlasDimensions = {
          'garden_growth_atlas_v1': (1536, 1024),
          'growth_avatar_atlas': (1448, 1086),
        };
        expect(images, containsAll(atlasDimensions.keys.map(Assets.img)));
        for (final path in images) {
          try {
            final data = await rootBundle.load(path);
            final codec = await ui.instantiateImageCodec(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            );
            try {
              final frame = await codec.getNextFrame();
              try {
                expect(frame.image.width, greaterThan(0), reason: path);
                expect(frame.image.height, greaterThan(0), reason: path);
                for (final atlas in atlasDimensions.entries) {
                  if (path != Assets.img(atlas.key)) continue;
                  expect(frame.image.width, atlas.value.$1, reason: path);
                  expect(frame.image.height, atlas.value.$2, reason: path);
                }
              } finally {
                frame.image.dispose();
              }
            } finally {
              codec.dispose();
            }
          } catch (error) {
            fail('Failed to decode $path: $error');
          }
        }
      },
    );
  });

  test(
    'shared UI artwork stays bundled and current screen artwork decodes',
    () async {
      const legacyKeys = [
        'header_tile_pattern',
        'nav_home_leaf',
        'mission_checkin_bell',
        'mission_water_drop',
        'mission_walk_foot',
        'garden_scene_full',
        'reward_trophy_shelf',
        'wellbeing_energy_ring',
        'progress_path_scene',
        'onboarding_safety_shield',
        'ramadan_lantern_night',
        'garden_ornament_corner_pair',
      ];
      const currentKeys = [
        'page_decor_shared',
        'page_decor_food',
        'page_decor_growth',
        'page_decor_wellbeing',
        'page_scene_dashboard',
        'page_scene_features',
        'page_scene_progress',
        'page_scene_wellbeing',
        'missions_garden_steps',
        'progress_path_plant_steps',
        'reward_leaf_coin',
        'persian_fasting_garden_v1',
        'persian_table_editorial_v1',
        'persian_wellbeing_tea_v1',
        'persian_progress_path_v1',
        'persian_learning_library_v1',
        'persian_water_carafe_v1',
        'garden_growth_atlas_v1',
      ];
      final sources = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .map((file) => file.readAsStringSync())
          .join('\n');
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      expect(legacyKeys.toSet(), hasLength(12));
      // Pin the artwork used by the current UI; retired decorative keys still
      // need to remain bundled and decodable for existing themes/content.
      for (final key in currentKeys) {
        expect(
          sources.contains("'$key'"),
          isTrue,
          reason: 'Unreferenced current UI artwork: $key',
        );
      }
      for (final key in {...legacyKeys, ...currentKeys}) {
        final path = Assets.img(key);
        expect(assets, contains(path), reason: path);
        try {
          final data = await rootBundle.load(path);
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
          try {
            final frame = await codec.getNextFrame();
            try {
              expect(frame.image.width, greaterThan(0), reason: path);
              expect(frame.image.height, greaterThan(0), reason: path);
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } catch (error) {
          fail('Failed to decode $path: $error');
        }
      }
    },
  );

  test('no networking APIs in production code', () {
    final lib = Directory('lib');
    expect(lib.existsSync(), isTrue);
    final offenders = <String>[];
    for (final f in lib.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      final lines = src.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        // Skip doc comments.
        if (l.trim().startsWith('///')) continue;
        for (final t in forbidden) {
          if (l.contains(t) && !l.contains('//')) {
            offenders.add('${f.path}:${i + 1} contains "$t"');
          }
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Production code attempted to use network APIs:\n${offenders.join('\n')}',
    );
  });

  // Direct dependencies must never include networking/analytics/ad SDKs.
  test('pubspec.yaml direct deps have no networking/analytics/ad packages', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final banned = [
      'http',
      'dio',
      'cached_network_image',
      'firebase',
      'admob',
      'google_mobile_ads',
      'sentry',
      'crashlytics',
      'mixpanel',
      'segment',
      'amplitude',
      'appsflyer',
      'connectivity_plus',
      'web_socket_channel',
    ];
    for (final b in banned) {
      final hit = pubspec.split('\n').any((ln) => ln.trim().startsWith('$b:'));
      expect(
        hit,
        isFalse,
        reason: 'direct dependency "$b" must not exist in an offline app',
      );
    }
  });

  // The full lockfile may contain `http` only as a transitive dependency of
  // timezone's tzdata fetcher tooling (required by flutter_local_notifications
  // for zoned scheduling). Nothing in lib/ may import it (checked above);
  // Flutter tree-shakes unused Dart code and the release Android manifest
  // strips the INTERNET permission, so the app can never reach the network.
  test('any http in the lockfile is transitive-only', () {
    final lock = File('pubspec.lock').readAsStringSync();
    if (!RegExp('^  http:', multiLine: true).hasMatch(lock)) return;
    // It must not appear as a *direct* dependency: our pubspec.yaml check
    // above guarantees that; additionally ensure no production Dart file
    // imports it.
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      expect(
        f.readAsStringSync(),
        isNot(contains("import 'package:http")),
        reason: '${f.path} imports package:http',
      );
    }
  });

  test('all Android variants omit the INTERNET permission', () {
    for (final path in [
      'android/app/src/main/AndroidManifest.xml',
      'android/app/src/debug/AndroidManifest.xml',
      'android/app/src/profile/AndroidManifest.xml',
    ]) {
      final manifest = File(path).readAsStringSync();
      final granted =
          RegExp(r'<uses-permission[^>]+android\.permission\.INTERNET[^>]*>')
              .allMatches(manifest)
              .any(
                (match) =>
                    !match.group(0)!.contains('tools:node="remove"') &&
                    !match.group(0)!.contains("tools:node='remove'"),
              );
      expect(granted, isFalse, reason: '$path must remain offline');
    }
  });
}
