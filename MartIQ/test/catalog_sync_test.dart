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

/// عميل مزيف بيراقب حجم الدفعات وصفحات السحب بدل ما يروح للسيرفر.
class _FakeClient {
  final List<String> upserts = [];
  final List<String> ranges = [];
  final Map<String, List<Map<String, dynamic>>> serverRows = {};
  final List<Map<String, dynamic>> pushedRows = [];
  _FakeTable from(String name) => _FakeTable(this, name);
}

class _FakeTable {
  _FakeTable(this.client, this.name);
  final _FakeClient client;
  final String name;
  Future<void> upsert(dynamic payload, {String? onConflict}) async {
    final rows = (payload as List).cast<Map<String, dynamic>>();
    client.upserts.add('$name:${rows.length}:${onConflict ?? ''}');
    client.pushedRows.addAll(rows);
  }

  _FakeTable select(String cols) => this;
  _FakeTable eq(String k, Object v) => this;
  _FakeTable order(String k, {bool ascending = true}) => this;
  Future<List<dynamic>> range(int a, int b) async {
    client.ranges.add('$name:$a-$b');
    return client.serverRows[name] ?? const [];
  }
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tmp = Directory.systemTemp.createTempSync('martiq_catalog');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    SharedPreferences.setMockInitialValues({});
    await ShopDb.instance.init();
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('الكتالوج والباركود: ٣٠٠٠ صف لكل جدول في دفعات ٥٠٠ وصفحة سحب ٥٠٠٠', () async {
    final db = ShopDb.instance;
    final now = DateTime.now().toIso8601String();
    await db.db.delete('source_products');
    await db.db.delete('product_barcodes');
    for (var i = 0; i < 3000; i++) {
      await db.db.insert('source_products', {
        'source_code': '${1000 + i}', 'product_name': 'صنف $i', 'created_at': now, 'updated_at': now,
        'dirty': 1, 'deleted': 0, 'local_id': i + 1,
      });
      await db.db.insert('product_barcodes', {
        'barcode': '2000$i', 'product_code': '${1000 + i}', 'created_at': now, 'updated_at': now,
        'dirty': 1, 'deleted': 0, 'local_id': i + 1,
      });
    }

    final client = _FakeClient();
    final sw = Stopwatch()..start();
    await db.syncSourceProducts(client, '00000000-0000-0000-0000-000000000000');
    await db.syncProductBarcodes(client, '00000000-0000-0000-0000-000000000000');
    sw.stop();

    final sourceUpserts = client.upserts.where((u) => u.startsWith('source_products:')).toList();
    final barcodeUpserts = client.upserts.where((u) => u.startsWith('product_barcodes:')).toList();
    // ignore: avoid_print
    print('CATALOG ms=${sw.elapsedMilliseconds} source_upserts=${sourceUpserts.length} barcode_upserts=${barcodeUpserts.length} '
        'batches=${sourceUpserts.map((u) => u.split(':')[1]).join(",")} ranges=${client.ranges.join("|")}');

    // ٦ دفعات ٥٠٠ لكل جدول = ٦ طلبات بس بدل ٣٠٠٠
    expect(sourceUpserts.length, 6);
    expect(barcodeUpserts.length, 6);
    for (final u in [...sourceUpserts, ...barcodeUpserts]) {
      expect(u.split(':')[1], '${kCatalogBatch}');
    }
    expect(sourceUpserts.first.endsWith('user_id,source_code'), isTrue);
    expect(barcodeUpserts.first.endsWith('user_id,barcode'), isTrue);

    // السحب بصفحة الدلتا
    expect(client.ranges, contains('source_products:0-${kCatalogPage - 1}'));
    expect(client.ranges, contains('product_barcodes:0-${kCatalogPage - 1}'));
    expect(kCatalogPage, 1000, reason: 'سقف PostgREST — أكبر من كده بيرجع ١٠٠٠ صف ونضيّع الباقي');

    // مفيش صف ضايع، وكله بقى dirty = 0
    for (final t in ['source_products', 'product_barcodes']) {
      final rows = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t');
      final dirty = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE dirty = 1');
      expect(((rows.first['c'] as num?) ?? 0).toInt(), 3000, reason: '$t: مفيش صف ضايع');
      expect(((dirty.first['c'] as num?) ?? 0).toInt(), 0, reason: '$t: كله اترفع');
    }
    // نفس شكل البيانات اللي بيتبعت
    final sample = client.pushedRows.firstWhere((r) => r.containsKey('source_code'));
    expect(sample.keys.toSet(), {'user_id', 'source_code', 'product_name', 'local_id', 'deleted'});
  });

  test('السحب بيكمل بعد صفحة كاملة ١٠٠٠ صف (مفيش صف بيضيع)', () async {
    final db = ShopDb.instance;
    await db.db.delete('source_products');
    final client = _FakeClient();
    client.serverRows['source_products'] = [
      for (var i = 0; i < 1500; i++)
        {'source_code': '${5000 + i}', 'product_name': 'م$i', 'updated_at': '2026-12-22T20:00:00Z', 'deleted': false},
    ];
    await db.syncSourceProducts(_PagedClient(client), '00000000-0000-0000-0000-000000000000');
    final rows = await db.db.rawQuery('SELECT COUNT(*) AS c FROM source_products');
    expect(((rows.first['c'] as num?) ?? 0).toInt(), 1500);
    expect(client.ranges.where((r) => r.startsWith('source_products:')).length, greaterThanOrEqualTo(2));
  });

  test('دفعة فشلت: الصفوف تفضل dirty وتتعاد', () async {
    final db = ShopDb.instance;
    await db.db.delete('source_products');
    final now = DateTime.now().toIso8601String();
    for (var i = 0; i < 3; i++) {
      await db.db.insert('source_products', {
        'source_code': '90$i', 'product_name': 'x$i', 'created_at': now, 'updated_at': now,
        'dirty': 1, 'deleted': 0, 'local_id': i + 1,
      });
    }
    final failing = _FailingClient();
    await db.syncSourceProducts(failing, '00000000-0000-0000-0000-000000000000');
    final dirty = await db.db.rawQuery('SELECT COUNT(*) AS c FROM source_products WHERE dirty = 1');
    expect(((dirty.first['c'] as num?) ?? 0).toInt(), 3);
  });
}

/// بيرجّع صفحات بحد أقصى ١٠٠٠ صف زي PostgREST بالظبط.
class _PagedClient {
  _PagedClient(this.inner);
  final _FakeClient inner;
  _PagedTable from(String name) => _PagedTable(inner, name);
}

class _PagedTable extends _FakeTable {
  _PagedTable(super.client, super.name);
  @override
  Future<List<dynamic>> range(int a, int b) async {
    client.ranges.add('$name:$a-$b');
    final all = client.serverRows[name] ?? const [];
    if (a >= all.length) return const [];
    final end = (a + 1000) > all.length ? all.length : a + 1000;
    return all.sublist(a, end);
  }
}

class _FailingClient {
  _FakeTable from(String name) => _ThrowingTable(_FakeClient(), name);
}

class _ThrowingTable extends _FakeTable {
  _ThrowingTable(super.client, super.name);
  @override
  Future<void> upsert(dynamic payload, {String? onConflict}) async => throw Exception('network down');
}
