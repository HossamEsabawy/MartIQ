// Golden على مقاس 1600×900: بيحمي شكل الديسكتوب العريض.
// شاشة الـ runner بتاعة جيتهاب 1024×768 ومش بتسمح بنافذة أوسع، فالطريقة الوحيدة
// إننا نرسم شجرة الواجهة نفسها على المقاس المطلوب من غير نافذة.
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

/// بيحمّل أول ملفات موجودة من القائمة (لينكس أو ويندوز) — الملفات الناقصة بتتخطى.
Future<void> _loadFamily(String family, List<String> files) async {
  final loader = FontLoader(family);
  var added = 0;
  for (final f in files) {
    final file = File(f);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    added++;
  }
  if (added == 0) {
    // ignore: avoid_print
    print('WARN: no font files for $family');
    return;
  }
  await loader.load();
}

ThemeData _themed() {
  final base = martiqTheme(Brightness.light);
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'ArabicBody',
      fontFamilyFallback: const ['LatinBody'],
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('martiq_wide_shot');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({'session_email': 'preview'});

    await _loadFamily('ArabicBody', [
      'C:/Windows/Fonts/segoeui.ttf',
      'C:/Windows/Fonts/segoeuib.ttf',
      'C:/Windows/Fonts/arial.ttf',
      'C:/Windows/Fonts/tahoma.ttf',
      '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Regular.ttf',
      '/usr/share/fonts/truetype/noto/NotoNaskhArabic-Bold.ttf',
    ]);
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
    final cacheFonts = flutterRoot.isEmpty ? '' : '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFamily('LatinBody', [
      if (cacheFonts.isNotEmpty) '$cacheFonts/Roboto-Regular.ttf',
      if (cacheFonts.isNotEmpty) '$cacheFonts/Roboto-Bold.ttf',
      'C:/Windows/Fonts/segoeui.ttf',
      'C:/Windows/Fonts/arial.ttf',
      'C:/Windows/Fonts/arialbd.ttf',
    ]);
    await _loadFamily('FlutterTest', [
      'C:/Windows/Fonts/arial.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    ]);
    await _loadFamily('MaterialIcons', [
      if (cacheFonts.isNotEmpty) '$cacheFonts/MaterialIcons-Regular.otf',
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);

    await AccountStore.instance.loadLocal();
    await ShopDb.instance.init(accountKey: 'preview');

    final now = DateTime.now();
    String iso(DateTime d) => d.toUtc().toIso8601String();
    final rows = <List<Object>>[
      ['1001', 'شاي العروسة 250 جرام', 42.0, 21.5, 30.0],
      ['1002', 'سكر ناعم 1 كيلو', 18.0, 26.0, 32.0],
      ['1003', 'زيت عافية 1 لتر', 9.0, 78.0, 92.0],
      ['1004', 'أرز مصري 5 كيلو', 6.0, 96.0, 115.0],
      ['1005', 'لبن جهينة 1 لتر', 24.0, 28.0, 34.0],
      ['1006', 'مكرونة إيطاليانو 400 جرام', 55.0, 9.5, 13.0],
      ['1007', 'صابون سائل 1 لتر', 12.0, 34.0, 45.0],
      ['1008', 'جبنة رومي كيلو', 3.0, 210.0, 260.0],
    ];
    for (final r in rows) {
      await ShopDb.instance.db.insert('products', {
        'code': r[0], 'name': r[1], 'quantity': r[2], 'avg_cost': r[3], 'sale_price': r[4],
        'created_at': iso(now), 'updated_at': iso(now), 'dirty': 0, 'deleted': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    final sales = <List<Object>>[
      ['1001', 'شاي العروسة 250 جرام', 3.0, 30.0, 21.5],
      ['1004', 'أرز مصري 5 كيلو', 1.0, 115.0, 96.0],
      ['1005', 'لبن جهينة 1 لتر', 6.0, 34.0, 28.0],
      ['1008', 'جبنة رومي كيلو', 1.0, 260.0, 210.0],
      ['1002', 'سكر ناعم 1 كيلو', 4.0, 32.0, 26.0],
      ['1003', 'زيت عافية 1 لتر', 2.0, 92.0, 78.0],
    ];
    for (var i = 0; i < sales.length; i++) {
      final r = sales[i];
      final qty = r[2] as double, price = r[3] as double, cost = r[4] as double;
      await ShopDb.instance.db.insert('sales', {
        'code': r[0], 'product_name': r[1], 'qty': qty, 'unit_price': price, 'unit_cost': cost,
        'revenue': qty * price, 'gross_profit': qty * (price - cost),
        'created_at': iso(now.subtract(Duration(minutes: i * 40))), 'updated_at': iso(now),
        'dirty': 0, 'deleted': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Widget app(int tab) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _themed(),
        home: HomePage(initialTab: tab),
      );

  testWidgets('home at 1600x900', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    await tester.binding.setSurfaceSize(const Size(1600, 900));
    await tester.pumpWidget(app(0));
    await _settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/desktop_home_1600x900.png'));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });

  testWidgets('stock at 1600x900', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    await tester.binding.setSurfaceSize(const Size(1600, 900));
    await tester.pumpWidget(app(1));
    await _settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/desktop_stock_1600x900.png'));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });
}
