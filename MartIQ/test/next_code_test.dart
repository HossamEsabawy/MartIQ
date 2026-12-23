import 'dart:io';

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

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('martiq_nextcode');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({});
    await ShopDb.instance.init();
  });

  tearDownAll(() {
    try { tmp.deleteSync(recursive: true); } catch (_) {}
  });

  test('الكود المولّد يبدأ من ١٠٠١ وبعدها أعلى كود + ١', () async {
    for (final t in ['source_products', 'products']) {
      await ShopDb.instance.db.delete(t);
    }
    expect(await ShopDb.instance.nextSourceCode(), '1001');

    await ShopDb.instance.saveSourceProduct('1001', 'صنف أول');
    expect(await ShopDb.instance.nextSourceCode(), '1002');

    await ShopDb.instance.db.insert('products', {
      'code': '1205', 'name': 'صنف مخزون', 'quantity': 1, 'avg_cost': 5, 'sale_price': 7,
      'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-01-01T00:00:00Z', 'dirty': 0, 'deleted': 0,
    });
    expect(await ShopDb.instance.nextSourceCode(), '1206');

    await ShopDb.instance.saveSourceProduct('1206', 'صنف تاني');
    expect(await ShopDb.instance.nextSourceCode(), '1207');
  });

  test('الكود عند ٩٩٩٩: وقوف برسالة الأكواد خلصت', () async {
    for (final t in ['source_products', 'products']) {
      await ShopDb.instance.db.delete(t);
    }
    await ShopDb.instance.saveSourceProduct('9999', 'آخر كود');
    await expectLater(ShopDb.instance.nextSourceCode(), throwsA(isA<Exception>()));
  });

  test('صنف جديد بسعر بيع صفر مرفوض', () async {
    await ShopDb.instance.db.delete('products');
    await expectLater(
      ShopDb.instance.upsertStock(code: '9001', name: 'صنف بدون سعر', qty: 1, purchaseCost: 5, salePrice: 0),
      throwsA(isA<Exception>()),
    );
  });

  test('إجمالي البيع = سعر الصنف × الكمية', () {
    expect(saleTotalOf(75, '3'), 225);
    expect(saleTotalOf(75, ''), 75);
    expect(saleTotalOf(75, '0'), 75);
    expect(saleTotalOf(2.5, '4'), 10);
    expect(saleTotalOf(19.99, '2'), 39.98);
  });
}
