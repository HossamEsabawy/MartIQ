import 'package:flutter_test/flutter_test.dart';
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
    test('بيظهر كود الخادم ورسالته مش رسالة عامة', () {
      final t = syncErrorText('PostgrestException(message: invalid input syntax, code: 22P02)');
      expect(t, contains('22P02'));
      expect(t, contains('invalid input syntax'));
      expect(t, isNot('حدثت مشكلة، حاول مرة أخرى'));
    });

    test('انقطاع الشبكة ليه سبب مفهوم', () {
      expect(syncErrorText('SocketException: Failed host lookup'), contains('الاتصال بالإنترنت'));
    });
  });
}
