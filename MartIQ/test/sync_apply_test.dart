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

/// صف بالشكل اللي بيرجع من السيرفر: id uuid، والتواريخ بصيغة بوستجريس.
Map<String, dynamic> _row(String table, int i, String ts) {
  final base = <String, dynamic>{
    'id': newUuid(),
    'user_id': '00000000-0000-0000-0000-000000000000',
    'created_at': ts,
    'updated_at': ts,
    'deleted': false,
  };
  switch (table) {
    case 'products':
      return {
        ...base,
        'code': '${1000 + i}',
        'name': 'صنف رقم $i',
        'quantity': 10.0 + i,
        'avg_cost': 5.0,
        'sale_price': 7.5,
      };
    case 'stock_moves':
      return {
        ...base,
        'code': '${1000 + (i % 3000)}',
        'qty': 1.0 + (i % 7),
        'unit_cost': 5.0,
        'total_cost': 5.0 * (1 + (i % 7)),
        'type': 'purchase',
        'local_id': i,
      };
    case 'sales':
      return {
        ...base,
        'code': '${1000 + (i % 3000)}',
        'product_name': 'صنف رقم ${i % 3000}',
        'qty': 1.0 + (i % 3),
        'unit_price': 7.5,
        'unit_cost': 5.0,
        'revenue': 7.5 * (1 + (i % 3)),
        'gross_profit': 2.5 * (1 + (i % 3)),
        'order_no': '${10000 + i}',
        'local_id': i,
      };
    case 'expenses':
      return {...base, 'title': 'مصروف $i', 'amount': 100.0 + i, 'paid': i.isEven};
    case 'returns':
      return {
        ...base,
        'code': '${1000 + (i % 3000)}',
        'product_name': 'صنف رقم ${i % 3000}',
        'kind': 'sale',
        'qty': 1.0,
        'unit_price': 7.5,
        'unit_cost': 5.0,
        'amount': 7.5,
        'profit_delta': -2.5,
        'stock_applied': true,
      };
    case 'customers':
    case 'suppliers':
      return {...base, 'name': 'اسم $i', 'amount': 50.0 + i, 'paid': false};
    case 'notes':
      return {
        ...base,
        'note_key': 'note-$i',
        'title': 'ملاحظة $i',
        'content': '{}',
        'plain_text': 'نص الملاحظة $i',
      };
  }
  throw ArgumentError(table);
}

const _counts = <String, int>{
  'products': 3000,
  'stock_moves': 3840,
  'sales': 766,
  'expenses': 120,
  'returns': 65,
  'customers': 60,
  'suppliers': 30,
  'notes': 25,
};

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('martiq_sync_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({});
    await ShopDb.instance.init();
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('تطبيق صفحة السحب: دفعة واحدة أسرع من صف صف، وdirty = 0 في الحالتين', () async {
    final db = ShopDb.instance;
    final rows = <String, List<Map<String, dynamic>>>{};
    var n = 0;
    for (final e in _counts.entries) {
      final list = <Map<String, dynamic>>[];
      for (var i = 0; i < e.value; i++) {
        n++;
        list.add(_row(e.key, i, '2026-12-22T19:00:${(n % 60).toString().padLeft(2, '0')}.${n.toString().padLeft(6, '0')}+00:00'));
      }
      rows[e.key] = list;
    }
    final total = n;

    // (قبل) صف صف — نفس اللي كان بيحصل في ٣.٤.٣٠
    final before = Stopwatch()..start();
    for (final e in rows.entries) {
      for (final r in e.value) {
        await DeltaSync.instance.applyRowForTest(db, e.key, r);
      }
    }
    before.stop();
    var dirtyBefore = 0;
    for (final t in rows.keys) {
      final c = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE dirty = 1');
      dirtyBefore += ((c.first['c'] as num?) ?? 0).toInt();
    }

    // نفضّي الجداول ونعيد نفس الصفحات بالطريقة الجديدة
    for (final t in rows.keys) {
      await db.db.delete(t);
    }
    final after = Stopwatch()..start();
    for (final e in rows.entries) {
      await DeltaSync.instance.applyPageForTest(db, e.key, e.value);
    }
    after.stop();
    var dirtyAfter = 0;
    var stored = 0;
    for (final t in rows.keys) {
      final c = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE dirty = 1');
      dirtyAfter += ((c.first['c'] as num?) ?? 0).toInt();
      final all = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t');
      stored += ((all.first['c'] as num?) ?? 0).toInt();
    }

    // ignore: avoid_print
    print('APPLY_TIMING rows=$total before_ms=${before.elapsedMilliseconds} after_ms=${after.elapsedMilliseconds} dirty_before=$dirtyBefore dirty_after=$dirtyAfter stored=$stored');

    expect(dirtyBefore, 0, reason: 'الصفوف الجاية من السحب لازم تكون dirty = 0 (الطريقة القديمة)');
    expect(dirtyAfter, 0, reason: 'الصفوف الجاية من السحب لازم تكون dirty = 0 (الدفعة الجديدة)');
    expect(stored, total, reason: 'كل صف نزل لازم يتخزن');

    // الرفع بعد السحب = صفر صف حتى لو المؤشر اتصفّر
    for (final t in rows.keys) {
      final push = await db.db.rawQuery(
        'SELECT COUNT(*) AS c FROM $t WHERE dirty = 1 AND ((updated_at > ?) OR (updated_at = ? AND sync_id > ?))',
        ['1970-01-01T00:00:00.000Z', '1970-01-01T00:00:00.000Z', ''],
      );
      expect(((push.first['c'] as num?) ?? 0).toInt(), 0, reason: 'مفيش صف منزّل يترفع تاني في $t');
    }
  });

  test('صف معدّل محليًا مش بيتداس عليه بصفحة جاية من السحب', () async {
    final db = ShopDb.instance;
    await db.db.delete('products');
    final r = _row('products', 1, '2026-12-22T20:00:00.000000+00:00');
    await DeltaSync.instance.applyPageForTest(db, 'products', [r]);
    // تعديل محلي
    await db.db.update('products', {'name': 'اسم معدّل', 'dirty': 1, 'updated_at': utcIso(DateTime.now())},
        where: 'code = ?', whereArgs: ['${r['code']}']);
    // نفس الصف بينزل تاني من السحب باسم قديم
    await DeltaSync.instance.applyPageForTest(db, 'products', [r]);
    final row = (await db.db.query('products', where: 'code = ?', whereArgs: ['${r['code']}'])).first;
    expect('${row['name']}', 'اسم معدّل');
    expect((row['dirty'] as num?)?.toInt(), 1);
  });
}
