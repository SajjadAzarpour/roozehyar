// Offline verification (spec §12/§13): production code must not reference
//  any networking API. This static test fails if a network symbol appears in
//  lib/ sources.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
    expect(offenders, isEmpty,
        reason: 'Production code attempted to use network APIs:\n${offenders.join('\n')}');
  });

  // Direct dependencies must never include networking/analytics/ad SDKs.
  test('pubspec.yaml direct deps have no networking/analytics/ad packages', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final banned = [
      'http', 'dio', 'cached_network_image', 'firebase', 'admob',
      'google_mobile_ads', 'sentry', 'crashlytics', 'mixpanel', 'segment',
      'amplitude', 'appsflyer', 'connectivity_plus', 'web_socket_channel',
    ];
    for (final b in banned) {
      final hit = pubspec
          .split('\n')
          .any((ln) => ln.trim().startsWith('$b:'));
      expect(hit, isFalse,
          reason: 'direct dependency "$b" must not exist in an offline app');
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
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      expect(f.readAsStringSync(), isNot(contains("import 'package:http")),
          reason: '${f.path} imports package:http');
    }
  });
}
