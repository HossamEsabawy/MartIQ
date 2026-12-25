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
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('martiq_codes_shot');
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
    await _loadFamily('FlutterTest', [
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]);
    await _loadFamily('MaterialIcons', [
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
    await ShopDb.instance.init();
    final now = DateTime.now().toIso8601String();
    final rows = [
      ('1001', 'زيت عافية ١ لتر', 24.0, 68.0, 75.0, '6221031452019'),
      ('1002', 'سكر ناعم ١ كجم', 60.0, 32.0, 38.0, '6221031452026'),
      ('1003', 'أرز مصري ٥ كجم', 12.0, 210.0, 245.0, '6221031452033'),
      ('1004', 'شاي العروسة ١٠٠ فتلة', 8.0, 95.0, 110.0, ''),
      ('1005', 'لبن جهينة ١ لتر', 3.0, 26.0, 30.0, '6221031452057'),
    ];
    for (final r in rows) {
      await ShopDb.instance.db.insert('source_products', {
        'source_code': r.$1,
        'product_name': r.$2,
        'created_at': now,
        'updated_at': now,
        'dirty': 0,
        'deleted': 0,
      });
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
      if (r.$6.isNotEmpty) {
        await ShopDb.instance.db.insert('product_barcodes', {
          'barcode': r.$6,
          'product_code': r.$1,
          'created_at': now,
          'updated_at': now,
          'dirty': 0,
          'deleted': 0,
        });
      }
    }
  });

  setUpAll(() async {
    final now2 = DateTime.now().toIso8601String();
    final sales = [
      ('OR-1042', '1001', 'زيت عافية ١ لتر', 3.0, 75.0, 68.0),
      ('OR-1043', '1003', 'أرز مصري ٥ كجم', 12.0, 245.0, 210.0),
      ('OR-1044', '1002', 'سكر ناعم ١ كجم', 40.0, 38.0, 32.0),
    ];
    for (final s in sales) {
      await ShopDb.instance.db.insert('sales', {
        'code': s.$2, 'product_name': s.$3, 'qty': s.$4, 'unit_price': s.$5, 'unit_cost': s.$6,
        'revenue': s.$4 * s.$5, 'gross_profit': s.$4 * (s.$5 - s.$6), 'order_no': s.$1,
        'created_at': now2, 'updated_at': now2, 'dirty': 0, 'deleted': 0, 'rejected': 0,
      });
    }
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('codes tab light', (tester) async {
    activePalette.value = lightPalette;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(_home(lightPalette));
    await _settle(tester);
    await tester.tap(find.text('كود المنتج'));
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/codes_tab_empty_light.png'));
    await tester.enterText(find.widgetWithText(TextField, 'الباركود').first, '6221031459999');
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/codes_tab_light.png'));
  });

  testWidgets('sale bar light', (tester) async {
    activePalette.value = lightPalette;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _themed(Brightness.light),
      home: const Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: InventoryPage(section: 'sale'))),
    ));
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/sale_bar_empty_light.png'));
    await tester.enterText(find.widgetWithText(TextField, 'كود الصنف').first, '1001');
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/sale_bar_selected_light.png'));
    final qtyField = find.byWidgetPredicate((w) => w is TextField && w.controller?.text == '1').first;
    await tester.enterText(qtyField, '3');
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/sale_bar_light.png'));
  });

  testWidgets('sales log table light', (tester) async {
    activePalette.value = lightPalette;
    await tester.binding.setSurfaceSize(const Size(360, 520));
    tester.view.devicePixelRatio = 1.0;
    const now = '2026-12-20T10:00:00Z';
    Map<String, Object?> sale(String order, String code, String name, double qty, double price, double cost) => {
      'code': code, 'product_name': name, 'qty': qty, 'unit_price': price, 'unit_cost': cost,
      'order_no': order, 'created_at': now, 'deleted': 0, 'rejected': 0,
    };
    final sales = [
      sale('OR-1042', '1001', 'زيت عافية ١ لتر', 3, 75, 68),
      sale('OR-1043', '1003', 'أرز مصري ٥ كجم', 12, 245, 210),
      sale('OR-1044', '1002', 'سكر ناعم ١ كجم', 40, 38, 32),
    ];
    final products = [
      {'code': '1001', 'avg_cost': 68.0},
      {'code': '1003', 'avg_cost': 210.0},
      {'code': '1002', 'avg_cost': 32.0},
    ];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _themed(Brightness.light),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: SingleChildScrollView(child: SalesLogCard(
          sales: sales, products: products, shown: 10,
          onMore: () {}, onLess: () {}, onDelete: (_) {}, onRetry: (_) {},
        ))),
      ),
    ));
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/sales_log_light.png'));
  });

  testWidgets('signup form light', (tester) async {
    activePalette.value = lightPalette;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _themed(Brightness.light),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AccountFormPage(isSetup: true, onDone: () {}),
      ),
    ));
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/signup_no_code_light.png'));
  });

  testWidgets('codes tab dark', (tester) async {
    activePalette.value = darkPalette;
    await tester.binding.setSurfaceSize(const Size(360, 780));
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(_home(darkPalette));
    await _settle(tester);
    await tester.tap(find.text('كود المنتج'));
    await _settle(tester);
    await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/codes_tab_dark.png'));
  });
}
