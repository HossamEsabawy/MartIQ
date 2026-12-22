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
    tmp = Directory.systemTemp.createTempSync('martiq_restore');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({});
    await ShopDb.instance.init();
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('الاستعادة بتخلي الباركود والكتالوج dirty = 1 عشان يترفعوا', () async {
    final db = ShopDb.instance;
    final now = DateTime.now().toIso8601String();
    // نسخة احتياطية صفوفها كلها dirty = 0 (زي أي نسخة بتتعمل من جهاز متزامن)
    final backup = <String, dynamic>{
      'app': 'MartIQ',
      'backupVersion': 1,
      'shopName': 'MartIQ',
      'createdAt': now,
      'products': [
        {'code': '1001', 'name': 'صنف', 'quantity': 5.0, 'avg_cost': 1.0, 'sale_price': 2.0, 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
      ],
      'stock_moves': [
        {'code': '1001', 'qty': 5.0, 'unit_cost': 1.0, 'total_cost': 5.0, 'type': 'purchase', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
      ],
      'sales': <Map<String, dynamic>>[],
      'expenses': <Map<String, dynamic>>[],
      'returns': <Map<String, dynamic>>[],
      'customers': <Map<String, dynamic>>[],
      'suppliers': <Map<String, dynamic>>[],
      'notes': <Map<String, dynamic>>[],
      'source_products': [
        {'source_code': '1001', 'product_name': 'صنف', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
        {'source_code': '1002', 'product_name': 'صنف ٢', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
      ],
      'product_barcodes': [
        {'barcode': '6220000000001', 'product_code': '1001', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
        {'barcode': '6220000000002', 'product_code': '1002', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
        {'barcode': '6220000000003', 'product_code': '1001', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0},
      ],
    };

    final counts = await db.restoreBackup(backup);
    expect(counts['product_barcodes'], 3);
    expect(counts['source_products'], 2);

    for (final t in ['products', 'source_products', 'product_barcodes']) {
      final dirty = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE dirty = 1');
      final total = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t');
      expect(((dirty.first['c'] as num?) ?? 0).toInt(), ((total.first['c'] as num?) ?? 0).toInt(),
          reason: '$t: كل الصفوف المستعادة لازم تبقى dirty = 1');
    }
  });
}
