/// Test helpers for golden tests in the Poolr apps and packages.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads every font listed in the app's font manifest (including the
/// Bricolage Grotesque and DM Sans files bundled in poolr_ui), so golden
/// images show real text instead of the test font's boxes.
Future<void> loadPoolrFonts() async {
  final manifest = await rootBundle.loadString('FontManifest.json');
  final families = (jsonDecode(manifest) as List<dynamic>).cast<Map<String, dynamic>>();
  for (final family in families) {
    final name = family['family'] as String;
    final fonts = (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>();
    // Inside poolr_ui's own tests its fonts are listed without the
    // "packages/poolr_ui/" prefix that the text styles ask for.
    final names = name.startsWith('packages/') ? [name] : [name, 'packages/poolr_ui/$name'];
    for (final n in names) {
      final loader = FontLoader(n);
      for (final font in fonts) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
  }
}

/// Decodes every image on screen so it appears in golden files.
Future<void> precacheImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final widget = element.widget as Image;
      await precacheImage(widget.image, element);
    }
  });
  await tester.pumpAndSettle();
}
