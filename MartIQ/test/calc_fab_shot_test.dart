import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martiq/main.dart';

Widget wrap(Color bg, Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: bg,
          body: Center(child: child),
        ),
      ),
    );

Future<void> loadMaterialIcons() async {
  final bytes = File('/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync();
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await loadMaterialIcons();
  });

  testWidgets('light', (tester) async {
    activePalette.value = lightPalette;
    await tester.binding.setSurfaceSize(const Size(240, 240));
    await tester.pumpWidget(wrap(lightPalette.base, calcFabButton(() {})));
    await tester.pumpAndSettle();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/calc_fab_light.png'));
  });

  testWidgets('dark', (tester) async {
    activePalette.value = darkPalette;
    await tester.binding.setSurfaceSize(const Size(240, 240));
    await tester.pumpWidget(wrap(darkPalette.base, calcFabButton(() {})));
    await tester.pumpAndSettle();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/calc_fab_dark.png'));
  });
}
