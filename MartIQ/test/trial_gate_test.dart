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

Map<String, dynamic> _acct({required DateTime ends, DateTime? serverNow, String status = 'active'}) => {
      'status': status,
      'trial_ends_at': ends.toUtc().toIso8601String(),
      'server_now': (serverNow ?? DateTime.now().toUtc()).toIso8601String(),
      'days_left': 5,
    };

void main() {
  group('بوابة الفترة التجريبية', () {
    test('تجربة سارية → التطبيق بيفتح', () {
      final ends = DateTime.now().toUtc().add(const Duration(days: 3));
      final st = computeTrialState(_acct(ends: ends), DateTime.now().millisecondsSinceEpoch);
      expect(st.blocked, isFalse);
      expect(st.daysLeft, greaterThanOrEqualTo(2));
    });

    test('التاريخ عدّى → مقفول حتى من غير نت (مفيش server_now)', () {
      final ends = DateTime.now().toUtc().subtract(const Duration(hours: 3));
      final st = computeTrialState({'status': 'active', 'trial_ends_at': ends.toIso8601String()},
          DateTime.now().subtract(const Duration(hours: 5)).millisecondsSinceEpoch);
      expect(st.blocked, isTrue);
      expect(st.reason, 'expired');
    });
  });

  group('حذف بيانات المحل', () {
    late Directory tmp;

    setUpAll(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      tmp = Directory.systemTemp.createTempSync('martiq_wipe');
      PathProviderPlatform.instance = _FakePathProvider(tmp.path);
      SharedPreferences.setMockInitialValues({});
      await ShopDb.instance.init();
    });

    tearDownAll(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('مسح كامل: تاريخ انتهاء الدعوة زي ما هو، والباقي أصفار، والتطبيق يفتح ويقفل في وقته', () async {
      final db = ShopDb.instance;
      final now = DateTime.now().toIso8601String();
      await db.db.insert('products', {
        'code': '1001', 'name': 'صنف', 'quantity': 5.0, 'avg_cost': 1.0, 'sale_price': 2.0,
        'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0,
      });
      await db.db.insert('sales', {
        'code': '1001', 'product_name': 'صنف', 'qty': 1.0, 'unit_price': 2.0, 'unit_cost': 1.0,
        'revenue': 2.0, 'gross_profit': 1.0, 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0,
      });
      await db.db.insert('notes', {'note_key': 'k1', 'title': 'م', 'content': '{}', 'plain_text': 'ن', 'created_at': now, 'updated_at': now, 'dirty': 0, 'deleted': 0});

      // الحالة المحفوظة زي ما التطبيق بيحفظها (تاريخ الدعوة)
      final ends = DateTime.now().toUtc().add(const Duration(days: 4));
      final prefs = await SharedPreferences.getInstance();
      final acct = _acct(ends: ends);
      await prefs.setString(accountScopedKey('delta_account'), jsonEncode(acct));
      await prefs.setInt(accountScopedKey('delta_account_at'), DateTime.now().millisecondsSinceEpoch);

      await db.wipeAllData();
      await db.clearSyncMarkers();

      // ١) الجداول كلها أصفار
      for (final t in kLocalWipeTables) {
        final rows = await db.db.rawQuery('SELECT COUNT(*) AS c FROM "$t"');
        expect(((rows.first['c'] as num?) ?? 0).toInt(), 0, reason: 'الجدول $t لازم يبقى فاضي بعد المسح');
      }

      // ٢) التاريخ لسه محفوظ على الجهاز زي ما هو
      final after = await DeltaSync.instance.savedAccount(prefs);
      expect(after['trial_ends_at'], acct['trial_ends_at']);

      // ٣) من غير نت: التطبيق يفتح بالتاريخ المحفوظ
      final at = prefs.getInt(accountScopedKey('delta_account_at')) ?? 0;
      final st = computeTrialState(after, at);
      expect(st.blocked, isFalse);
      expect(st.trialEnds?.toUtc(), ends.toUtc());

      // ٤) وبعد ما التاريخ يعدّي: يقفل من غير نت
      final expired = {...after, 'trial_ends_at': DateTime.now().toUtc().subtract(const Duration(minutes: 1)).toIso8601String()};
      final stExpired = computeTrialState(expired, at);
      expect(stExpired.blocked, isTrue);
      expect(stExpired.reason, 'expired');
    });
  });
}
