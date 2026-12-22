import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martiq/main.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakePathProvider extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);
  final String root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
  @override
  Future<String?> getApplicationCachePath() async => root;
  @override
  Future<String?> getDownloadsPath() async => root;
}

Future<void> _loadFamily(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  }
  await loader.load();
}

ThemeData _themed(Brightness b) {
  final base = martiqTheme(b);
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'ArabicBody',
      fontFamilyFallback: const ['LatinBody'],
    ),
  );
}

Widget _home(Palette p) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _themed(Brightness.light),
      darkTheme: _themed(Brightness.dark),
      themeMode: p == darkPalette ? ThemeMode.dark : ThemeMode.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            centerTitle: true,
            title: brandWordmark(size: 20, weight: FontWeight.w800),
            leading: Builder(
                builder: (ctx) => IconButton(icon: const Icon(Icons.menu_rounded), onPressed: () {})),
            actions: [
              IconButton(onPressed: () {}, icon: Icon(Icons.refresh_rounded, color: navy)),
              IconButton(onPressed: () {}, icon: Icon(Icons.notifications_none_rounded, color: navy)),
              const SizedBox(width: 4),
            ],
          ),
          body: Column(children: const [Expanded(child: StockPage())]),
          floatingActionButton: ValueListenableBuilder<double>(
            valueListenable: bottomBarInset,
            builder: (_, barH, __) => Padding(
              padding: EdgeInsets.only(bottom: barH + 20),
              child: calcFabButton(() {}),
            ),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
          bottomNavigationBar: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: NavigationBar(
              selectedIndex: 1,
              onDestinationSelected: (_) {},
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
                NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'المخزون'),
                NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'الحسابات'),
                NavigationDestination(icon: Icon(Icons.query_stats), selectedIcon: Icon(Icons.query_stats), label: 'التحليلات'),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('martiq_shot');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({});
    await _loadFamily('ArabicBody', [
      '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Regular.ttf',
      '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Bold.ttf',
    ]);
    await _loadFamily('LatinBody', [
      '/tmp/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '/tmp/flutter/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
      '/tmp/flutter/bin/cache/artifacts/material_fonts/Roboto-Black.ttf',
    ]);
    // خط الاختبار الافتراضي بيرسم مربعات؛ بنحمّل خط عربي حقيقي مكانه عشان المعاينة تبان زي التطبيق
    await _loadFamily('FlutterTest', [
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]);
    await _loadFamily('MaterialIcons', [
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
    await ShopDb.instance.init();
    final now = DateTime.now().toIso8601String();
    final rows = [
      ('1001', 'زيت عافية ١ لتر', 24.0, 68.0, 75.0),
      ('1002', 'سكر ناعم ١ كجم', 60.0, 32.0, 38.0),
      ('1003', 'أرز مصري ٥ كجم', 12.0, 210.0, 245.0),
      ('1004', 'شاي العروسة ١٠٠ فتلة', 8.0, 95.0, 110.0),
      ('1005', 'لبن جهينة ١ لتر', 3.0, 26.0, 30.0),
      ('1006', 'مكرونة إيطاليانو ٤٠٠ جم', 45.0, 14.5, 18.0),
    ];
    for (final r in rows) {
      await ShopDb.instance.db.insert('products', {
        'code': r.$1,
        'name': r.$2,
        'quantity': r.$3,
        'avg_cost': r.$4,
        'sale_price': r.$5,
        'created_at': now,
        'updated_at': now,
        'dirty': 0,
        'deleted': 0,
      });
    }
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('light', (tester) async {
    activePalette.value = lightPalette;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(_home(lightPalette));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/calc_fab_ctx_light.png'));
  });

  testWidgets('dark', (tester) async {
    activePalette.value = darkPalette;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(_home(darkPalette));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/calc_fab_ctx_dark.png'));
  });
}
