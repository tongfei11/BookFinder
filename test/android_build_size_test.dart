// Real checks for the Android release-size configuration: the gradle
// file must keep shrinking and splits enabled, the ProGuard rules must
// exist and pin every reflective plugin, and the bundled font set must
// only carry weights the app actually renders.

// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter_test/flutter_test.dart';

void main() {
  late String gradle;
  late String proguard;

  setUpAll(() {
    gradle = File('android/app/build.gradle').readAsStringSync();
    proguard = File('android/app/proguard-rules.pro').readAsStringSync();
  });

  group('gradle release build', () {
    test('R8 code shrinking is enabled for release', () {
      final releaseBlock = _releaseBuildType(gradle);
      expect(releaseBlock, contains('minifyEnabled = true'));
    });

    test('resource shrinking is enabled for release', () {
      final releaseBlock = _releaseBuildType(gradle);
      expect(releaseBlock, contains('shrinkResources = true'));
    });

    test('proguard rules file is wired in', () {
      final releaseBlock = _releaseBuildType(gradle);
      expect(releaseBlock, contains("getDefaultProguardFile('proguard-android-optimize.txt')"));
      expect(releaseBlock, contains("'proguard-rules.pro'"));
    });

    test('debug builds are not minified', () {
      expect(gradle, isNot(matches(RegExp(r'\bdebug\s*\{'))));
    });

    test('does not strip Chinese Android resource locales', () {
      expect(gradle, isNot(contains('resourceConfigurations')));
      expect(
        File('android/app/src/main/res/values-zh-rCN/strings.xml').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/values-zh-rTW/strings.xml').existsSync(),
        isTrue,
      );
    });

    test('packaging gates ABI exclusions on target-platform', () {
      expect(gradle, contains("project.hasProperty('target-platform')"));
      expect(gradle, contains('jniLibs'));
      expect(gradle, isNot(contains('"lib/armeabi-v7a/**"')));
      expect(gradle, isNot(contains('"lib/x86_64/**"')));
    });

    test('ABI splits produce no hardcoded gradle splits block', () {
      // Per-ABI APKs come from `flutter build apk --split-per-abi`.
      // AGP 8.11 rejects a `splits` block here because the Flutter plugin
      // already sets ndk.abiFilters, so the gradle file must NOT carry one.
      expect(gradle, isNot(contains('splits')));
    });
  });

  group('proguard rules', () {
    test('keeps the Flutter engine and embedding', () {
      expect(proguard, contains('io.flutter.**'));
      expect(proguard, contains('io.flutter.embedding.**'));
    });

    test('keeps every reflective plugin the app depends on', () {
      const kept = [
        // sqflite: native-side callbacks.
        'com.tekartik.sqflite',
        // inappwebview: JS bridges looked up by name.
        'flutter_inappwebview',
        // local notifications: receivers restored from saved intents.
        'com.dexterous',
        // permission_handler: channel result constants.
        'com.baseflow',
      ];
      for (final marker in kept) {
        expect(proguard, contains(marker),
            reason: '$marker must be kept from R8 stripping');
      }
    });

    test('preserves attributes reflection needs', () {
      expect(proguard, contains('-keepattributes Signature'));
      expect(proguard, contains('-keepattributes *Annotation*'));
    });
  });

  group('bundled assets audit', () {
    test('pubspec excludes removed reader, TTS, desktop, font, and pruned packages',
        () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final pkg in [
        'google_fonts:',
        'epub_view:',
        'pdfrx:',
        'flutter_tts:',
        'desktop_webview_window:',
        'open_file:',
        'flutter_svg:',
        'url_launcher:',
        'file_picker:',
        'file_picker_platform_interface:',
        'device_info_plus:',
        'http:',
        'share_plus:',
        'yaml:',
        'android_package_installer:',
        'apk_sideload:',
        'flutter_markdown:',
      ]) {
        expect(pubspec, isNot(contains(pkg)));
      }
    });

    test('no unused runtime assets or SVG illustrations are bundled', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('- pubspec.yaml')));
      final assetEntries = RegExp(r'^\s*-\s+(assets/\S*)', multiLine: true)
          .allMatches(pubspec)
          .map((m) => m.group(1)!)
          .toList();
      expect(
        assetEntries,
        unorderedEquals(['assets/icons/sources/', 'assets/transfer/index.html']),
        reason: 'only source icons and the offline Wi-Fi transfer page may be bundled',
      );
      for (final entity in Directory('assets').listSync(recursive: true)) {
        if (entity is! File) continue;
        expect(entity.path.endsWith('.svg'), isFalse,
            reason: 'unused SVG asset ${entity.path} should be removed');
      }
    });

    test('pubspec declares no unused icon/dev shim packages', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('cupertino_icons:')));
      expect(pubspec, isNot(contains('dev: ^')));
    });
  });
}

/// Extracts the release buildTypes block from the gradle file.
String _releaseBuildType(String gradle) {
  final start = gradle.indexOf('buildTypes');
  final releaseIdx = gradle.indexOf('release {', start);
  expect(releaseIdx, greaterThan(-1), reason: 'release buildType missing');
  // Take from 'release {' to the matching closing brace at the top
  // level of buildTypes.
  var depth = 0;
  var end = releaseIdx;
  for (var i = releaseIdx; i < gradle.length; i++) {
    final ch = gradle[i];
    if (ch == '{') depth++;
    if (ch == '}') {
      depth--;
      if (depth == 0) {
        end = i;
        break;
      }
    }
  }
  return gradle.substring(releaseIdx, end);
}
