import 'package:flutter_test/flutter_test.dart';
import 'package:martiq/main.dart';

void main() {
  group('serverMessageOf', () {
    test('رسالة حد المحاولات من السيرفر بتتعرض زي ما هي', () {
      final e = Exception(
          'PostgrestException(message: محاولات كثيرة. حاول تاني بعد ١٥ دقيقة., code: MQS09, details: null, hint: null)');
      expect(serverMessageOf(e), 'محاولات كثيرة. حاول تاني بعد ١٥ دقيقة.');
    });

    test('رسالة سيرفر عادية', () {
      final e = Exception('PostgrestException(message: كلمة المرور غلط., code: MQS01, details: null, hint: null)');
      expect(serverMessageOf(e), 'كلمة المرور غلط.');
    });

    test('خطأ شبكة مفيش له رسالة سيرفر', () {
      expect(serverMessageOf(Exception('SocketException: Failed host lookup')), '');
      expect(serverMessageOf(Exception('wrong password')), '');
    });
  });
}
