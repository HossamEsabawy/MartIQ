import 'dart:convert';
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
    tmp = Directory.systemTemp.createTempSync('martiq_cursor');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({});
    await ShopDb.instance.init();
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('منتج جديد dirty بيتاخد في الرفع حتى لو المؤشر جاي من السحب بصيغة {ts,id}', () async {
    final db = ShopDb.instance;
    await db.db.delete('products');
    await db.db.insert('products', {
      'code': '9001', 'name': 'صنف جديد', 'quantity': 1.0, 'avg_cost': 1.0, 'sale_price': 2.0,
      'created_at': '2026-12-22T21:00:00.000Z', 'updated_at': '2026-12-22T21:00:00.000Z',
      'sync_id': '11111111-1111-1111-1111-111111111111', 'dirty': 1, 'deleted': 0,
    });
    // مؤشر من السحب (أقدم من الصف) — بالصيغة اللي بتتخزن فعلًا
    final cursor = jsonEncode({'ts': '2026-12-22T20:00:00.000000+00:00', 'id': '22222222-2222-2222-2222-222222222222'});

    // قبل الإصلاح: مقارنة النص الكامل ما بتطابقش أي صف
    final raw = await db.db.rawQuery(
      'SELECT COUNT(*) AS c FROM products WHERE dirty = 1 AND ((updated_at > ?) OR (updated_at = ? AND sync_id > ?))',
      [cursor, cursor, ''],
    );
    expect(((raw.first['c'] as num?) ?? 0).toInt(), 0, reason: 'ده الباج القديم');

    // بعد الإصلاح: المؤشر بيتفك، والصف بيتاخد
    final rows = await DeltaSync.instance.pushEligibleForTest(db, 'products', cursor);
    expect(rows.length, 1);
    expect('${rows.first['code']}', '9001');
  });

  test('الصفوف اللي جاية من السحب (dirty = 0) مش بتترفع', () async {
    final db = ShopDb.instance;
    await db.db.delete('products');
    await db.db.insert('products', {
      'code': '9002', 'name': 'صنف نازل من السيرفر', 'quantity': 1.0, 'avg_cost': 1.0, 'sale_price': 2.0,
      'created_at': '2026-12-22T21:00:00.000Z', 'updated_at': '2026-12-22T21:00:00.000Z',
      'sync_id': '33333333-3333-3333-3333-333333333333', 'dirty': 0, 'deleted': 0,
    });
    final rows = await DeltaSync.instance
        .pushEligibleForTest(db, 'products', '{"ts":"1970-01-01T00:00:00.000Z","id":""}');
    expect(rows, isEmpty);
  });

  test('مؤشر بسيط (نص وقت) لسه شغال زي الأول', () async {
    final db = ShopDb.instance;
    await db.db.delete('products');
    await db.db.insert('products', {
      'code': '9003', 'name': 'صنف', 'quantity': 1.0, 'avg_cost': 1.0, 'sale_price': 2.0,
      'created_at': '2026-12-22T21:00:00.000Z', 'updated_at': '2026-12-22T21:00:00.000Z',
      'sync_id': '44444444-4444-4444-4444-444444444444', 'dirty': 1, 'deleted': 0,
    });
    final rows = await DeltaSync.instance.pushEligibleForTest(db, 'products', '2026-12-22T20:00:00.000Z');
    expect(rows.length, 1);
    final none = await DeltaSync.instance.pushEligibleForTest(db, 'products', '2026-12-22T22:00:00.000Z');
    expect(none, isEmpty);
  });
}
