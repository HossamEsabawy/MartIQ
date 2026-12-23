import 'package:flutter_test/flutter_test.dart';
import 'package:appflowy_editor/appflowy_editor.dart' as af;
import 'package:martiq/main.dart';

void main() {
  group('TrialState', () {
    test('حساب نشط وفاضل أيام', () {
      final ends = DateTime.now().toUtc().add(const Duration(days: 5));
      final st = computeTrialState({
        'status': 'active',
        'trial_ends_at': ends.toIso8601String(),
        'server_now': DateTime.now().toUtc().toIso8601String(),
      }, DateTime.now().millisecondsSinceEpoch);
      expect(st.blocked, isFalse);
      expect(st.daysLeft, 5);
    });

    test('منتهي', () {
      final ends = DateTime.now().toUtc().subtract(const Duration(hours: 1));
      final st = computeTrialState({
        'status': 'active',
        'trial_ends_at': ends.toIso8601String(),
        'server_now': DateTime.now().toUtc().toIso8601String(),
      }, DateTime.now().millisecondsSinceEpoch);
      expect(st.blocked, isTrue);
      expect(st.reason, 'expired');
    });

    test('موقوف', () {
      final st = computeTrialState({'status': 'blocked'}, DateTime.now().millisecondsSinceEpoch);
      expect(st.blocked, isTrue);
      expect(st.reason, 'blocked');
    });

    test('أوفلاين ٨ أيام من غير تحقق', () {
      final ends = DateTime.now().toUtc().add(const Duration(days: 30));
      final savedAt = DateTime.now().subtract(const Duration(days: 8)).millisecondsSinceEpoch;
      final st = computeTrialState({
        'status': 'active',
        'trial_ends_at': ends.toIso8601String(),
        'server_now': DateTime.now().toUtc().subtract(const Duration(days: 8)).toIso8601String(),
      }, savedAt);
      expect(st.blocked, isTrue);
      expect(st.reason, 'needs_connection');
    });

    test('ساعة الجهاز رجعت لورا مابتزيدش المدة', () {
      final ends = DateTime.now().toUtc().subtract(const Duration(days: 2));
      final savedAt = DateTime.now().add(const Duration(days: 3)).millisecondsSinceEpoch; // مستقبل
      final st = computeTrialState({
        'status': 'active',
        'trial_ends_at': ends.toIso8601String(),
        'server_now': DateTime.now().toUtc().toIso8601String(),
      }, savedAt);
      expect(st.blocked, isTrue);
    });
  });

  group('SyncProgress', () {
    test('نسبة وعدّاد', () {
      const p = SyncProgress(phase: 'uploading', done: 500, total: 2000, uploaded: 500);
      expect(p.percent, 25);
      expect(p.ratio, closeTo(0.25, 0.001));
      expect(p.label, 'رفع 500 من 2000 · 25% · فاضل 1500');
      expect(p.running, isTrue);
    });

    test('نهاية ناجحة', () {
      const p = SyncProgress(phase: 'done', done: 1, total: 1, uploaded: 2000, downloaded: 15);
      expect(p.label, contains('رفع 2000'));
      expect(p.running, isFalse);
    });
  });

  group('سبب فشل المزامنة', () {
    test('المستخدم بيشوف عربي بس — مفيش كود ولا إنجليزي', () {
      final t = syncErrorText('PostgrestException(message: invalid input syntax, code: 22P02)');
      expect(t, isNot(contains('22P02')));
      expect(t, isNot(contains('Postgrest')));
      expect(t, isNot(contains('invalid input syntax')));
      expect(RegExp(r'[A-Za-z]{3,}').hasMatch(t), isFalse);
      expect(t.trim().isNotEmpty, isTrue);
    });

    test('رسالة سيرفر عربية مفهومة بتوصل زي ما هي', () {
      final t = syncErrorText('PostgrestException(message: الصنف «1001» غير موجود في المخزون، ولا يمكن احتسابه, code: MQS01)');
      expect(t, contains('الصنف'));
      expect(t, isNot(contains('MQS01')));
      expect(t, isNot(contains('Postgrest')));
    });

    test('خطأ الشبكة بيطلع رسالة عربية من غير تفاصيل تقنية', () {
      final t = syncErrorText('ClientException with SocketException: Connection reset by peer (OS Error: Connection reset by peer, errno = 104), address = ivjhfwuczxpcehmlxjle.supabase.co, port = 43428, uri=https://ivjhfwuczxpcehmlxjle.supabase.co/rest/v1/rpc/sync_pull');
      expect(t, contains('الاتصال'));
      expect(t, isNot(contains('supabase')));
      expect(t, isNot(contains('43428')));
      expect(t, isNot(contains('ClientException')));
    });

    test('انقطاع الشبكة ليه سبب مفهوم', () {
      expect(syncErrorText('SocketException: Failed host lookup'), contains('الاتصال بالإنترنت'));
    });
  });

  group('ربح المرتجع بيتحسب بمعادلة الخادم', () {
    // نفس فحص الخادم: abs(round(profit,2) - round(-qty*(price-cost),2)) > 0.005 يبقى مرفوض
    bool serverAccepts(double profit, double qty, double price, double cost) =>
        (round2(profit) - round2(-(qty * (price - cost)))).abs() <= 0.005;

    test('تكلفة متخزنة مقربة 33.33 والربح محسوب بـ33.333333', () {
      const qty = 12.0, price = 40.0, cost = 33.33;
      const stored = -80.000004; // محسوب بتكلفة 33.333333
      expect(serverAccepts(stored, qty, price, cost), isFalse); // الصف القديم كان بيترفض
      final sent = returnProfitOf(qty, price, cost);
      expect(sent, -80.04);
      expect(serverAccepts(sent, qty, price, cost), isTrue);
    });

    test('ربح بإشارة مقلوبة', () {
      const qty = 12.0, price = 40.0, cost = 33.33;
      const stored = 80.04;
      expect(serverAccepts(stored, qty, price, cost), isFalse);
      expect(returnProfitOf(qty, price, cost), -80.04);
    });

    test('الإجمالي = الكمية × السعر مقرّب لقرشين', () {
      expect(returnAmountOf(12, 40), 480);
      expect(returnAmountOf(3, 33.333333), 100);
      expect(round2(-(12 * (40 - 33.333333))), -80);
    });
  });

  group('فتح الملاحظات المستوردة', () {
    const raw = '{"document":{"type":"document","children":[{"type":"paragraph","data":{"delta":[{"insert":"مراجعة الجرد آخر الشهر"}]}}]}}';

    test('جذر document بيتحول لـpage والنص بيفضل زي ما هو', () {
      final doc = noteDocumentFromRaw(raw);
      expect(doc, isNotNull);
      expect(doc!['document']['type'], 'page');
      final d = af.Document.fromJson(doc);
      expect(d.root.type, 'page');
      expect(d.root.children.length, 1);
      expect(d.root.children.first.type, 'paragraph');
      expect(d.root.children.first.delta?.toPlainText(), 'مراجعة الجرد آخر الشهر');
    });

    test('جذر page بيفضل زي ما هو', () {
      final doc = noteDocumentFromRaw('{"document":{"type":"page","children":[]}}');
      expect(doc!['document']['type'], 'page');
    });

    test('محتوى متغلف مرتين بيتفك', () {
      final once = raw.replaceAll('"', '\\"');
      final doc = noteDocumentFromRaw('"$once"');
      expect(doc, isNotNull);
      expect(af.Document.fromJson(doc!).root.children.length, 1);
    });

    test('محتوى تالف بيرجع null مش استثناء', () {
      expect(noteDocumentFromRaw('not json'), isNull);
      expect(noteDocumentFromRaw('{}'), isNull);
      expect(noteDocumentFromRaw(''), isNull);
    });
  });

  group('النسخة الاحتياطية', () {
    test('الباركودات داخلة في جداول النسخة والاستعادة', () {
      expect(kBackupTables, contains('product_barcodes'));
      expect(kBackupTables, contains('notes'));
      expect(kBackupTables, contains('source_products'));
      expect(tableLabelAr('product_barcodes'), 'الباركودات');
    });
  });

  group('فحص ملف النسخة الاحتياطية', () {
    Map<String, dynamic> fileWith(Map<String, dynamic> extra) => {
          'app': 'MartIQ',
          'backupVersion': 1,
          'products': [],
          'sales': [],
          'stock_moves': [],
          ...extra,
        };

    test('مردود شراء بـtotal_cost سالب وlocal_id بالميكروثانية بيتقبل', () {
      final data = fileWith({
        'stock_moves': [
          {'code': '1001', 'qty': -2, 'unit_cost': 10, 'total_cost': -20, 'created_at': '2026-12-22T10:00:00Z', 'local_id': 1767000000000000},
        ],
      });
      expect(backupValueError(data), isNull);
    });

    test('رقم فلكي في الكمية لسه بيترفض', () {
      final data = fileWith({
        'sales': [
          {'code': '1001', 'product_name': 'صنف', 'qty': 5e14, 'unit_price': 10, 'unit_cost': 5, 'revenue': 50, 'created_at': '2026-12-22T10:00:00Z'},
        ],
      });
      expect(backupValueError(data), isNotNull);
    });

    test('باركود في ملف النسخة بيتقبل', () {
      final data = fileWith({
        'product_barcodes': [
          {'barcode': '6221031234567', 'product_code': '1001', 'created_at': '2026-12-22T10:00:00Z', 'local_id': 1767000000000001},
        ],
      });
      expect(backupValueError(data), isNull);
    });
  });

  group('حذف بيانات المحل', () {
    test('كل الجداول المحلية داخلة في المسح', () {
      for (final t in kSyncTables) {
        expect(kLocalWipeTables, contains(t));
      }
      expect(kLocalWipeTables, contains('source_products'));
      expect(kLocalWipeTables, contains('product_barcodes'));
      expect(kLocalWipeTables, contains('sync_rejects'));
    });

    test('قاعدة البيانات المقفولة بتتعرف ومش بتتحسب خطأ بيانات', () {
      expect(SyncService.isDatabaseClosed('DatabaseException(database_closed 1)'), isTrue);
      expect(SyncService.isDatabaseClosed('PostgrestException(message: denied, code: 42501)'), isFalse);
      expect(SyncService.isDatabaseClosed('SocketException: Failed host lookup'), isFalse);
    });
  });

  group('أسباب الرفض بالعربي', () {
    test('رقم أوردر مكرر', () {
      expect(rejectReasonAr('duplicate key value violates unique constraint "sales_user_order_uidx"'),
          contains('رقم الأوردر مكرر'));
    });
    test('كود صنف مستخدم', () {
      expect(rejectReasonAr('duplicate key value violates unique constraint "products_user_id_code_key"'),
          contains('كود الصنف مستخدم'));
    });
    test('باركود مكرر', () {
      expect(rejectReasonAr('duplicate key value violates unique constraint "product_barcodes_user_barcode_key"'),
          contains('الباركود'));
    });
    test('مهلة الخادم', () {
      expect(rejectReasonAr('canceling statement due to statement timeout'), contains('مهلة'));
    });
    test('رسالة عربية من قواعد الخادم تفضل زي ما هي', () {
      const m = 'ربح المرتجع غير مطابق للكمية × (السعر - التكلفة) (المتوقع -80.04)';
      expect(rejectReasonAr(m), m);
    });
    test('سبب غير معروف بيتعرض مختصر مش يتشال', () {
      final r = rejectReasonAr('some weird server text');
      expect(r, contains('some weird server text'));
    });
  });
}
