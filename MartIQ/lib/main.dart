import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kReleaseMode, kDebugMode, compute, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as sqlc;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:appflowy_editor/appflowy_editor.dart' as af;
import 'guide_content.dart';

/// لوحة ألوان واحدة للتطبيق، نسخة فاتحة ونسخة داكنة.
/// الوضع الداكن مبني على طبقات: قاعدة أغمق، وبطاقات أفتح منها درجة، وحقول ونوافذ أفتح درجة كمان.
class Palette {
  final Color base;
  final Color surface;
  final Color surfaceAlt;
  final Color line;
  final Color ink;
  final Color inkSoft;
  final Color brand;
  final Color accent;
  final Color onBrand;
  final Color brandSoft;
  final Color warnSurface;
  final Color warnInk;
  final Color danger;
  final Color dangerSoft;
  final Color onDanger;
  const Palette({
    required this.base,
    required this.surface,
    required this.surfaceAlt,
    required this.line,
    required this.ink,
    required this.inkSoft,
    required this.brand,
    required this.accent,
    required this.onBrand,
    required this.brandSoft,
    required this.warnSurface,
    required this.warnInk,
    required this.danger,
    required this.dangerSoft,
    required this.onDanger,
  });
}

const lightPalette = Palette(
  base: Color(0xFFF4F6F5),
  surface: Color(0xFFFFFFFF),
  surfaceAlt: Color(0xFFF7F9F8),
  line: Color(0xFFE4E9E6),
  ink: Color(0xFF203449),
  inkSoft: Color(0xFF718096),
  brand: Color(0xFF203449),
  accent: Color(0xFF5E7F6E),
  onBrand: Color(0xFFFFFFFF),
  brandSoft: Color(0xFFE9EFEC),
  warnSurface: Color(0xFFFDF3E3),
  warnInk: Color(0xFF8A4B00),
  danger: Color(0xFF6E2B36),
  dangerSoft: Color(0xFFF3E7E9),
  onDanger: Color(0xFFFFFFFF),
);

const darkPalette = Palette(
  base: Color(0xFF0E161D),
  surface: Color(0xFF16212A),
  surfaceAlt: Color(0xFF1E2B35),
  line: Color(0xFF293844),
  ink: Color(0xFFE6EDF2),
  inkSoft: Color(0xFF9BABB7),
  brand: Color(0xFF2C4A63),
  accent: Color(0xFF5E8C76),
  onBrand: Color(0xFFF3F7FA),
  brandSoft: Color(0xFF1B2A35),
  warnSurface: Color(0xFF302617),
  warnInk: Color(0xFFE9C68C),
  danger: Color(0xFFD8AAAE),
  dangerSoft: Color(0xFF2C1D20),
  onDanger: Color(0xFF2A171B),
);

/// الوضع الحالي؛ بيتغير من الإعدادات من غير إعادة تشغيل.
final ValueNotifier<Palette> activePalette = ValueNotifier<Palette>(lightPalette);

/// فاتح / داكن / تلقائي — الافتراضي تلقائي، ولكل حساب اختياره.
final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

ThemeMode themeModeFrom(String v) => v == 'dark' ? ThemeMode.dark : (v == 'light' ? ThemeMode.light : ThemeMode.system);

String themeModeValue(ThemeMode m) => m == ThemeMode.dark ? 'dark' : (m == ThemeMode.light ? 'light' : 'system');

Future<void> loadThemeMode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    appThemeMode.value = themeModeFrom(prefs.getString(accountScopedKey('theme_mode')) ?? 'system');
  } catch (_) {}
}

ThemeData martiqTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? darkPalette : lightPalette;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: p.base,
    // ألوان الهوية صريحة — مفيش ألوان افتراضية (وردي/بنفسجي) بتتسرب للأزرار
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: p.brand,
      onPrimary: p.onBrand,
      primaryContainer: p.brandSoft,
      onPrimaryContainer: p.ink,
      secondary: p.accent,
      onSecondary: p.onBrand,
      secondaryContainer: p.brandSoft,
      onSecondaryContainer: p.ink,
      tertiary: p.accent,
      onTertiary: p.onBrand,
      error: p.danger,
      onError: p.onDanger,
      surface: p.surface,
      onSurface: p.ink,
      surfaceContainerHighest: p.surfaceAlt,
      onSurfaceVariant: p.inkSoft,
      outline: p.line,
      outlineVariant: p.line,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: p.ink,
      onInverseSurface: p.surface,
      inversePrimary: p.accent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 92),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: TextStyle(color: p.ink, fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.35),
      contentTextStyle: TextStyle(color: p.ink, fontSize: 13.5, height: 1.65),
    ),
    appBarTheme: AppBarTheme(backgroundColor: p.base, foregroundColor: p.ink, elevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.accent.withValues(alpha: .20),
      height: 68,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
        fontSize: 10,
        height: 1.15,
        letterSpacing: 0,
        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
        color: states.contains(WidgetState.selected) ? p.ink : p.inkSoft,
      )),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceAlt,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      suffixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    ),
    dividerColor: p.line,
    dividerTheme: DividerThemeData(color: p.line),
    // مفاتيح التشغيل والاختيار: ألوان واضحة في الوضعين، مش لون غامق على غامق
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.onBrand : p.inkSoft),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.accent : p.surfaceAlt),
      trackOutlineColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.accent : p.inkSoft.withValues(alpha: .55)),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.accent : p.surfaceAlt),
      checkColor: WidgetStatePropertyAll(p.onBrand),
      side: BorderSide(color: p.inkSoft.withValues(alpha: .55), width: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.accent : p.inkSoft),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surfaceAlt,
      contentTextStyle: TextStyle(color: p.ink, fontSize: 13.5, fontWeight: FontWeight.w600),
      actionTextColor: p.accent,
      behavior: SnackBarBehavior.floating,
    ),
    filledButtonTheme: FilledButtonThemeData(style: ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? p.line : null),
      foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? p.inkSoft : null),
    )),
    // أزرار النص (زي «إلغاء» في النوافذ): لون واضح في الوضعين، مش أزرق غامق على غامق
    textButtonTheme: TextButtonThemeData(style: ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? p.inkSoft.withValues(alpha: .5) : p.ink),
      textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
    )),
    outlinedButtonTheme: OutlinedButtonThemeData(style: ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? p.inkSoft : null),
      side: WidgetStatePropertyAll(BorderSide(color: p.line)),
    )),
  );
}

Palette get palette => activePalette.value;

Color get navy => palette.ink;
Color get sage => palette.accent;
Color get bg => palette.base;
Color get muted => palette.inkSoft;
Color get card => palette.surface;
Color get fieldBg => palette.surfaceAlt;
Color get lineColor => palette.line;
Color get brandFill => palette.brand;
Color get onBrand => palette.onBrand;
Color get softFill => palette.brandSoft;
Color get line => palette.line;
Color get onDanger => palette.onDanger;
Color get warnSurface => palette.warnSurface;
Color get warnInk => palette.warnInk;
Color get danger => palette.danger;
Color get dangerSoft => palette.dangerSoft;

/// لون ختم التوثيق في كارت المدير: ثابت، مش بيتغير مع الوضع الفاتح أو الغامق.
const Color kVerifySeal = Color(0xFF5E8C76);
/// أزرق العلامة لجزء «IQ» — أفتح في الوضع الداكن عشان يبان.
Color get brandBlue => activePalette.value == darkPalette ? const Color(0xFF5CB3FF) : const Color(0xFF2489DC);

/// أزرق هادي للنصوص المميزة (البريد الإلكتروني وكود التفعيل) — مقروء ومش فاقع.
Color get accentInk => activePalette.value == darkPalette ? const Color(0xFF8FC3E8) : const Color(0xFF2F6B93);

/// اسم التطبيق بلونين: «Mart» بلون النص الأساسي و«IQ» بأزرق العلامة.
Widget brandWordmark({double size = 22, FontWeight weight = FontWeight.w900, TextAlign align = TextAlign.center}) => Text.rich(
  textAlign: align,
  textDirection: TextDirection.ltr,
  TextSpan(children: [
    TextSpan(text: 'Mart', style: TextStyle(fontSize: size, fontWeight: weight, color: navy, letterSpacing: .3)),
    TextSpan(text: 'IQ', style: TextStyle(fontSize: size, fontWeight: weight, color: brandBlue, letterSpacing: .3)),
  ]),
);

final money = NumberFormat('#,##0.##', 'en');

/// نص الخطأ اللي رجّعه السيرفر (لو موجود) — بنعرضه للمستخدم بدل رسالة عامة.
/// مثال: «محاولات كثيرة. حاول تاني بعد ١٥ دقيقة.» من حد المحاولات (MQS09).
String serverMessageOf(Object e) {
  final raw = '$e';
  final m = RegExp(r'message:\s*(.+?),\s*(code|details|hint):').firstMatch(raw);
  final text = (m?.group(1) ?? '').trim();
  // رسائل الشبكة/الجلسة مش رسالة سيرفر مفهومة: بنسيبها للرسالة العامة
  if (text.isEmpty || text.contains('SocketException') || text.toLowerCase().contains('exception:')) return '';
  // رسالة السيرفر بتوصل للمستخدم لو عربية مفهومة بس — مفيش إنجليزي ولا أسماء جداول
  if (!RegExp(r'[\u0600-\u06FF]').hasMatch(text)) return '';
  if (RegExp(r'[A-Za-z]{3,}').hasMatch(text)) return '';
  return text;
}

/// مصير الجلسة بعد أي خطأ شكله «انتهت الجلسة».
/// القاعدة: فشل الشبكة مش جلسة منتهية. وبنحاول نجدد التوكن مرة قبل أي خروج،
/// لأن التوكن بيخلص بعد ١٥ دقيقة والتجديد التلقائي بيقف والتطبيق في الخلفية.
enum SessionOutcome { keep, ended }

/// كود الحالة لو موجود في نص الخطأ (401/403/500...).
int? _statusCodeOf(Object e) {
  final m = '$e'.toLowerCase();
  final a = RegExp(r'statuscode:\s*(\d{3})').firstMatch(m)?.group(1);
  final b = a ?? RegExp(r'\b(\d{3})\b').firstMatch(m)?.group(1);
  final n = int.tryParse(b ?? '');
  return (n != null && n >= 400 && n <= 599) ? n : null;
}

/// الرفض الحقيقي: التوكن نفسه مرفوض من السيرفر (401/403 أو نص صريح).
bool refreshRejected(Object e) {
  final m = '$e'.toLowerCase();
  if (m.contains('invalid refresh token') || m.contains('refresh token not found') ||
      m.contains('refresh_token_not_found') || m.contains('invalid_grant') ||
      m.contains('token has been revoked') || m.contains('session_not_found') ||
      m.contains('refresh token is expired')) return true;
  final sc = _statusCodeOf(e);
  return sc == 401 || sc == 403;
}

/// فشل مؤقت: شبكة أو خطأ سيرفر (5xx). مش سبب لإنهاء الجلسة.
bool refreshTransient(Object e, bool Function(Object) isNetworkError) {
  if (isNetworkError(e)) return true;
  final sc = _statusCodeOf(e);
  return sc != null && sc >= 500;
}

Future<SessionOutcome> decideSessionOutcome({
  required Object error,
  required Future<void> Function() refresh,
  required bool Function(Object) isNetworkError,
  Duration retryDelay = const Duration(seconds: 2),
}) async {
  if (isNetworkError(error)) return SessionOutcome.keep;
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      await refresh();
      return SessionOutcome.keep;
    } catch (e) {
      // شبكة أو سيرفر: مفيش خروج، الجلسة زي ما هي والمحاولة بعدين
      if (refreshTransient(e, isNetworkError)) return SessionOutcome.keep;
      // رفض: بناخد فرصة تانية قبل ما نحكم
      if (refreshRejected(e) && attempt == 0) {
        await Future<void>.delayed(retryDelay);
        continue;
      }
      if (refreshRejected(e)) return SessionOutcome.ended;
      // خطأ غامض: مش بنطرد حد
      return SessionOutcome.keep;
    }
  }
  return SessionOutcome.keep;
}

/// كل مبلغ بيتحسب من ضرب كمية × سعر بيتقرب لقرشين قبل ما يتخزن أو يترفع.
/// من غير كده ٦٩٥.٠٣٠٠٠٠٠٠٠٠٠١ بيروح للسيرفر وبيتكسر على قيد total_cost.
/// أي وقت بيروح للسيرفر لازم UTC. الصفوف محفوظة بالتوقيت المحلي،
/// فبنحولها هنا بدل ما نبعت ساعة الجهاز على إنها UTC.
String utcIso(Object? raw) {
  final v = '${raw ?? ''}'.trim();
  if (v.isEmpty) return v;
  final dt = DateTime.tryParse(v);
  if (dt == null) return v;
  if (dt.isUtc) return dt.toIso8601String();
  return dt.toUtc().toIso8601String();
}

/// رفض بوابة الوصول: الحساب محتاج كود تفعيل ساري — مش خطأ بيانات.
/// بنعتمد على اسم السياسة، مش على 42501 لوحده (نفس الكود بيرجع من trigger المرتجعات).
bool isAccessGateError(Object e) => '$e'.toLowerCase().contains('access_gate');

/// سبب رفض الصف بالعربي، من رسالة الخادم نفسها.
/// أي سبب معروف بيترجم، وأي رسالة عربية من قواعد الخادم بتتعرض زي ما هي،
/// وأي سبب مش معروف بيتعرض مختصر بدل ما يتشال.
String rejectReasonAr(String raw) {
  final msg = raw.trim();
  if (msg.isEmpty) return 'الخادم رفض السطر';
  final low = msg.toLowerCase();
  // رسائل قواعد الخادم عندنا عربية أصلاً: تتعرض زي ما هي
  if (RegExp(r'[\u0600-\u06FF]').hasMatch(msg)) return msg;
  if (low.contains('sales_user_order_uidx')) return 'رقم الأوردر مكرر على الخادم — كل سطر لازم رقم أوردر مختلف';
  if (low.contains('product_barcodes_user_barcode_key')) return 'الباركود مسجل بالفعل على الخادم';
  if (low.contains('products_user_id_code_key')) return 'كود الصنف مستخدم بالفعل على الخادم';
  if (low.contains('sales_user_device_local_uidx')) return 'البيعة مسجلة بالفعل على الخادم';
  if (low.contains('duplicate key') || low.contains('23505')) return 'السطر مكرر على الخادم';
  if (low.contains('foreign key') || low.contains('23503')) return 'السطر مرتبط ببيانات غير موجودة على الخادم';
  if (low.contains('statement timeout') || low.contains('57014')) return 'تأخر الخادم في الرد (مهلة) — ستُعاد المحاولة تلقائيًا';
  if (low.contains('not-null') || low.contains('23502')) return 'بيانات ناقصة في السطر';
  if (low.contains('check constraint') || low.contains('23514')) return 'قيمة مرفوضة حسب قواعد الخادم';
  if (low.contains('invalid input syntax') || low.contains('22p02')) return 'قيمة بصيغة غير صحيحة في السطر';
  if (low.contains('permission denied') || low.contains('42501')) return 'مرفوض: صلاحية أو تفعيل الحساب';
  if (low.contains('jwt') || low.contains('session')) return 'انتهت الجلسة — يُرجى تسجيل الدخول من جديد';
  if (low.contains('schema cache') || low.contains('does not exist') || low.contains('relation')) {
    return 'الخادم لا يجد الجدول أو العمود المطلوب';
  }
  // سبب مش معروف: نعرضه مختصر بدل ما نخفيه
  final short = msg.length > 120 ? '${msg.substring(0, 120)}…' : msg;
  return 'رفض الخادم: $short';
}

double round2(num v) {
  final d = v.toDouble();
  if (!d.isFinite) return 0;
  return (d * 100).roundToDouble() / 100;
}

/// إجمالي المرتجع بنفس معادلة الخادم: الكمية × السعر، مقرّب لقرشين.
double returnAmountOf(num qty, num unitPrice) => round2(numOf(qty) * numOf(unitPrice));

/// ربح المرتجع بنفس معادلة الخادم بالحرف: -(الكمية × (السعر - التكلفة))، مقرّب لقرشين.
/// الخادم بيرفض أي صف الربح فيه مش مطابق للقيم اللي في الصف نفسه.
double returnProfitOf(num qty, num unitPrice, num unitCost) =>
    round2(-(numOf(qty) * (numOf(unitPrice) - numOf(unitCost))));

/// مفتاح مقارنة أسماء الأصناف: بيتجاهل التشكيل والهمزات والتاء المربوطة والمسافات الزيادة.
String nameKey(String v) {
  var t = v.trim().toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '');
  t = t.replaceAll(RegExp('[إأآٱ]'), 'ا');
  t = t.replaceAll('ى', 'ي');
  t = t.replaceAll('ة', 'ه');
  t = t.replaceAll('ؤ', 'و');
  t = t.replaceAll('ئ', 'ي');
  t = t.replaceAll(RegExp(r'\s+'), ' ');
  return t;
}
const appVersion = '3.4.3';
const int appBuildNumber = 228;
const String appBuildDate = '2026-12-20';
const developerName = 'Hossam Elsabawy';
const commonPasswords = <String>{
  '12345678','123456789','1234567890','password','password1','qwerty123','11111111',
  '12341234','abc12345','iloveyou','admin123','welcome1','letmein1','00000000',
  '123123123','pass1234','test1234','martiq123','shop1234','aaaaaaaa'
};
String fmtDate(Object? value) {
  if (value == null) return '-';
  final d = DateTime.tryParse(value.toString());
  return d == null ? '-' : DateFormat('yyyy/MM/dd').format(d);
}
double numOf(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? 0;
  return 0;
}

/// متوسط التكلفة لكل كود من صفوف المخزون — نفس الرقم اللي شاشة المخزون بتعرضه.
Map<String, double> avgCostByCode(List<Map<String, Object?>> products) =>
    { for (final p in products) '${p['code']}': numOf(p['avg_cost']) };

/// الإيراد = الكمية × سعر البيع المحفوظ على البيعة.
double saleRevenueOf(Map<String, Object?> s) {
  if (s['revenue'] != null) return numOf(s['revenue']);
  final price = s['unit_price'];
  return price == null ? 0 : numOf(s['qty']) * numOf(price);
}

/// صافي اليوم: إيراد وربح مبيعات النهاردة، ناقص مرتجعات مبيعات النهاردة بس.
/// مرتجعات المشتريات مستثناة (مالهاش علاقة بالإيراد والربح)، والمصروفات مش داخلة هنا.
/// الربح ممكن يبقى سالب لو المرتجعات أكبر من ربح اليوم — بنسيبها بالسالب مش بنلزقها على صفر.
({double revenue, double profit, double returnsAmount}) dayNetOf({
  required List<Map<String, Object?>> sales,
  required List<Map<String, Object?>> returns,
  required Map<String, double> avgByCode,
  required bool Function(Object?) isToday,
  required double Function(Map<String, Object?>) revenueOf,
}) {
  var revenue = 0.0;
  var profit = 0.0;
  var returnsAmount = 0.0;
  for (final r in sales) {
    if (!isToday(r['created_at'])) continue;
    revenue += revenueOf(r);
    profit += saleProfitOf(r, avgByCode) ?? 0;
  }
  for (final r in returns) {
    if ('${r['kind']}' != 'sale') continue;
    if (!isToday(r['created_at'])) continue;
    returnsAmount += numOf(r['amount']);
    profit += numOf(r['profit_delta']);
  }
  return (revenue: revenue - returnsAmount, profit: profit, returnsAmount: returnsAmount);
}

/// الربح = الإيراد − (الكمية × متوسط التكلفة في المخزون).
/// لو الصنف مش موجود بنرجع للتكلفة المحفوظة على البيعة، ولو الاتنين مش موجودين بيرجع null.
double? saleProfitOf(Map<String, Object?> s, Map<String, double> avgByCode) {
  final price = s['unit_price'];
  if (price == null) return null;
  final code = '${s['code']}';
  final avg = avgByCode.containsKey(code) ? avgByCode[code] : (s['unit_cost'] == null ? null : numOf(s['unit_cost']));
  if (avg == null) return null;
  return numOf(s['qty']) * (numOf(price) - avg);
}

const supabaseUrl = 'https://ivjhfwuczxpcehmlxjle.supabase.co';
/// جلسة Supabase بتتخزن في تخزين مشفر (Keystore) مش في SharedPreferences العادي.
class SecureSessionStorage extends LocalStorage {
  static const _key = 'martiq_supabase_session';
  static const _store = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  @override Future<void> initialize() async {}

  @override Future<bool> hasAccessToken() async {
    try { return (await _store.read(key: _key)) != null; } catch (_) { return false; }
  }

  @override Future<String?> accessToken() async {
    try { return await _store.read(key: _key); } catch (_) { return null; }
  }

  @override Future<void> persistSession(String persistSessionString) =>
      _store.write(key: _key, value: persistSessionString);

  @override Future<void> removePersistedSession() async {
    try { await _store.delete(key: _key); } catch (_) {}
  }
}

const supabaseAnonKey = 'sb_publishable_e5uiMI-cpCjIQN6mHaSjQQ_uIj1B9UQ';

// true لما Supabase يشتغل. لو النت وقع أو التهيئة فشلت، التطبيق بيكمل محلي بالكامل.
/// قرار بوابة التفعيل من رد السيرفر — دالة نقية عشان تتختبر لوحدها.
class InviteDecision {
  final bool blocked;
  final String reason;
  final DateTime? expiresAt;
  final DateTime? serverNow;
  final String code;
  /// رد ناقص أو «سليم» من غير تاريخ انتهاء
  final bool incomplete;
  const InviteDecision({required this.blocked, required this.reason, this.expiresAt, this.serverNow, this.code = '', this.incomplete = false});
}

InviteDecision decideInviteFromServer(Object? res, {String fallbackCode = ''}) {
  bool? valid;
  var reason = '';
  DateTime? until;
  DateTime? serverNow;
  var code = fallbackCode;
  if (res is Map) {
    final v = res['valid'];
    if (v is bool) valid = v;
    reason = '${res['reason'] ?? ''}'.trim();
    until = DateTime.tryParse('${res['expires_at'] ?? ''}');
    serverNow = DateTime.tryParse('${res['server_now'] ?? ''}');
    final c = res['code'];
    if (c is String && c.trim().isNotEmpty) code = c.trim();
  }
  // حساب مستثنى من الدعوات (مالك/أدمن/حساب قديم): مفتوح من غير تاريخ انتهاء
  if (valid == true && reason == 'exempt') {
    return InviteDecision(blocked: false, reason: 'exempt', expiresAt: until ?? DateTime.now().add(const Duration(days: 3650)), serverNow: serverNow, code: code);
  }
  // مفيش «سليم» افتراضي ومفيش تاريخ مخترع: أي رد مش مفهوم = مقفول
  if (valid == null || (valid == true && until == null)) {
    return InviteDecision(blocked: true, reason: 'unknown', code: code, incomplete: true);
  }
  final expired = inviteExpiredAt(until, serverNow ?? DateTime.now());
  return InviteDecision(
    blocked: !valid || expired,
    reason: expired ? 'expired' : reason,
    expiresAt: until,
    serverNow: serverNow,
    code: code,
  );
}

/// للتستات بس: بتخلي بوابة التفعيل ما تمنعش الكتابة في اختبارات الشاشات.
/// مقفول دايمًا في نسخة الإنتاج (const من البيئة)، وبيتفتح في التستات بس.
const bool kInviteGateBypassEnv = bool.fromEnvironment('MARTIQ_TEST_INVITE_BYPASS');
bool inviteGateBypassForTests = kInviteGateBypassEnv;

bool cloudReady = false;
bool _supabaseInited = false;

/// إظهار اسم المحل في الشريط العلوي بدل اسم التطبيق. الافتراضي مقفول، ولكل حساب اختياره.
final ValueNotifier<bool> shopNameInBar = ValueNotifier<bool>(false);
final ValueNotifier<String> shopNameValue = ValueNotifier<String>('MartIQ');

/// تهيئة السحابة، آمنة تتكرر: بتتنادى في البوت وكل ما النت يرجع.
Future<bool> ensureCloud({bool sync = true}) async {
  if (cloudReady) return true;
  try {
    if (!_supabaseInited) {
      try {
        await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey, authOptions: FlutterAuthClientOptions(localStorage: SecureSessionStorage())).timeout(const Duration(seconds: 10));
      } catch (e) {
        if (!'$e'.toLowerCase().contains('already')) rethrow;
      }
      _supabaseInited = true;
    }
    cloudReady = true;
    AccountStore.instance.watchAuthState();
    await AccountStore.instance.afterCloudReady();
    // الجلسة الحقيقية بقت معروفة: نضمن إن الملف المفتوح بتاع صاحبها قبل أي مزامنة
    await ShopDb.instance.ensureFor(AccountStore.instance.sessionKey);
    if (sync) SyncService.syncNow();
    // آخر فتح للتطبيق + التأكد إن الجلسة لسه سارية
    unawaited(touchLastSeen());
    unawaited(guardSession());
    return true;
  } catch (e) {
    logIt('MartIQ cloud init: $e');
    cloudReady = false;
    return false;
  }
}

/// بيتأكد من كلمة سر الأدمن نفسه على السيرفر قبل أي عملية خطيرة.
Future<bool> confirmAdminPassword(BuildContext context, String title) async {
  final ctrl = TextEditingController();
  String? fieldError;
  var busy = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      Future<void> submit() async {
        final v = ctrl.text;
        // فاضية + تأكيد = رسالة تحقق على الخانة. أي خروج تاني = مفيش رسالة خالص.
        if (v.trim().isEmpty) { setLocal(() => fieldError = 'اكتب كلمة المرور'); return; }
        if (passwordHasControlChars(v)) { setLocal(() => fieldError = 'كلمة المرور تحتوي على حرف غير مسموح'); return; }
        setLocal(() { busy = true; fieldError = null; });
        try {
          final email = Supabase.instance.client.auth.currentUser?.email ?? '';
          if (email.isEmpty) throw Exception('no session');
          await Supabase.instance.client.auth.signInWithPassword(email: email, password: v).timeout(const Duration(seconds: 20));
          if (ctx.mounted) Navigator.pop(ctx, true);
        } catch (e) {
          logIt('MartIQ admin password check: $e');
          // كلمة المرور غير صحيحة: الرسالة جوه النافذة والنافذة تفضل مفتوحة
          if (ctx.mounted) setLocal(() { busy = false; fieldError = 'كلمة المرور غير صحيحة'; });
        }
      }
      return AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('اكتب كلمة المرور الخاصة بك للمتابعة', style: TextStyle(fontSize: 12.5, color: muted, height: 1.5)),
          const SizedBox(height: 10),
          TextField(
            controller: ctrl,
            obscureText: true,
            autofocus: true,
            enabled: !busy,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => submit(),
            onChanged: (_) { if (fieldError != null) setLocal(() => fieldError = null); },
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'كلمة المرور',
              errorText: fieldError,
              filled: true,
              fillColor: fieldBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: line)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: line)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: sage, width: 1.4)),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: busy ? null : submit, child: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('تأكيد', style: TextStyle(fontWeight: FontWeight.w800))),
        ],
      );
    }),
  );
  ctrl.dispose();
  return ok == true;
}

const String kGenericError = 'حدثت مشكلة، حاول مرة أخرى';

/// دخول السحابة من نفس شاشة التطبيق، مع قفل المحاولات على السيرفر.
Future<AuthResponse> martiqSignIn({
  required String email,
  required String password,
}) async {
  final client = Supabase.instance.client;
  try {
    final result = await client.functions.invoke(
      'auth-login',
      body: {'email': email.trim(), 'password': password},
    );
    final data = result.data;
    if (data is! Map ||
        data['refresh_token'] is! String ||
        data['access_token'] is! String) {
      throw const AuthException(kGenericError);
    }
    return await client.auth.setSession(
      data['refresh_token'] as String,
      accessToken: data['access_token'] as String,
    );
  } on FunctionException catch (e) {
    final details = e.details;
    final code = details is Map ? details['code'] : null;
    // لوج واضح للرد الحقيقي من السيرفر (من غير كلمة المرور)
    logIt('MartIQ auth-login: status=${e.status} code=$code details=$details');
    if (e.status == 429 && code == 'login_locked' && details is Map) {
      final message = details['message'];
      if (message is String && message.isNotEmpty) {
        throw AuthException(message, statusCode: '429', code: 'login_locked');
      }
    }
    if (code == 'invalid_credentials') {
      throw const AuthException('Invalid login credentials', code: 'invalid_credentials');
    }
    if (code == 'email_not_confirmed') {
      throw const AuthException('Email not confirmed', code: 'email_not_confirmed');
    }
    throw const AuthException(kGenericError);
  }
}


// ===== قفل الحساب =====
/// قفل الحساب: ٦ أرقام، مربوط بالحساب نفسه مش بالجهاز.
/// النسخة (verifier) بتتحسب على الجهاز وبتتخزن على السيرفر، والجهاز بيحتفظ بنسخة
/// منها عشان القفل يفتح أوفلاين من غير نت. القفل ده سدّ أمام اللي شايل الموبايل،
/// مش حماية من جهاز مروّت — الحماية دي في تشفير قاعدة البيانات.
/// ٦ أرقام مش ٤: المقارنة بتحصل محليًا، فأي حد معاه جلسة سليمة يقدر يقرا النسخة
/// ويجرّب أوفلاين. ٤ أرقام = دقايق على ماكينة واحدة، ٦ أرقام = حوالي يوم. متصغّرهاش.
/// تنازل مقصود: القفل ده بيقفل الواجهة بس — ملف قاعدة البيانات نفسه مش مشفّر،
/// فأي حد يطلّع الملف من جهاز مروّت يقدر يقراه. اتقرر كده واتساب؛ متعيدش اكتشافه.
class PinLock {
  static final PinLock instance = PinLock._();
  PinLock._();

  static const int pinLen = 6;
  static const int iterations = 150000;
  static const int lockAfterMinutes = 5;

  bool ready = false;
  bool unlocked = false;
  bool hasPin = false;
  String verifier = '';
  String salt = '';
  int iters = iterations;
  int version = 0;
  int fails = 0;
  /// نهاية الانتظار بوقت مونوتونيك (مللي ثانية) — مش تاريخ حائط.
  int blockUntilMs = 0;
  /// أكبر وقت (مللي) شفناه على الجهاز: ساعة الجهاز أو آخر قيمة مخزّنة، أيهم أكبر.
  int lockSeenMs = 0;

  int get lockTrustedMs {
    final now = DateTime.now().millisecondsSinceEpoch;
    return now > lockSeenMs ? now : lockSeenMs;
  }

  /// بيتنادى مع أي حفظ: بيخزّن أكبر وقت شفناه (حماية من رجوع الساعة).
  void _touchLockSeen() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now > lockSeenMs) lockSeenMs = now;
  }
  DateTime? backgroundAt;

  /// علامة مشفرة إن الرمز اتحط قبل كده. بتفضل موجودة حتى لو النسخة نفسها مش موجودة،
  /// فمسح التفضيلات العادية ميفتحش التطبيق.
  bool everSet = false;
  /// العلامة موجودة والنسخة مش موجودة: مفيش دخول قبل تأكيد السيرفر.
  bool needsServerConfirm = false;
  /// رسالة فوق الرمز لما القفل يتغيّر من جهاز تاني.
  String lockNotice = '';
  /// ساعة مونوتونيك: الوقت اللي فات بيتقاس بالساعة دي، مش بساعة الجهاز.
  final Stopwatch _mono = Stopwatch()..start();
  int? _bgMonoMs;
  /// للتست بس: ساعة بديلة عشان يتقاس العد بدون انتظار حقيقي.
  int Function()? monoOverride;
  int get nowMs => monoOverride?.call() ?? _mono.elapsedMilliseconds;

  static const List<String> _lockKeyNames = ['pin_verifier', 'pin_salt', 'pin_iters', 'pin_version', 'pin_fails', 'pin_blocked_until'];

  /// نسخة محلية من القفل بتتحمّل مع بداية التطبيق.
  Future<void> loadLocal() async {
    var v = '';
    var s = '';
    var b = '';
    var i = iterations;
    var ver = 0;
    var f = 0;
    var ever = false;
    try {
      final all = await lockStore.readAll();
      v = all[accountScopedKey('pin_verifier')] ?? '';
      String seenRaw = '';
      s = all[accountScopedKey('pin_salt')] ?? '';
      i = int.tryParse(all[accountScopedKey('pin_iters')] ?? '') ?? iterations;
      ver = int.tryParse(all[accountScopedKey('pin_version')] ?? '') ?? 0;
      f = int.tryParse(all[accountScopedKey('pin_fails')] ?? '') ?? 0;
      b = all[accountScopedKey('pin_blocked_until')] ?? '';
      seenRaw = all[accountScopedKey('pin_lock_seen')] ?? '';
      ever = all[accountScopedKey('pin_ever_set')] == '1';
    } catch (e) {
      logIt('MartIQ lock read: $e');
    }
    if (v.isEmpty && !ever) {
      // ملف التخزين المشفّر اتمسح؟ علامة عادية (مش في المشفر) بتفضل من مكانها،
      // فالتطبيق يطلب الرمز/الاستعادة بدل ما يفتح على طول.
      try {
        final p0 = await SharedPreferences.getInstance();
        if (p0.getString(accountScopedKey('pin_was_set')) == '1') ever = true;
      } catch (_) {}
    }
    if (v.isEmpty) {
      // ترقية من نسخة قديمة: القفل كان في التفضيلات العادية. بيتنقل للمشفر ويتشال من هناك.
      try {
        final p = await SharedPreferences.getInstance();
        String seenRaw = '';
        final old = p.getString(accountScopedKey('pin_verifier')) ?? '';
        if (old.isNotEmpty) {
          v = old;
          s = p.getString(accountScopedKey('pin_salt')) ?? '';
          i = p.getInt(accountScopedKey('pin_iters')) ?? iterations;
          ver = p.getInt(accountScopedKey('pin_version')) ?? 0;
          f = p.getInt(accountScopedKey('pin_fails')) ?? 0;
          b = p.getString(accountScopedKey('pin_blocked_until')) ?? '';
          seenRaw = p.getString(accountScopedKey('pin_lock_seen')) ?? '';
          ever = true;
        }
        if (v.isNotEmpty) {
          verifier = v;
          salt = s;
          iters = i;
          version = ver;
          fails = f;
          blockUntilMs = b.isEmpty ? 0 : (int.tryParse(b) ?? 0);
          lockSeenMs = int.tryParse(seenRaw) ?? lockSeenMs;
          everSet = true;
          final moved = await _writeSecure();
          // بنشيل النسخة القديمة بس بعد ما المشفرة تتكتب فعلاً، وإلا القفل بيضيع
          if (moved) {
            for (final k in _lockKeyNames) {
              await p.remove(accountScopedKey(k));
            }
          }
        }
      } catch (e) {
        logIt('MartIQ lock migrate: $e');
      }
    }
    verifier = v;
    salt = s;
    iters = i;
    version = ver;
    fails = f;
    blockUntilMs = (b.isEmpty) ? 0 : (int.tryParse(b) ?? 0);
    everSet = ever || v.isNotEmpty;
    needsServerConfirm = everSet && verifier.isEmpty;
    hasPin = verifier.isNotEmpty || everSet;
    ready = true;
    unlocked = !hasPin;
    if (v.isNotEmpty) await _writeSecure();
  }

  Future<bool> _writeSecure() async {
    try {
      await lockStore.write(accountScopedKey('pin_verifier'), verifier);
      await lockStore.write(accountScopedKey('pin_salt'), salt);
      await lockStore.write(accountScopedKey('pin_iters'), '$iters');
      await lockStore.write(accountScopedKey('pin_version'), '$version');
      await lockStore.write(accountScopedKey('pin_fails'), '$fails');
      _touchLockSeen();
      if (blockUntilMs <= 0) {
        await lockStore.delete(accountScopedKey('pin_blocked_until'));
      } else {
        await lockStore.write(accountScopedKey('pin_blocked_until'), '$blockUntilMs');
        await lockStore.write(accountScopedKey('pin_lock_seen'), '$lockSeenMs');
      }
      if (verifier.isNotEmpty) everSet = true;
      // علامة عادية (مش مشفرة) عشان مسح ملف التخزين المشفّر مايفتحش التطبيق
      try {
        final pp = await SharedPreferences.getInstance();
        if (everSet) { await pp.setString(accountScopedKey('pin_was_set'), '1'); }
        else { await pp.remove(accountScopedKey('pin_was_set')); }
      } catch (_) {}
      if (everSet) {
        await lockStore.write(accountScopedKey('pin_ever_set'), '1');
      } else {
        await lockStore.delete(accountScopedKey('pin_ever_set'));
      }
      return true;
    } catch (e) {
      logIt('MartIQ lock write: $e');
      return false;
    }
  }

  Future<void> _saveLocal() async {
    await _writeSecure();
    needsServerConfirm = everSet && verifier.isEmpty;
    hasPin = verifier.isNotEmpty || everSet;
  }

  /// مسح كل مفاتيح القفل من المخزن المشفر (إيقاف القفل أو مسحه من السيرفر).
  Future<void> _wipeSecure() async {
    try {
      for (final k in _lockKeyNames) {
        await lockStore.delete(accountScopedKey(k));
      }
      await lockStore.delete(accountScopedKey('pin_ever_set'));
    } catch (e) {
      logIt('MartIQ lock wipe: $e');
    }
  }

  /// مدة الانتظار بعد المحاولات الغلط: نص دقيقة، دقيقة، ٥، ١٥ وبعدها ١٥.
  int _waitSeconds() {
    if (fails < 5) return 0;
    if (fails < 6) return 30;
    if (fails < 7) return 60;
    if (fails < 8) return 300;
    return 900;
  }

  int get waitLeftSec {
    if (blockUntilMs <= 0) return 0;
    final left = ((blockUntilMs - lockTrustedMs) / 1000).ceil();
    return left > 0 ? left : 0;
  }

  /// بيتأكد من الكود محليًا. شغال أوفلاين، والسيرفر مش في الطريق.
  Future<bool> check(String pin) async {
    if (!hasPin) return true;
    // النسخة مش موجودة (اتمسحت من المخزن): مفيش فتح محلي قبل تأكيد السيرفر.
    if (verifier.isEmpty) return false;
    if (waitLeftSec > 0) return false;
    final derived = await compute(derivePinHash, {'pin': pin, 'salt': salt, 'iterations': iters});
    if (derived == verifier) {
      fails = 0;
      blockUntilMs = 0;
      unlocked = true;
      await _saveLocal();
      return true;
    }
    fails++;
    final w = _waitSeconds();
    blockUntilMs = w > 0 ? lockTrustedMs + w * 1000 : 0;
    await _saveLocal();
    return false;
  }

  /// بيقرا حالة القفل من السيرفر. لو النسخة اتغيرت من جهاز تاني، بيقفل فورًا.
  Future<bool> refreshFromServer() async {
    if (!cloudReady) return false;
    try {
      final res = await Supabase.instance.client.rpc('app_lock_get').timeout(const Duration(seconds: 12));
      if (res is! Map) return false;
      final serverHas = res['has_pin'] == true;
      final serverVersion = (res['version'] is num) ? (res['version'] as num).toInt() : 0;
      if (!serverHas) {
        // مفيش كود على السيرفر: لو الجهاز معاه نسخة قديمة، بتتشال
        if (hasPin) {
          verifier = ''; salt = ''; version = 0; hasPin = false; unlocked = true;
          await _saveLocal();
          return true;
        }
        return false;
      }
      final sv = '${res['verifier'] ?? ''}'.trim();
      final ss = '${res['salt'] ?? ''}'.trim();
      final si = (res['iterations'] is num) ? (res['iterations'] as num).toInt() : iterations;
      if (sv.isEmpty || ss.isEmpty) return false;
      final changed = sv != verifier || serverVersion != version;
      verifier = sv; salt = ss; iters = si; version = serverVersion; hasPin = true;
      everSet = true;
      needsServerConfirm = false;
      if (changed) {
        // اتغير من جهاز تاني: بنقفل على طول ومهما كان مفتوح، وبنقول للمستخدم يكتب الجديد
        unlocked = false;
        fails = 0;
        blockUntilMs = 0;
        lockNotice = kPinChangedNotice;
      }
      await _saveLocal();
      return changed;
    } catch (e) {
      logIt('MartIQ app lock get: $e');
      return false;
    }
  }

  /// بيحفظ كود جديد على الحساب. بيرجع رسالة عربية لو اترفض، أو null.
  Future<String?> setPin(String pin, {String? password}) async {
    if (!cloudReady) return 'تحتاج اتصال بالإنترنت لتغيير رمز القفل';
    final newSalt = newPinSalt();
    final derived = await compute(derivePinHash, {'pin': pin, 'salt': newSalt, 'iterations': iterations});
    try {
      final res = await Supabase.instance.client.rpc('app_lock_set', params: {
        'p_verifier': derived,
        'p_salt': newSalt,
        'p_iterations': iterations,
        if (password != null && password.isNotEmpty) 'p_password': password,
      }).timeout(const Duration(seconds: 15));
      final map = (res is Map) ? Map<String, dynamic>.from(res) : <String, dynamic>{};
      if (map['ok'] != true) {
        final m = '${map['message'] ?? ''}'.trim();
        return m.isEmpty ? kGenericError : m;
      }
      verifier = derived; salt = newSalt; iters = iterations;
      version = (map['version'] is num) ? (map['version'] as num).toInt() : version + 1;
      hasPin = true; fails = 0; blockUntilMs = 0; unlocked = true;
      everSet = true;
      needsServerConfirm = false;
      lockNotice = '';
      await _saveLocal();
      return null;
    } on PostgrestException catch (e) {
      logIt('MartIQ app lock set: ${e.code} ${e.message}');
      final m = '${e.message}'.trim();
      return RegExp(r'[\u0600-\u06FF]').hasMatch(m) ? m : kGenericError;
    } catch (e) {
      logIt('MartIQ app lock set: $e');
      return friendlyError(e);
    }
  }

  /// إيقاف القفل: كلمة المرور الأول، وبعدين بيتشال من الحساب ومن الجهاز.
  /// اسم الدالة والباراميتر هنا مؤقتين لحد ما عقد السيرفر يوصل.
  Future<String?> clearPin({required String password}) async {
    if (!cloudReady) return 'تحتاج اتصال بالإنترنت لإيقاف رمز القفل';
    try {
      final res = await Supabase.instance.client.rpc('app_lock_clear', params: {'p_password': password}).timeout(const Duration(seconds: 15));
      final map = (res is Map) ? Map<String, dynamic>.from(res) : <String, dynamic>{};
      if (map['ok'] != true) {
        final m = '${map['message'] ?? ''}'.trim();
        return m.isEmpty ? kGenericError : m;
      }
    } on PostgrestException catch (e) {
      logIt('MartIQ app lock clear: ${e.code} ${e.message}');
      final m = '${e.message}'.trim();
      return RegExp(r'[\u0600-\u06FF]').hasMatch(m) ? m : kGenericError;
    } catch (e) {
      logIt('MartIQ app lock clear: $e');
      return friendlyError(e);
    }
    await clearLocal();
    return null;
  }

  /// قفل اختياري: بيتشال من الجهاز ومن الحساب لما المستخدم يطفيه.
  Future<void> clearLocal() async {
    // القفل اتشال: العلامة العادية بتتشال كمان عشان مايتطلبش رمز تاني
    try {
      final pp = await SharedPreferences.getInstance();
      await pp.remove(accountScopedKey('pin_was_set'));
    } catch (_) {}
    verifier = '';
    salt = '';
    version = 0;
    hasPin = false;
    unlocked = true;
    fails = 0;
    blockUntilMs = 0;
    everSet = false;
    needsServerConfirm = false;
    lockNotice = '';
    await _wipeSecure();
  }

  /// الخروج من الحساب: بننسى الحالة من الذاكرة بس. القفل المحفوظ للحساب بيفضل
  /// زي ما هو، عشان أول ما يدخل تاني يتسأل عنه قبل أي محتوى.
  void forgetInMemory() {
    verifier = '';
    salt = '';
    version = 0;
    iters = iterations;
    hasPin = false;
    unlocked = true;
    fails = 0;
    blockUntilMs = 0;
    backgroundAt = null;
    everSet = false;
    needsServerConfirm = false;
    lockNotice = '';
    _bgMonoMs = null;
    ready = false;
  }

  /// القفل التلقائي بعد ٥ دقايق في الخلفية.
  /// الساعة هنا مونوتونيك: تغيير ساعة الجهاز (لورا أو لقدام) مش بيأثر على العد.
  void noteBackground() { _bgMonoMs = nowMs; }

  bool resumeShouldLock() {
    final ms = _bgMonoMs;
    _bgMonoMs = null;
    if (ms == null || !hasPin) return false;
    return nowMs - ms >= lockAfterMinutes * 60000;
  }

  void lockNow() { if (hasPin) unlocked = false; }
}


/// مخزن بيانات القفل: مشفر على الجهاز، وفي التست في الذاكرة (مفيش Keystore في بيئة الاختبار).
abstract class LockStore {
  Future<Map<String, String>> readAll();
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureLockStore implements LockStore {
  const SecureLockStore();
  static const _store = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static const Duration _t = Duration(seconds: 3);

  @override Future<Map<String, String>> readAll() async {
    try { return await _store.readAll().timeout(_t); } catch (_) { return <String, String>{}; }
  }

  @override Future<void> write(String key, String value) async {
    try { await _store.write(key: key, value: value).timeout(_t); } catch (_) {}
  }

  @override Future<void> delete(String key) async {
    try { await _store.delete(key: key).timeout(_t); } catch (_) {}
  }
}

/// مخزن في الذاكرة: للتست بس.
class MemoryLockStore implements LockStore {
  final Map<String, String> data = <String, String>{};
  @override Future<Map<String, String>> readAll() async => Map<String, String>.from(data);
  @override Future<void> write(String key, String value) async { data[key] = value; }
  @override Future<void> delete(String key) async { data.remove(key); }
}

/// المخزن النشط. في التست بيتحط مخزن في الذاكرة عشان مفيش قناة Keystore.
LockStore lockStore = _defaultLockStore();

LockStore _defaultLockStore() {
  try {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return MemoryLockStore();
  } catch (_) {}
  return const SecureLockStore();
}

/// نافذة الجهاز: بتقفل التصوير ولقطة «التطبيقات الحديثة» وقت القفل بس.
const MethodChannel secureWindowChannel = MethodChannel('martiq/secure');
/// آخر حالة الجسر عرفها بنجاح. مابتتغيّرش غير بعد ما النداء ينجح، فالحالتين بيفضلوا متطابقين.
bool secureWindowOn = false;
/// مزامنة أولية إجبارية مع الجسر، مرة واحدة في الجلسة، أول ما حالة القفل تبقى معروفة.
bool secureWindowSynced = false;

Future<void> setSecureWindow(bool on, {bool force = false}) async {
  if (!force && on == secureWindowOn) return;
  try {
    await secureWindowChannel.invokeMethod('setSecure', on);
    secureWindowOn = on;
  } catch (e) {
    // النداء مافشلش غيّر الحالة: المحاولة الجاية (أول rebuild) بتعيد بنفس القيمة.
    logIt('MartIQ secure window: $e');
  }
}

/// القفل ظاهر دلوقتي؟
bool appLockVisible() {
  final pin = PinLock.instance;
  final inviteFirst = AccountStore.instance.inviteChecked && AccountStore.instance.inviteBlocked;
  return AccountStore.instance.signedIn && pin.ready && pin.hasPin && !pin.unlocked && !inviteFirst;
}

/// الاستعادة مفتوحة جوه القفل؟ الزرار الخلفي بيرجّع للرمز بدل ما يقفل التطبيق.
final ValueNotifier<bool> pinRecoveryOpen = ValueNotifier<bool>(false);

/// شاشة القفل: صناديق الرمز، الكيبورد، وتحتها سطر واحد «نسيت رمز القفل».
/// مفيش أي حاجة تانية على الشاشة.
/// كلام شاشة القفل. مكان واحد عشان أي تعديل في الصياغة يبقى سطر واحد.
const String kPinPrompt = 'اكتب رمز القفل';
/// القفل اتغيّر من جهاز تاني: الجهاز ده بيطلب الرمز الجديد.
const String kPinChangedNotice = 'تم تغيير رمز القفل. اكتب الرمز الجديد.';
/// النسخة المحلية مش موجودة: مفيش دخول قبل ما السيرفر يأكد الرمز.
const String kPinConfirmTitle = 'تأكيد رمز القفل';
const String kPinConfirmBody = 'يجب التحقق من رمز القفل من حسابك قبل الدخول. اتصل بالإنترنت ثم أعد المحاولة.';
const String kPinForgot = 'نسيت رمز القفل';

class PinScreen extends StatefulWidget {
  final PinMode mode;
  final bool preview;
  final String? previewStep;
  final VoidCallback? onDone;
  const PinScreen({super.key, this.mode = PinMode.unlock, this.preview = false, this.previewStep, this.onDone});
  @override State<PinScreen> createState() => _PinScreenState();
}

enum PinMode { unlock, create, change }

class _PinScreenState extends State<PinScreen> with SingleTickerProviderStateMixin {
  String step = 'current';
  String first = '';
  String current = '';
  String error = '';
  bool busy = false;
  final pass = TextEditingController();
  /// رمز غلط: النقط بتبقى حمرا لحظة، والصف بيهتز مرة واحدة وبعدها يرجع مكانه.
  bool _wrong = false;
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  Timer? _wrongTimer;

  @override void initState() {
    super.initState();
    if (widget.preview) {
      step = widget.previewStep ?? (widget.mode == PinMode.create ? 'new' : 'current');
      if (widget.previewStep == 'filled') { step = 'current'; current = '123'; }
      return;
    }
    step = widget.mode == PinMode.change ? 'current' : (widget.mode == PinMode.create ? 'new' : 'current');
  }

  @override void dispose() { _wrongTimer?.cancel(); _shake.dispose(); pass.dispose(); super.dispose(); }

  /// اهتزازة واحدة قصيرة: إشارة إن الرمز غلط، مش بونص.
  void _shakeOnce() {
    _wrongTimer?.cancel();
    setState(() => _wrong = true);
    _shake.forward(from: 0);
    _wrongTimer = Timer(const Duration(milliseconds: 900), () { if (mounted) setState(() => _wrong = false); });
  }

  String get _title {
    if (widget.mode == PinMode.create) return step == 'password' ? 'تأكيد بكلمة المرور' : (step == 'confirm' ? 'أعد كتابة الرمز' : 'اختر رمز القفل');
    if (widget.mode == PinMode.change) {
      if (step == 'current') return 'اكتب الرمز الحالي';
      if (step == 'password') return 'تأكيد بكلمة المرور';
      return step == 'confirm' ? 'أعد كتابة الرمز الجديد' : 'الرمز الجديد';
    }
    return '';
  }

  void _tap(String d) {
    if (busy) return;
    if (step == 'password') return;
    if (current.length >= PinLock.pinLen) return;
    setState(() { current += d; error = ''; });
    if (current.length == PinLock.pinLen) _complete();
  }

  void _back() {
    if (busy || current.isEmpty || step == 'password') return;
    setState(() { current = current.substring(0, current.length - 1); error = ''; });
  }

  Future<void> _complete() async {
    if (widget.mode == PinMode.unlock) {
      setState(() => busy = true);
      final ok = await PinLock.instance.check(current);
      if (!mounted) return;
      setState(() {
        busy = false;
        if (!ok) {
          final w = PinLock.instance.waitLeftSec;
          error = w > 0 ? 'رمز غلط. استنى ${w > 60 ? '${(w / 60).ceil()} دقيقة' : '$w ثانية'}' : 'رمز غير صحيح، أعد المحاولة';
          current = '';
        }
      });
      if (ok && mounted) { pinRecoveryOpen.value = false; AccountStore.instance.bumpRevision(); setState(() {}); }
      if (!ok && mounted) _shakeOnce();
      return;
    }
    if (widget.mode == PinMode.create) {
      if (step == 'new') { setState(() { first = current; current = ''; step = 'confirm'; }); return; }
      if (step == 'confirm') {
        if (current != first) { setState(() { error = 'الرمزان غير متطابقين'; current = ''; first = ''; step = 'new'; }); return; }
        setState(() { step = 'password'; current = ''; });
        return;
      }
      if (step == 'password') { await _save(); return; }
    }
    if (widget.mode == PinMode.change) {
      if (step == 'current') {
        setState(() => busy = true);
        final ok = await PinLock.instance.check(current);
        if (!mounted) return;
        setState(() {
          busy = false;
          if (ok) { step = 'new'; current = ''; error = ''; }
          else { error = 'الرمز الحالي غلط'; current = ''; }
        });
        return;
      }
      if (step == 'new') { setState(() { first = current; current = ''; step = 'confirm'; }); return; }
      if (step == 'confirm') {
        if (current != first) { setState(() { error = 'الرمزان غير متطابقين'; current = ''; first = ''; step = 'new'; }); return; }
        setState(() { step = 'password'; current = ''; });
        return;
      }
      if (step == 'password') { await _save(); return; }
    }
  }

  Future<void> _save() async {
    setState(() => busy = true);
    final err = await PinLock.instance.setPin(first, password: pass.text);
    AccountStore.instance.bumpRevision();
    if (!mounted) return;
    setState(() {
      busy = false;
      if (err != null) { error = err; return; }
      error = '';
    });
    if (err == null) {
      AccountStore.instance.bumpRevision();
      if (widget.onDone != null) widget.onDone!();
      else if (Navigator.of(context).canPop()) Navigator.of(context).pop(true);
    }
  }

  /// انتظار تأكيد السيرفر: النسخة المحلية مش موجودة، فمفيش كيبورد أصلاً.
  Future<void> _confirmFromServer() async {
    setState(() => busy = true);
    await PinLock.instance.refreshFromServer();
    if (!mounted) return;
    setState(() {
      busy = false;
      error = PinLock.instance.needsServerConfirm ? 'لا يوجد اتصال. أعد المحاولة.' : '';
    });
    AccountStore.instance.bumpRevision();
  }

  Widget _serverConfirmCard() => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: bg,
    body: SafeArea(child: Column(children: [
      const Spacer(flex: 2),
      Image.asset('assets/app_logo.png', width: 62, height: 62),
      const SizedBox(height: 14),
      Text(kPinConfirmTitle, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy)),
      const SizedBox(height: 10),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 30), child: Text(kPinConfirmBody, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: muted))),
      const SizedBox(height: 18),
      SizedBox(width: 210, child: FilledButton(
        onPressed: busy ? null : _confirmFromServer,
        style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 48)),
        child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : const Text('حاول مرة أخرى', style: TextStyle(fontWeight: FontWeight.bold)),
      )),
      SizedBox(height: 20, child: error.isEmpty ? null : Text(error, style: TextStyle(fontSize: 12, color: danger))),
      const Spacer(flex: 1),
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 14),
        child: Material(
          color: card,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: busy ? null : () => pinRecoveryOpen.value = true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.lock_reset, size: 17, color: muted),
                const SizedBox(width: 8),
                Text(kPinForgot, style: TextStyle(color: navy, fontSize: 13, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    ])),
  ));

  /// الاستعادة بتترسم جوه القفل نفسه: القفل فوق الـNavigator، فمفيش صفحة تتفتح فوقه.
  @override Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: pinRecoveryOpen,
    builder: (_, recovering, __) {
      if (recovering) return PinRecoveryScreen(onClose: () { pinRecoveryOpen.value = false; setState(() { current = ''; error = ''; }); });
      return _buildLock(context);
    },
  );

  Widget _buildLock(BuildContext context) {
    if (widget.mode == PinMode.unlock && !widget.preview && PinLock.instance.needsServerConfirm) {
      return _serverConfirmCard();
    }
    final dark = activePalette.value == darkPalette;
    final showPass = step == 'password';
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: bg,
      body: SafeArea(child: Column(children: [
        if (widget.mode == PinMode.change && !widget.preview)
          Align(alignment: Alignment.centerLeft, child: IconButton(icon: const Icon(Icons.arrow_back), color: navy, onPressed: () => Navigator.of(context).maybePop())),
        const Spacer(flex: 2),
        // شاشة القفل: اللوجو لوحده، وبعده سطر واحد، وبعده الصناديق
        if (widget.mode == PinMode.unlock) ...[
          Image.asset('assets/app_logo.png', width: 62, height: 62),
          const SizedBox(height: 14),
          Text(kPinPrompt, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy)),
          if (!widget.preview && PinLock.instance.lockNotice.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Text(PinLock.instance.lockNotice, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.5, color: danger)),
            ),
          ],
          const SizedBox(height: 18),
        ],
        if (widget.mode != PinMode.unlock && _title.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 18), child: Text(_title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: navy))),
        // النقط: دواير صغيرة على الصفحة نفسها — مليانة لما يتكتب، وحلقة رفيعة لما تبقى فاضية.
        // بتتعبأ من الشمال لليمين زي الكيبورد، وبتتهز مرة واحدة لو الرمز غلط.
        AnimatedBuilder(
          animation: _shake,
          builder: (_, __) {
            final t = _shake.value;
            final dx = t == 0 ? 0.0 : (1 - t) * 7 * sin(t * pi * 6);
            return Transform.translate(
              offset: Offset(dx, 0),
              child: Directionality(textDirection: TextDirection.ltr, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < PinLock.pinLen; i++)
                  Container(
                    width: 14, height: 14,
                    margin: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < current.length ? (_wrong ? danger : navy) : Colors.transparent,
                      border: i < current.length ? null : Border.all(color: navy.withValues(alpha: .35), width: 1.4),
                    ),
                  ),
              ])),
            );
          },
        ),
        const SizedBox(height: 12),
        SizedBox(height: 20, child: error.isEmpty ? null : Text(error, style: TextStyle(fontSize: 12, color: danger))),
        if (showPass) Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 0),
          child: TextField(
            controller: pass,
            obscureText: true,
            enabled: !busy,
            decoration: const InputDecoration(labelText: 'كلمة مرور الحساب', prefixIcon: Icon(Icons.lock_outline)),
          ),
        ),
        const SizedBox(height: 8),
        if (!showPass) _keypad(dark) else Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: SizedBox(width: double.infinity, child: FilledButton(
            onPressed: busy ? null : _save,
            style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 50)),
            child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : const Text('حفظ الرمز', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          )),
        ),
        if (widget.mode == PinMode.unlock)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 14),
            child: Material(
              color: card,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: busy ? null : () => pinRecoveryOpen.value = true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.lock_reset, size: 17, color: muted),
                    const SizedBox(width: 8),
                    Text(kPinForgot, style: TextStyle(color: navy, fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 26),
        const Spacer(flex: 1),
      ])),
    ));
  }

  Widget _keypad(bool dark) {
    Widget cell(Widget child, {VoidCallback? onTap}) => Expanded(child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: AspectRatio(aspectRatio: 1.7, child: _PinKey(onTap: onTap, child: child)),
    ));
    return Directionality(textDirection: TextDirection.ltr, child: Padding(
      padding: const EdgeInsets.fromLTRB(26, 0, 26, 6),
      child: Column(children: [
        for (final row in [['1','2','3'], ['4','5','6'], ['7','8','9']])
          Row(children: [for (final d in row) cell(Text(d, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: navy)), onTap: () => _tap(d))]),
        Row(children: [
          const Expanded(child: SizedBox()),
          cell(Text('0', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: navy)), onTap: () => _tap('0')),
          cell(Icon(Icons.backspace_outlined, size: 21, color: navy), onTap: _back),
        ]),
      ]),
    ));
  }
}


/// مفتاح الكيبورد: الرقم على الصفحة نفسها، ووقت الضغط دايرة ناعمة وراه وهزة لمس.
class _PinKey extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _PinKey({required this.child, this.onTap});
  @override State<_PinKey> createState() => _PinKeyState();
}

class _PinKeyState extends State<_PinKey> {
  bool down = false;
  @override Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => down = true),
    onTapCancel: () => setState(() => down = false),
    onTapUp: (_) { setState(() => down = false); HapticFeedback.selectionClick(); widget.onTap?.call(); },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      decoration: BoxDecoration(shape: BoxShape.circle, color: down ? softFill : Colors.transparent),
      child: Center(child: AnimatedScale(
        scale: down ? .96 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      )),
    ),
  );
}

/// صفحة تعديل رمز القفل من الإعدادات: الرمز الحالي، الجديد، تأكيده، وكلمة المرور.
/// كلمة المرور مش زينة: السيرفر بيرفض تغيير الرمز من غير إثبات، عشان جلسة مسروقة
/// ماتقدرش تغيّر القفل وتقفل صاحب الحساب بره.
class PinSettingsPage extends StatefulWidget {
  const PinSettingsPage({super.key, this.preview = false});
  final bool preview;
  @override State<PinSettingsPage> createState() => _PinSettingsPageState();
}

class _PinSettingsPageState extends State<PinSettingsPage> {
  final cur = TextEditingController(), next = TextEditingController(), confirm = TextEditingController(), pw = TextEditingController();
  bool busy = false;
  String error = '';
  bool lockOn = PinLock.instance.hasPin;

  @override void dispose() { cur.dispose(); next.dispose(); confirm.dispose(); pw.dispose(); super.dispose(); }

  /// تشغيل القفل: لو مفيش رمز، بنروح لشاشة إنشاء الرمز. إطفاؤه: كلمة المرور الأول.
  Future<void> _toggle(bool on) async {
    if (on == lockOn) return;
    // السويتش مجرد اختيار: بيشغّل الحقول ويخفّي التعتيم، ومش بيفتح أي شاشة ولا نافذة.
    if (on) { setState(() { lockOn = true; error = ''; }); return; }
    // مفيش رمز محفوظ أصلاً؟ يتطفي على طول من غير كلمة مرور.
    if (!PinLock.instance.hasPin) { setState(() { lockOn = false; error = ''; }); return; }
    final pwText = await _askPassword();
    if (pwText == null || !mounted) return;
    setState(() { busy = true; error = ''; });
    final err = await PinLock.instance.clearPin(password: pwText);
    if (!mounted) return;
    setState(() { busy = false; lockOn = PinLock.instance.hasPin; if (err != null) error = err; });
    AccountStore.instance.bumpRevision();
    if (err == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 1), content: Text('تم إيقاف رمز القفل')));
    }
  }

  Future<String?> _askPassword() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      title: const Text('إيقاف رمز القفل'),
      content: TextField(controller: c, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('إيقاف')),
      ],
    ));
    final v = ok == true ? c.text : null;
    c.dispose();
    return v;
  }

  Future<void> _save() async {
    // مفيش رمز قبل كده؟ مفيش «رمز حالي» نتأكد منه — أول رمز بيتعمل هنا.
    final had = PinLock.instance.hasPin;
    final a = cur.text.trim(), b = next.text.trim(), c = confirm.text.trim();
    if (b.length != PinLock.pinLen || c.length != PinLock.pinLen || (had && a.length != PinLock.pinLen)) {
      setState(() => error = 'الرمز ٦ أرقام');
      return;
    }
    if (b != c) { setState(() => error = 'الرمزان غير متطابقين'); return; }
    if (pw.text.isEmpty) { setState(() => error = 'اكتب كلمة المرور للتأكيد'); return; }
    setState(() { busy = true; error = ''; });
    if (had) {
      final ok = await PinLock.instance.check(a);
      if (!ok) {
        if (mounted) setState(() { busy = false; error = 'الرمز الحالي غلط'; });
        return;
      }
    }
    final err = await PinLock.instance.setPin(b, password: pw.text);
    if (!mounted) return;
    setState(() { busy = false; error = err ?? ''; });
    if (err == null) {
      cur.clear(); next.clear(); confirm.clear(); pw.clear();
      AccountStore.instance.bumpRevision();
      if (mounted) setState(() { lockOn = PinLock.instance.hasPin; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(had ? 'تم تغيير رمز القفل' : 'تم تشغيل رمز القفل')));
    }
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('تعديل رمز القفل')),
    body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
      Card(
        elevation: 0, color: card, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // سويتش تشغيل/إيقاف القفل. بيقفل الحساب نفسه، مش الجهاز ده بس.
          Row(children: [
            Expanded(child: Text('استخدام رمز القفل', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: navy))),
            Switch(value: lockOn, onChanged: busy ? null : (v) => _toggle(v)),
          ]),
          const SizedBox(height: 2),
          Text('الرمز ٦ أرقام، ونفس الرمز مطلوب على كل أجهزة الحساب', style: TextStyle(fontSize: 11.5, color: muted, height: 1.4)),
          const SizedBox(height: 12),
          // الحقول دي مالهاش معنى والقفل مطفي: بتتقفل وتخف وتتحول لرمادي
          Opacity(opacity: lockOn ? 1 : .45, child: IgnorePointer(ignoring: !lockOn, child: Column(children: [
            if (PinLock.instance.hasPin) ...[
              TextField(controller: cur, enabled: lockOn && !busy, keyboardType: TextInputType.number, maxLength: PinLock.pinLen, obscureText: true, decoration: const InputDecoration(labelText: 'الرمز الحالي', counterText: '', prefixIcon: Icon(Icons.pin_outlined))),
              const SizedBox(height: 8),
            ],
            TextField(controller: next, enabled: lockOn && !busy, keyboardType: TextInputType.number, maxLength: PinLock.pinLen, obscureText: true, decoration: const InputDecoration(labelText: 'الرمز الجديد', counterText: '', prefixIcon: Icon(Icons.pin_outlined))),
            const SizedBox(height: 8),
            TextField(controller: confirm, enabled: lockOn && !busy, keyboardType: TextInputType.number, maxLength: PinLock.pinLen, obscureText: true, decoration: const InputDecoration(labelText: 'تأكيد الرمز الجديد', counterText: '', prefixIcon: Icon(Icons.pin_outlined))),
            const SizedBox(height: 8),
            TextField(controller: pw, enabled: lockOn && !busy, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور', prefixIcon: Icon(Icons.lock_outline))),
          ]))),
          if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error, style: TextStyle(fontSize: 12, color: danger))),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: (busy || !lockOn) ? null : _save,
            style: FilledButton.styleFrom(backgroundColor: lockOn ? brandFill : brandFill.withValues(alpha: .35), foregroundColor: onBrand, disabledBackgroundColor: brandFill.withValues(alpha: .35), minimumSize: const Size(0, 48)),
            child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : const Text('حفظ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          )),
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: (busy || !lockOn) ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PinRecoveryScreen())),
            icon: const Icon(Icons.lock_reset, size: 18),
            label: const Text('نسيت رمز القفل', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          )),
        ])),
      ),
    ]),
  ));
}

/// استعادة رمز القفل: كود على الإيميل، وبعده رمز قفل جديد.
class PinRecoveryScreen extends StatefulWidget {
  const PinRecoveryScreen({super.key, this.preview = false, this.previewStep, this.onClose});
  final bool preview;
  final String? previewStep;
  /// موجود = الشاشة جوه القفل فوق الـNavigator، مفيش Navigator نستخدمه.
  final VoidCallback? onClose;
  @override State<PinRecoveryScreen> createState() => _PinRecoveryScreenState();
}

class _PinRecoveryScreenState extends State<PinRecoveryScreen> {
  final code = TextEditingController();
  bool sent = false, busy = false;
  String error = '';
  int left = 0;
  Timer? timer;
  bool _creating = false;
  bool get _inline => widget.onClose != null;

  @override void initState() {
    super.initState();
    if (widget.preview) sent = widget.previewStep == 'code';
  }

  @override void dispose() { timer?.cancel(); code.dispose(); super.dispose(); }

  Future<void> _send() async {
    setState(() { busy = true; error = ''; });
    try {
      await AccountStore.instance.resetPassword(_email);
      if (!mounted) return;
      setState(() { busy = false; sent = true; });
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() { busy = false; error = e is AuthSendRefused ? e.message : friendlyError(e); });
    }
  }

  String get _email => AccountStore.instance.sessionKey;

  void _startCooldown() {
    timer?.cancel();
    setState(() => left = 60);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => left = left > 0 ? left - 1 : 0);
      if (left <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    setState(() { busy = true; error = ''; });
    try {
      await AccountStore.instance.verifyRecoveryCode(_email, code.text.trim());
      if (!mounted) return;
      if (_inline) { setState(() { _creating = true; busy = false; }); return; }
      final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const PinScreen(mode: PinMode.create)));
      if (done == true && mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) {
    // جوه القفل: اختيار الرمز الجديد بيترسم هنا نفسه، مش صفحة فوق الـNavigator
    if (_creating) return PinScreen(mode: PinMode.create, onDone: () => widget.onClose?.call());
    return _buildRecovery(context);
  }

  Widget _buildRecovery(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    body: SafeArea(child: AuthScroll(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.lock_reset, size: 48, color: navy),
      const SizedBox(height: 12),
      Text('استعادة رمز القفل', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
      const SizedBox(height: 6),
      Text(sent ? 'أدخل كود التحقق المرسل إلى بريدك الإلكتروني' : 'سنرسل كود التحقق على بريدك الإلكتروني', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted, height: 1.5)),
      if (!sent) ...[
        const SizedBox(height: 5),
        Text('إن لم تجد الكود، افحص مجلد الرسائل غير المرغوب فيها', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted.withValues(alpha: .85), height: 1.4)),
      ],
      const SizedBox(height: 16),
      if (sent) ...[
        TextField(controller: code, keyboardType: TextInputType.number, maxLength: 6, decoration: const InputDecoration(labelText: 'كود التحقق', counterText: '', prefixIcon: Icon(Icons.pin_outlined))),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : _verify, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 48)), child: Text(busy ? '...' : 'تأكيد', style: const TextStyle(fontWeight: FontWeight.bold)))),
        const SizedBox(height: 6),
        TextButton(onPressed: (busy || left > 0) ? null : _send, child: Text(left > 0 ? 'إعادة الإرسال بعد $left ثانية' : 'إعادة إرسال الكود', style: TextStyle(color: muted, fontSize: 12.5))),
      ] else
        SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : _send, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 48)), child: Text(busy ? '...' : 'أرسل الكود', style: const TextStyle(fontWeight: FontWeight.bold)))),
      if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: danger))),
      const SizedBox(height: 10),
      TextButton(onPressed: busy ? null : () => _inline ? widget.onClose!() : Navigator.pop(context, false), child: Text('رجوع', style: TextStyle(color: muted, fontSize: 13))),
    ]))),
  ));
}

String newPinSalt() {
  final r = Random.secure();
  return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
}

/// PBKDF2-SHA256 في isolate، عشان الشاشة ماتتعلقش.
String derivePinHash(Map<String, Object> args) {
  final pin = args['pin'] as String;
  final saltB64 = args['salt'] as String;
  final iters = args['iterations'] as int;
  final salt = base64Decode(saltB64);
  final hmac = Hmac(sha256, utf8.encode(pin));
  var u = hmac.convert(<int>[...salt, 0, 0, 0, 1]).bytes;
  final out = List<int>.from(u);
  for (var i = 1; i < iters; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return base64Encode(out);
}

/// بينسخ نص حساس ويمسحه من الحافظة بعد ٣٠ ثانية لو لسه هو اللي فيها.
Future<void> copyThenClear(String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  Timer(const Duration(seconds: 30), () async {
    try {
      final cur = await Clipboard.getData(Clipboard.kTextPlain);
      if (cur?.text == text) await Clipboard.setData(const ClipboardData(text: ''));
    } catch (_) {}
  });
}

/// رفض من دالة auth-send: الرسالة عربية من السيرفر وجاهزة للعرض زي ما هي.
class AuthSendRefused implements Exception {
  final String message;
  final int cooldownSec;
  final String code;
  const AuthSendRefused(this.message, [this.cooldownSec = 0, this.code = '']);
  @override String toString() => message;
}

/// بيتغير مع أي كتابة في قاعدة البيانات المحلية — الشاشات اللي بتعرض مخزون أو مبيعات
/// بتسمع عليه وبتحدث نفسها على طول من غير ما تستنى المزامنة.
/// خلية جدول موحدة: حشو واضح، قص بـellipsis، ومحاذاة ثابتة للأرقام.
Widget tCell(String text, {double? width, int flex = 0, TextAlign align = TextAlign.right, double size = 12, Color? color, FontWeight weight = FontWeight.w500, bool ltr = false, bool head = false, bool fit = false}) {
  final t = Text(
    text,
    textAlign: align,
    maxLines: 1,
    softWrap: false,
    // fit: الخلية بتصغر النص بدل ما تقطع منه حرف — مستخدم في رقم الأوردر
    overflow: fit ? TextOverflow.clip : TextOverflow.ellipsis,
    textDirection: ltr ? TextDirection.ltr : null,
    style: TextStyle(fontSize: head ? 10.5 : size, color: color ?? navy, fontWeight: head ? FontWeight.w800 : weight),
  );
  final body = fit ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.center, child: t) : t;
  final box = Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: body);
  return width != null ? SizedBox(width: width, child: box) : Expanded(flex: flex == 0 ? 1 : flex, child: box);
}

/// قواعد عرض القوايم الطويلة: ٥ صفوف في الأول، «عرض المزيد» بيزود ١٠،
/// و«عرض أقل» بيرجع ١٠ وبيختفي لما نرجع لـ٥. الأرقام هنا مرة واحدة عشان
/// ما تختلفش من شاشة لشاشة.
// شكل واحد لكل الجداول: نفس لون الهيدر، نفس حجم الخط، نفس المسافات،
// ونفس شكل الأرقام والحالة. أي جدول جديد بياخد من هنا.
const double kTableHeaderSize = 10.5;
const double kTableNumberSize = 12;
const double kTableSpacing = 7;
const EdgeInsets kTableRowPadding = EdgeInsets.symmetric(horizontal: 3, vertical: 8);

const int kPageFirst = 5;
const int kPageStep = 10;

int pagedMore(int shown, int total) {
  if (shown >= total) return shown;
  final next = shown + kPageStep;
  return next > total ? total : next;
}
int pagedLess(int shown) => shown - kPageStep < kPageFirst ? kPageFirst : shown - kPageStep;

/// خانة في صف جدول: نص ولون اختياري.
class _RefCell {
  final String text;
  final Color? color;
  const _RefCell(this.text, {this.color});
}

/// صف واحد في جدول: اسم الصنف/الطرف وتحته التاريخ في نفس الخانة،
/// وبعده خانات الأرقام، وأي أزرار في آخر الصف.
class _RefRow {
  final String title;
  final String date;
  final List<_RefCell> cells;
  final Widget? trailing;
  final Color? tint;
  const _RefRow({required this.title, required this.date, required this.cells, this.trailing, this.tint});
}

/// الأزرار تحت أي قايمة: «عرض المزيد» و«عرض أقل» مع بعض بعد الفتح،
/// و«عرض المزيد» لوحده في الأول. مفيش زرار لو القايمة قصيرة.
Widget pagerControls({required int total, required int shown, required VoidCallback onMore, required VoidCallback onLess}) {
  final canMore = total > shown;
  final canLess = shown > kPageFirst;
  if (!canMore && !canLess) return const SizedBox.shrink();
  return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
    if (canMore) TextButton(onPressed: onMore, child: Text('عرض المزيد', style: TextStyle(color: navy, fontWeight: FontWeight.w700))),
    if (canLess) TextButton(onPressed: onLess, child: Text('عرض أقل', style: TextStyle(color: muted, fontWeight: FontWeight.w600))),
  ]);
}

/// مقياس خط الموبايل (بحد أقصى معقول). الأعمدة الرقمية والأزرار بتتقاس بيه
/// بدل عرض ثابت بالبكسل، وإلا رقم كبير بيتقطع لما المستخدم يكبر خط الجهاز.
double textScaleOf(BuildContext context) {
  final s = MediaQuery.textScalerOf(context).scale(1.0);
  if (!s.isFinite || s <= 0) return 1;
  return s.clamp(1.0, 1.6);
}

/// كود الصنف أرقام بس (0-9). الصفوف القديمة مش بتتلمس — ده على الإدخال الجديد.
bool codeIsDigits(String v) => RegExp(r'^[0-9]+$').hasMatch(v.trim());
const String codeDigitsMsg = 'كود الصنف أرقام فقط (0-9)';
/// كود الصنف الجديد: أرقام فقط، ٤ خانات كحد أقصى (0000–9999).
/// بيطبّق وقت إنشاء صنف جديد بس — الأكواد القديمة (٦ خانات) بتفضل شغالة زي ما هي.
bool newCodeOk(String v) => RegExp(r'^[0-9]{1,4}$').hasMatch(v.trim());
const String newCodeMsg = 'كود الصنف أرقام فقط، بحد أقصى ٤ أرقام';

/// بعد تنظيف الأكواد القديمة، كل خانات الكود بتبقى ٤ أرقام (مبيعات، مردودات، مصدري).
final ValueNotifier<bool> codes4Only = ValueNotifier<bool>(false);

Future<void> loadCodes4Only() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    codes4Only.value = prefs.getBool(accountScopedKey('codes4_only')) ?? false;
  } catch (_) {}
}

Future<void> setCodes4Only(bool v) async {
  codes4Only.value = v;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(accountScopedKey('codes4_only'), v);
  } catch (_) {}
}

/// فلاتر خانة الكود: الأصناف الجديدة أرقام بس وبحد أقصى ٤ خانات (المنع من
/// أول ما بيكتب، مش عند الحفظ). باقي الخانات بتفضل زي ما هي.
List<TextInputFormatter>? codeFieldFormatters({bool number = false, bool max4 = false}) {
  if (max4) return [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)];
  if (number) return [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
  return null;
}

/// زرار التحديث في الأب بار — كل صفحة بتسمع عليه وبتعيد تحميل نفسها من البيانات المحلية.
final ValueNotifier<int> refreshTick = ValueNotifier<int>(0);

/// ارتفاع الشريط اللي تحت في التاب الحالي (شريط بحث المخزون).
/// زرار الحاسبة بيتحرك فوقه بالظبط — مفيش تداخل ومفيش مسافة زيادة.
final ValueNotifier<double> bottomBarInset = ValueNotifier<double>(0);

final ValueNotifier<int> dataRevision = ValueNotifier<int>(0);
void bumpDataRevision() { dataRevision.value++; }

/// عملات الوطن العربي: الرمز ثم الاسم الكامل. الأول (ج.م) هو الافتراضي.
const List<List<String>> kCurrencies = [
  ['ج.م', 'الجنيه المصري'], ['ر.س', 'الريال السعودي'], ['د.إ', 'الدرهم الإماراتي'], ['د.ك', 'الدينار الكويتي'],
  ['ر.ق', 'الريال القطري'], ['د.ب', 'الدينار البحريني'], ['ر.ع', 'الريال العماني'], ['د.أ', 'الدينار الأردني'],
  ['ل.ل', 'الليرة اللبنانية'], ['ل.س', 'الليرة السورية'], ['د.ع', 'الدينار العراقي'], ['ش.ج', 'الشيكل'],
  ['ر.ي', 'الريال اليمني'], ['د.ل', 'الدينار الليبي'], ['د.ت', 'الدينار التونسي'], ['د.ج', 'الدينار الجزائري'],
  ['د.م', 'الدرهم المغربي'], ['أ.م', 'الأوقية الموريتانية'], ['ج.س', 'الجنيه السوداني'], ['ش.ص', 'الشلن الصومالي'],
  ['ف.ج', 'الفرنك الجيبوتي'], ['ف.ق', 'الفرنك القمري'],
];

/// عملة العرض: بتغيّر الرمز الظاهر بس. الأرقام والمخزون والمزامنة ما بتتأثرش.
final ValueNotifier<String> currencySymbol = ValueNotifier<String>('ج.م');
String get curSym => currencySymbol.value;
String currencyName(String sym) {
  for (final c in kCurrencies) { if (c[0] == sym) return c[1]; }
  return kCurrencies.first[1];
}

/// تغيير العملة: تحديث فوري لكل الشاشات + حفظ في إعدادات الحساب.
Future<void> setCurrencySymbol(String sym) async {
  currencySymbol.value = sym;
  bumpDataRevision();
  refreshTick.value++;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(accountScopedKey('currency'), sym);
  } catch (e) { logIt('MartIQ currency save: $e'); }
}

/// ماسنجر عام: رسالة عربية تظهر للمستخدم في أي شاشة (زي رفض السيرفر لحذف).
final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();
void showAppNotice(String text) {
  final s = appMessengerKey.currentState;
  if (s == null) return;
  // رسالة واحدة بس: الجديدة تستبدل القديمة، ومفيش طابور رسائل
  s.clearSnackBars();
  s.showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(text)));
}

String friendlyError(Object e) {
  logIt('MartIQ error: $e');
  final raw = e.toString();
  final m = raw.toLowerCase();
  const netSigns = [
    'socketexception', 'failed host lookup', 'clientexception', 'connection refused',
    'connection closed', 'connection reset', 'connection terminated', 'connection abort',
    'network is unreachable', 'network unreachable', 'no address associated',
    'temporary failure in name resolution', 'handshake', 'timeout', 'timed out',
    'httpexception', 'os error', 'broken pipe', 'unreachable', 'xmlhttprequest',
    'retryablefetch', 'dns', 'offline',
  ];
  if (netSigns.any(m.contains)) {
    return 'الاتصال بالإنترنت ضعيف الآن. حاول بعد قليل، وإن استمرت المشكلة فتحقق من الاتصال';
  }
  if (m.contains('already registered') || m.contains('already been registered') || m.contains('user already exists')) {
    return 'هذا البريد مسجل من قبل، جرّب تسجيل الدخول';
  }
  if (m.contains('token has expired') || m.contains('invalid otp') || m.contains('otp_expired') || m.contains('invalid token') || m.contains('expired')) {
    return 'الكود غير صحيح أو انتهت صلاحيته، اضغط إعادة الإرسال';
  }
  if (m.contains('invalid login credentials')) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
  if (m.contains('invalid format') || m.contains('unable to validate email')) return 'هذا البريد الإلكتروني غير صحيح، راجع كتابته';
  if (m.contains('database error saving new user')) return 'رفض الخادم إنشاء الحساب، حاول بعد قليل';
  if (m.contains('email not confirmed')) return 'البريد الإلكتروني غير مؤكد. اكتب الكود الذي وصلك على بريدك';
  if (m.contains('same_password') || m.contains('should be different from the old password') || m.contains('different from the old')) {
    return 'لا يمكن استخدام كلمة مرور قديمة';
  }
  if (m.contains('weak_password') || m.contains('weak password') || m.contains('password should be')) return 'كلمة المرور ضعيفة، اختر واحدة أقوى';
  if (m.contains('rate limit') || m.contains('too many') || m.contains('only request this after')) return 'محاولات كثيرة، انتظر قليل ثم حاول مرة أخرى';
  if (m.contains('sqlite') || m.contains('databaseexception') || m.contains('no such column') || m.contains('no such table') || m.contains('database is locked')) {
    return 'توجد مشكلة في بيانات التطبيق على الهاتف. أغلق التطبيق وافتحه مرة أخرى، وإن استمرت المشكلة فتواصل معنا';
  }
  if (RegExp(r'[\u0600-\u06FF]').hasMatch(raw)) {
    // بناخد المقطع العربي بس — أي كود أو details أو اسم جدول بيتشال
    final ar = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\s،.:!؟0-9%()\-]{4,}').firstMatch(raw);
    final cut = ar?.group(0)?.trim() ?? '';
    // لو المقطع فيه أي أثر تقني، بنرجع الرسالة العامة بدل ما يتسرب
    final leak = RegExp(r'exception|postgrest|42501|pgrst|sql|select |insert |update |delete |null|code|detail|policy|table|function|\$',
        caseSensitive: false);
    if (cut.isNotEmpty && !leak.hasMatch(cut)) return cut;
  }
  if (m.contains('42501') || m.contains('postgrestexception') || m.contains('pgrst')) return kGenericError;
  return kGenericError;
}

/// التفاصيل التقنية للخطأ: كود الخادم ورسالته — عشان أي فشل يبقى له سبب ظاهر.
String errorTech(Object e) {
  try {
    final dyn = e as dynamic;
    final code = dyn.code;
    final msg = dyn.message;
    final details = dyn.details;
    final parts = <String>[];
    if (code is String && code.trim().isNotEmpty) parts.add('كود ${code.trim()}');
    if (msg is String && msg.trim().isNotEmpty) parts.add(msg.trim());
    if (details is String && details.trim().isNotEmpty) parts.add(details.trim());
    if (parts.isNotEmpty) return parts.join(' · ');
  } catch (_) {}
  return e
      .toString()
      .replaceAll(RegExp(r'^Exception:\s*'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// سبب فشل المزامنة بالعربي + التفاصيل التقنية. مفيش رسالة «حاول مرة أخرى» لوحدها.
String syncErrorText(Object e) {
  final tech = errorTech(e);
  final low = tech.toLowerCase();
  String head;
  if (low.contains('not signed in') || low.contains('28000') || low.contains('jwt')) {
    head = 'انتهت صلاحية الدخول. سجّل الدخول من جديد';
  } else if (low.contains('access_denied') || low.contains('42501')) {
    head = 'الخادم رفض العملية لهذا الحساب';
  } else if (low.contains('timeout') || low.contains('timed out')) {
    head = 'الخادم تأخر في الرد';
  } else if (RegExp(r'socketexception|failed host lookup|clientexception|connection (refused|closed|reset|terminated|abort)|network|handshake|os error|broken pipe|offline|dns')
      .hasMatch(low)) {
    head = 'الاتصال بالإنترنت انقطع أثناء المزامنة';
  } else {
    head = 'رفض الخادم طلب المزامنة';
  }
  // المستخدم بيشوف كلام عربي مفهوم بس. التفاصيل التقنية بتتسجل في اللوج الداخلي
  // (logIt وrememberSyncError) وعمرها ما بتوصل للشاشة.
  final arabic = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\s،.:!؟0-9%()\-]{4,}').firstMatch(tech)?.group(0)?.trim() ?? '';
  final leak = RegExp(r'exception|postgrest|pgrst|sql|select |insert |update |delete |socket|client|host|port|http|url|os error|errno|\$',
      caseSensitive: false);
  if (arabic.isNotEmpty && !leak.hasMatch(arabic)) return arabic;
  return head;
}

/// نص خطأ إداري: بنعرض سبب السيرفر لو فيه كلام مفهوم، وإلا الرسالة العامة.
String adminErrorText(Object e, String fallback) {
  final raw = e.toString();
  String? server;
  try {
    final dyn = e as dynamic;
    final m = dyn.message;
    if (m is String && m.trim().isNotEmpty) server = m.trim();
  } catch (_) {}
  server ??= raw;
  // بنشيل أي أثر تقني حوالين النص
  final ar = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\s،.:!؟0-9%()\-]{3,}').firstMatch(server)?.group(0)?.trim();
  if (ar != null && ar.isNotEmpty) return ar;
  return fallback;
}

/// الحساب المجمد ميقدرش يكتب أي حاجة — والسيرفر كمان بيرفض (سياسة RLS).
void ensureNotFrozen() {
  if (AccountStore.instance.isFrozen) throw Exception('تم إيقاف حسابك مؤقت');
}

/// أكبر وقت حائط موثوق على الجهاز: ساعة الجهاز، أو آخر وقت اتخزن، أو وقت آخر رد من السيرفر.
/// رجوع ساعة الجهاز لورا مابيقلّلش الناتج، فمايفيدش في تمديد الصلاحية.
DateTime trustedNowOf({DateTime? deviceNow, DateTime? stored, DateTime? lastServer}) {
  var t = deviceNow ?? DateTime.now();
  if (stored != null && stored.isAfter(t)) t = stored;
  if (lastServer != null && lastServer.isAfter(t)) t = lastServer;
  return t;
}

/// الصلاحية خلصت؟ مفيش تاريخ انتهاء = خلصت (البوابة مقفولة).
bool inviteExpiredAt(DateTime? expiresAt, DateTime trustedNow) =>
    expiresAt == null || !trustedNow.isBefore(expiresAt);

/// مفتاح إعدادات خاص بالحساب الحالي — عشان حساب ما يورثش إعدادات حساب تاني على نفس الجهاز.
String accountScopedKey(String base) {
  final k = AccountStore.instance.sessionKey.trim().toLowerCase();
  if (k.isEmpty) return base;
  return '${base}_${sha256.convert(utf8.encode(k)).toString().substring(0, 10)}';
}

String newUuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hx(int a, int e) => b.sublist(a, e).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hx(0, 4)}-${hx(4, 6)}-${hx(6, 8)}-${hx(8, 10)}-${hx(10, 16)}';
}

/// لحظة فتح التطبيق — شاشة الشعار بتتحسب منها.
DateTime appLaunchAt = DateTime.now();

/// أوقات المزامنة الخلفية الثابتة (كل ٦ ساعات على الساعة، بالتوقيت المحلي للجهاز).
const List<int> kBackgroundSyncHours = [0, 6, 12, 18];
const String kBackgroundSyncTask = 'martiq-sync';

/// المدة لحد أقرب وقت مزامنة جاي (١٢ص / ٦ص / ١٢م / ٦م).
Duration untilNextBackgroundSync(DateTime now) {
  for (final h in kBackgroundSyncHours) {
    final at = DateTime(now.year, now.month, now.day, h);
    if (at.isAfter(now)) return at.difference(now);
  }
  return DateTime(now.year, now.month, now.day + 1, kBackgroundSyncHours.first).difference(now);
}

/// يشتغل في الخلفية: يرفع المعلّق بس. مفيش إشعار ومفيش أي سحب زيادة من السيرفر.
@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      final online = await ensureCloud(sync: false);
      if (online) {
        await AccountStore.instance.loadLocal();
        await AccountStore.instance.loadInviteState();
        // الصلاحية خلصت أو الحساب موقوف: مفيش أي رفع
        if (!AccountStore.instance.inviteBlocked && !AccountStore.instance.isFrozen) {
          await ShopDb.instance.ensureFor(AccountStore.instance.sessionKey);
          await SyncService.syncNow();
        }
      }
    } catch (e) {
      logIt('MartIQ background sync: $e');
    }
    // نجدول اللي بعده على أقرب وقت ثابت
    await scheduleBackgroundSync();
    return true;
  });
}

/// جدولة المزامنة الجاية على أقرب وقت ثابت (OneTime + إعادة جدولة، مش periodic).
Future<void> scheduleBackgroundSync() async {
  try {
    await Workmanager().registerOneOffTask(
      kBackgroundSyncTask,
      'martiqSync',
      initialDelay: untilNextBackgroundSync(DateTime.now()),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.replace,
    );
  } catch (e) {
    logIt('MartIQ background schedule: $e');
  }
}

Future<void> initBackgroundSync() async {
  try {
    await Workmanager().initialize(backgroundSyncDispatcher);
    await scheduleBackgroundSync();
  } catch (e) {
    logIt('MartIQ background init: $e');
  }
}

Future<void> main() async {
  appLaunchAt = DateTime.now();
  WidgetsFlutterBinding.ensureInitialized();
  // أي خطأ في الرسم بيظهر كشاشة مفهومة بدل شاشة رمادية فاضية
  ErrorWidget.builder = (details) => buildFallbackScreen('حدثت مشكلة في العرض', details.exceptionAsString());
  runApp(MartIQBootstrap());
  // مزامنة الخلفية كل ٦ ساعات على الساعة (١٢/٦/١٢/٦) — مفيش إشعار
  initBackgroundSync();
}

/// لوج بيتكتم في نسخة الإصدار.
void logIt(String message) {
  // سجل التشخيص في نسخة التطوير بس: نسخة المستخدم ما بتطبعش أي حاجة على logcat
  if (kDebugMode) debugPrint(message);
}

/// كلمة المرور فيها حرف تحكم (null byte / سطر جديد / تبويب)؟ السيرفر بيقطع النص عندها.
bool passwordHasControlChars(String v) => v.codeUnits.any((c) => c < 0x20 || c == 0x7f);

/// سياسة كلمة المرور: ٨ لـ١٦ حرف، وفيهم حرف كبير وصغير ورقم ورمز.
/// بيرجع رسالة عربية واضحة، أو null لو الكلمة مطابقة.
const String passwordPolicyHint = 'يجب أن تكون كلمة المرور مكونة من ٨ إلى ١٦ حرف\nوتحتوي على حرف كبير وحرف صغير ورمز ورقم';
String? passwordPolicyError(String pw) {
  if (pw.length < 8) return 'يجب أن تكون كلمة المرور ٨ أحرف على الأقل';
  if (pw.length > 16) return 'الحد الأقصى لكلمة المرور ١٦ حرف';
  final hasUpper = RegExp(r'[A-Z]').hasMatch(pw);
  final hasLower = RegExp(r'[a-z]').hasMatch(pw);
  final hasDigit = RegExp(r'[0-9]').hasMatch(pw);
  final hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(pw);
  if (!hasUpper || !hasLower || !hasDigit || !hasSymbol) return 'يجب أن تحتوي على حرف كبير وحرف صغير ورقم ورمز';
  return null;
}

String shortErrorLine(String raw) {
  var t = raw.replaceFirst('Exception: ', '').trim();
  t = t.split('\n').first.trim();
  if (t.length > 140) t = '${t.substring(0, 140)}…';
  return t;
}

/// شاشة الافتتاح: خلفية فاتحة ثابتة في الوضعين، وشعار التطبيق الشفاف في النص.
class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});
  static const splashNavy = Color(0xFF01123E);
  static const splashPaper = Color(0xFFF4F6F5);
  @override Widget build(BuildContext context) => Container(
    color: splashPaper, // نفس خلفية التطبيق الفاتحة — ثابتة في الوضعين
    child: Center(child: Image.asset('assets/splash.png', width: 116, filterQuality: FilterQuality.medium)),
  );
}

Widget buildFallbackScreen(String title, String details) => Directionality(
  textDirection: TextDirection.rtl,
  child: Material(
    color: bg,
    child: SafeArea(child: Padding(padding: EdgeInsets.all(22), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Icon(Icons.storefront, color: navy, size: 56),
      SizedBox(height: 14),
      Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: navy)),
      SizedBox(height: 8),
      Text(shortErrorLine(details), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: navy, height: 1.5, fontSize: 12.5)),
      SizedBox(height: 14),
      Theme(
        data: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: navy)),
        child: ExpansionTile(
          title: const Text('تفاصيل', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          children: [Padding(padding: const EdgeInsets.all(12), child: SelectableText(details, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, height: 1.4)))],
        ),
      ),
    ])))),
);

class MartIQBootstrap extends StatefulWidget {
  const MartIQBootstrap({super.key});
  @override State<MartIQBootstrap> createState() => _MartIQBootstrapState();
}

class _MartIQBootstrapState extends State<MartIQBootstrap> {
  late Future<void> _init = _boot();
  String? _error;

  Future<void> _boot() async {
    _error = null;
    // قاعدة البيانات أساسية: لو فشلت مفيش تطبيق
    try {
      await AccountStore.instance.loadLocal().timeout(const Duration(seconds: 3));
      await loadThemeMode();
      activePalette.value = (appThemeMode.value == ThemeMode.dark ||
          (appThemeMode.value == ThemeMode.system && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark)) ? darkPalette : lightPalette;
      await ShopDb.instance.init(accountKey: AccountStore.instance.sessionKey, allowMigrate: true).timeout(const Duration(seconds: 8));
    } catch (e) {
      logIt('MartIQ boot db error: $e');
      _error = 'تعذر فتح بيانات التطبيق على الجهاز. أغلق التطبيق وافتحه مرة أخرى، وإن استمرت المشكلة فتواصل معنا.';
      throw Exception(_error);
    }
    final leftMs = 1000 - DateTime.now().difference(appLaunchAt).inMilliseconds;
    if (leftMs > 0) await Future<void>.delayed(Duration(milliseconds: leftMs));
    _initCloud();
  }

  /// تهيئة السحابة والمزامنة في الخلفية بعد ما الواجهة تظهر.
  Future<void> _initCloud() async {
    // مفيش مزامنة ولا سحابة قبل ما حالة الحساب تبان
    await AccountStore.instance.ensureInviteChecked();
    if (AccountStore.instance.inviteBlocked) return;
    await ensureCloud();
  }

  void _retry() {
    setState(() { _init = _boot(); });
  }

  @override Widget build(BuildContext context) => FutureBuilder<void>(
    future: _init,
    builder: (ctx, snap) {
      if (snap.connectionState != ConnectionState.done) {
        final dark = activePalette.value == darkPalette;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: martiqTheme(Brightness.light),
          darkTheme: martiqTheme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const BrandSplash(),
        );
      }
      if (snap.hasError) {
        final darkErr = activePalette.value == darkPalette;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: martiqTheme(Brightness.light),
          darkTheme: martiqTheme(Brightness.dark),
          themeMode: darkErr ? ThemeMode.dark : ThemeMode.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SafeArea(child: Padding(padding: EdgeInsets.all(22), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Icon(Icons.storefront, color: navy, size: 56),
              SizedBox(height: 14),
              Text('حدثت مشكلة في التشغيل', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: navy)),
              SizedBox(height: 8),
              Text(shortErrorLine('${snap.error}'), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: navy, height: 1.5, fontSize: 12.5)),
              const SizedBox(height: 16),
              FilledButton(onPressed: _retry, child: const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('حاول مرة أخرى', style: TextStyle(fontWeight: FontWeight.bold)))),
              const SizedBox(height: 10),
              ExpansionTile(
                title: const Text('تفاصيل', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                children: [Padding(padding: const EdgeInsets.all(12), child: SelectableText('${snap.error}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, height: 1.4)))],
              ),
            ])))),
          ),
        );
      }
      return const MartIQApp();
    },
  );
}

const List<String> kSyncTables = ['products', 'stock_moves', 'sales', 'expenses', 'returns', 'customers', 'suppliers', 'notes'];
/// الكتالوج (مصدري) والباركود على نفس مسار باقي الجداول: دفعة رفع واحدة كل ٥٠٠ صف،
/// وصفحة سحب ٥٠٠٠ زي DeltaSync — بدل ٥٠ صف وطلب لكل صف.
const int kCatalogBatch = 500;
/// صفحة سحب الكتالوج: ١٠٠٠ صف — ده سقف PostgREST نفسه (db-max-rows)،
/// فأي رقم أكبر بيرجع ١٠٠٠ صف ويخلّي اللفة تفتكر إنها خلصت وتضيّع الباقي.
const int kCatalogPage = 1000;
/// كل ٦ دفعات بتتبعت مع بعض (٦ طلبات متوازية) — ٣٠٠٠ صف في أقل من ١٠ ثواني.
const int kCatalogConcurrency = 6;

/// كل الجداول المحلية اللي «حذف بيانات المحل» بيمسحها — لازم تشمل الكتالوج
/// والباركود وسجل الرفض كمان، وإلا صفوفهم بتفضل على الجهاز بعد المسح.
const List<String> kLocalWipeTables = [...kSyncTables, 'source_products', 'product_barcodes', 'sync_rejects'];

/// المفتاح اللي بنستخدمه لتحديث صف واحد في كل جدول.
/// products مفتاحه code، والباقي id. (expenses ملهاش عمود code خالص)
const Map<String, String> kSyncKeyColumn = {
  'products': 'code',
  'stock_moves': 'id',
  'sales': 'id',
  'expenses': 'id',
  'returns': 'id',
  'customers': 'id',
  'suppliers': 'id',
  'notes': 'id',
};

/// محتوى الملاحظة بيتخزن نص JSON محليًا وبيتبعت للسيرفر كـ jsonb.
/// ملفات الملاحظات المستوردة بتيجي بجذر نوعه «document»، ومحرّر التطبيق بيعرف
/// الجذر «page» بس — أي نوع تاني بيتعرض كبلوك فاضي اسمه placeholder. بنوحّد
/// الجذر لـpage قبل التحميل، وبنفك التغليف المزدوج لو المحتوى متشفر مرتين.
Map<String, dynamic>? noteDocumentFromRaw(Object? raw) {
  Object? decoded = raw;
  for (var i = 0; i < 3; i++) {
    if (decoded is String) {
      final t = decoded.trim();
      if (t.isEmpty) return null;
      try {
        decoded = jsonDecode(t);
      } catch (_) {
        return null;
      }
    } else {
      break;
    }
  }
  if (decoded is! Map) return null;
  final inner = decoded['document'];
  if (inner is! Map) return null;
  final doc = Map<String, dynamic>.from(inner.map((k, v) => MapEntry('$k', v)));
  if ('${doc['type'] ?? ''}' != 'page') doc['type'] = 'page';
  return {'document': doc};
}

Object _decodeNoteContent(Object? raw) {
  if (raw is Map) return raw;
  final s = '${raw ?? ''}'.trim();
  if (s.isEmpty) return <String, dynamic>{};
  try {
    final v = jsonDecode(s);
    return v is Map ? v : <String, dynamic>{};
  } catch (_) {
    return <String, dynamic>{};
  }
}

const String kPartyTableSql = '''CREATE TABLE IF NOT EXISTS %T(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, amount REAL NOT NULL DEFAULT 0, due_date TEXT, note TEXT, paid INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''';

Future<void> ensurePartyTables(Database d) async {
  await d.execute(kPartyTableSql.replaceAll('%T', 'customers'));
  await d.execute(kPartyTableSql.replaceAll('%T', 'suppliers'));
}

Future<void> createMartiqSchema(Database d) async {
  await d.execute('''CREATE TABLE products(code TEXT PRIMARY KEY, name TEXT NOT NULL, quantity REAL NOT NULL DEFAULT 0, avg_cost REAL NOT NULL DEFAULT 0, sale_price REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
  await d.execute('''CREATE TABLE stock_moves(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL, qty REAL NOT NULL, unit_cost REAL NOT NULL, total_cost REAL NOT NULL, type TEXT, target_qty REAL, created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
  await d.execute('''CREATE TABLE sales(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL, product_name TEXT NOT NULL, qty REAL NOT NULL, unit_price REAL NOT NULL, unit_cost REAL NOT NULL, revenue REAL NOT NULL, gross_profit REAL NOT NULL, created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
  await d.execute('''CREATE TABLE expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount REAL NOT NULL, due_date TEXT, paid INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
  await d.execute('''CREATE TABLE IF NOT EXISTS returns(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL, product_name TEXT NOT NULL, kind TEXT NOT NULL, qty REAL NOT NULL, unit_price REAL NOT NULL, unit_cost REAL NOT NULL, amount REAL NOT NULL, profit_delta REAL NOT NULL DEFAULT 0, reason TEXT, created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
  await d.execute(kPartyTableSql.replaceAll('%T', 'customers'));
  await d.execute(kPartyTableSql.replaceAll('%T', 'suppliers'));
  await ensureNotesTable(d);
  await d.execute('CREATE INDEX IF NOT EXISTS idx_sales_date ON sales(created_at)');
  await d.execute('CREATE INDEX IF NOT EXISTS idx_sales_code ON sales(code)');
}

/// جدول الملاحظات: المحتوى الغني بيتخزن JSON نصي، والنص المجرد للبحث والعرض السريع.
Future<void> ensureNotesTable(Database d) async {
  await d.execute('''CREATE TABLE IF NOT EXISTS notes(id INTEGER PRIMARY KEY AUTOINCREMENT, note_key TEXT NOT NULL, title TEXT NOT NULL DEFAULT '', content TEXT NOT NULL DEFAULT '{}', plain_text TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
}

/// بتضيف أي عمود مزامنة ناقص، جدول جدول. آمنة تتكرر ومن غير ما تفقد أي صف.
Future<void> ensureReturnsTable(Database d) async {
  await d.execute('''CREATE TABLE IF NOT EXISTS returns(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL, product_name TEXT NOT NULL, kind TEXT NOT NULL, qty REAL NOT NULL, unit_price REAL NOT NULL, unit_cost REAL NOT NULL, amount REAL NOT NULL, profit_delta REAL NOT NULL DEFAULT 0, reason TEXT, created_at TEXT NOT NULL, updated_at TEXT, sync_id TEXT, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0, remote_updated_at TEXT)''');
}

/// تصليح مرة واحدة (v11): ربح المرتجعات القديمة بيتعاد حسابه من قيم الصف نفسه
/// بنفس معادلة الخادم، عشان الصفوف اللي كانت بتترفض ترفع، وتقارير الأرباح
/// تبقى متسقة مع اللي بيترفع. الصفوف المتصلحة بتتعلم dirty=1 عشان ترفع تاني.
Future<void> fixLegacyReturnProfit(Database d) async {
  try {
    final now = utcIso(DateTime.now());
    final n = await d.rawUpdate(
      "UPDATE returns SET profit_delta = round(-(qty * (unit_price - unit_cost)), 2), "
      "dirty = 1, updated_at = ? "
      "WHERE COALESCE(deleted, 0) = 0 AND kind = 'sale' "
      "AND qty IS NOT NULL AND unit_price IS NOT NULL AND unit_cost IS NOT NULL "
      "AND ABS(profit_delta - (-(qty * (unit_price - unit_cost)))) > 0.005",
      [now],
    );
    // حجز قديم لنفس السبب بيتشال، والصف هيرفع من جديد بالقيمة الصح
    try {
      await d.delete('sync_rejects',
          where: "table_name = 'returns' AND server_message LIKE ?", whereArgs: ['%ربح المرتجع%']);
    } catch (_) {}
    logIt('MartIQ returns profit repair: $n rows');
  } catch (e) {
    logIt('MartIQ returns profit repair: $e');
  }
}

/// ترقيم الأوردر الجديد: خمس خانات من 10000 لـ 99999.
/// الأرقام القديمة بتفضل زي ما هي ومش بتتعاد كتابتها، والجديد بيتأكد إن
/// الرقم مش مستخدم قبل كده، ولو مستخدم بيقفز للي بعده.
const int kOrderMin = 10000;
const int kOrderMax = 99999;

/// «الأجهزة النشطة»: كل الأجهزة اللي داخلة بنفس الحساب — عرض بس.
class UnsyncedPage extends StatefulWidget {
  /// مصدر الصفوف — بيتغير في التستات بس.
  final Future<List<Map<String, Object?>>> Function()? loadRows;
  const UnsyncedPage({super.key, this.loadRows});
  @override State<UnsyncedPage> createState() => _UnsyncedPageState();
}

class _UnsyncedPageState extends State<UnsyncedPage> {
  bool loading = true;
  List<Map<String, Object?>> rows = const [];

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final r = await (widget.loadRows ?? ShopDb.instance.quarantinedRows)();
    if (!mounted) return;
    setState(() { rows = r; loading = false; });
  }

  String _label(String table) {
    switch (table) {
      case 'sales': return 'بيعة';
      case 'returns': return 'مرتجع';
      case 'stock_moves': return 'حركة مخزون';
      case 'expenses': return 'مصروف';
      case 'customers': return 'عميل';
      case 'suppliers': return 'مورد';
      case 'products': return 'صنف';
      default: return 'عملية';
    }
  }

  Future<void> _retry(Map<String, Object?> r) async {
    await ShopDb.instance.retryQuarantined('${r['sync_id']}');
    SyncService.syncNow();
    await _load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 1), content: Text('ستُعاد محاولة الرفع')));
  }

  Future<void> _drop(Map<String, Object?> r) async {
    await ShopDb.instance.dropQuarantined('${r['sync_id']}');
    await _load();
  }

  /// إعادة كل الصفوف المحجوزة مرة واحدة: كل صف بيرجع لحالة نظيفة، وبعدها مزامنة.
  Future<void> _retryAll() async {
    final all = List<Map<String, Object?>>.from(rows);
    for (final r in all) {
      await ShopDb.instance.retryQuarantined('${r['sync_id']}');
    }
    SyncService.syncNow();
    await _load();
    if (mounted) {
      final m = appMessengerKey.currentState ?? ScaffoldMessenger.of(context);
      m.clearSnackBars();
      m.showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text('أُعيدت ${all.length} عملية إلى الطابور وستتم المحاولة مع المزامنة')));
    }
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('عمليات لم تتزامن'), actions: [
      if (!loading && rows.isNotEmpty) TextButton(onPressed: _retryAll, child: const Text('إعادة الكل')),
    ]),
    body: loading ? const Center(child: CircularProgressIndicator()) : (rows.isEmpty
      ? Center(child: Text('لا توجد عمليات معلقة', style: TextStyle(color: muted, fontSize: 14)))
      : ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (c, i) {
            final r = rows[i];
            final code = '${r['code'] ?? ''}'.trim();
            final qty = numOf(r['qty']);
            final msg = '${r['server_message'] ?? ''}'.trim();
            return Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.error_outline, size: 18, color: danger),
                const SizedBox(width: 6),
                Expanded(child: Text('${_label('${r['table_name']}')} · $code', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 13.5))),
              ]),
              if (qty != 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('الكمية ${money.format(qty)}', style: TextStyle(color: muted, fontSize: 12))),
              if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(msg, style: TextStyle(color: muted, fontSize: 11.5))),
              const SizedBox(height: 8),
              Row(children: [
                TextButton(onPressed: () => _retry(r), child: const Text('إعادة المحاولة')),
                const Spacer(),
                TextButton(onPressed: () => _drop(r), style: TextButton.styleFrom(foregroundColor: danger), child: const Text('حذف')),
              ]),
            ])));
          },
        )),
  ));
}

/// جهاز مسجّل على نفس الحساب (للعرض بس — مفيش تحكم من الكارت).
class ActiveDevice {
  final String tag;
  final String deviceId;
  final String name;
  final DateTime? lastSeen;
  const ActiveDevice({required this.tag, required this.deviceId, required this.name, this.lastSeen});

  bool get active => lastSeen != null && DateTime.now().difference(lastSeen!) < const Duration(days: 7);

  Map<String, Object?> toJson() => {'tag': tag, 'device_id': deviceId, 'name': name, 'last_seen': lastSeen?.toIso8601String()};

  static ActiveDevice fromJson(Map<String, Object?> m) => ActiveDevice(
        tag: '${m['tag'] ?? ''}',
        deviceId: '${m['device_id'] ?? ''}',
        name: '${m['name'] ?? ''}',
        lastSeen: DateTime.tryParse('${m['last_seen'] ?? ''}'),
      );
}

/// آخر مرة اتحدّثت فيها قائمة الأجهزة (للكاش الأوفلاين).
String devicesCacheAtKey() => accountScopedKey('devices_cache_at');
String devicesCacheKey() => accountScopedKey('devices_cache');

/// يسجّل الجهاز الحالي على السيرفر (آخر ظهور + الاسم) ويرجّع قائمة الأجهزة.
Future<List<ActiveDevice>?> syncDevicesRegistry({bool push = true}) async {
  try {
    final uid = cloudReady ? Supabase.instance.client.auth.currentUser?.id : null;
    if (uid == null) return null;
    final tag = await deviceTag();
    final me = await deviceId();
    final prefs = await SharedPreferences.getInstance();
    if (push) {
      await Supabase.instance.client.from('device_tags').upsert({
        'user_id': uid,
        'tag': tag,
        'device_id': me,
        'device_name': 'جهاز $tag',
        'last_seen': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,device_id');
    }
    final rows = await Supabase.instance.client.from('device_tags').select('tag, device_id, device_name, last_seen').eq('user_id', uid);
    // تعارض: نفس الكود مسجل على جهاز تاني في نفس الحساب
    final clash = (rows as List).any((r) => '${(r as Map)['tag'] ?? ''}' == tag && '${r['device_id'] ?? ''}'.trim() != me);
    await prefs.setBool(accountScopedKey('tag_conflict'), clash);
    final list = (rows as List).map((r) {
      final m = Map<String, Object?>.from(r as Map);
      return ActiveDevice.fromJson({
        'tag': m['tag'],
        'device_id': m['device_id'],
        'name': m['device_name'] ?? 'جهاز ${m['tag']}',
        'last_seen': m['last_seen'],
      });
    }).toList()
      ..sort((a, b) => (b.lastSeen ?? DateTime(2000)).compareTo(a.lastSeen ?? DateTime(2000)));
    await prefs.setString(devicesCacheKey(), jsonEncode(list.map((d) => d.toJson()).toList()));
    await prefs.setString(devicesCacheAtKey(), utcIso(DateTime.now()));
    return list;
  } catch (e) {
    logIt('MartIQ devices registry: $e');
    return null;
  }
}

/// قائمة الأجهزة من الكاش (بتشتغل أوفلاين) ومعاها وقت آخر تحديث.
Future<(List<ActiveDevice>, DateTime?)> cachedDevices() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(devicesCacheKey());
    final at = DateTime.tryParse(prefs.getString(devicesCacheAtKey()) ?? '');
    if (raw == null || raw.isEmpty) return (<ActiveDevice>[], at);
    final list = (jsonDecode(raw) as List).map((e) => ActiveDevice.fromJson(Map<String, Object?>.from(e as Map))).toList();
    return (list, at);
  } catch (e) {
    return (<ActiveDevice>[], null);
  }
}

/// حماية الجلسة: لو السيرفر قال إن الجلسة دي اتقفلت (سقف الجلسات)،
/// بنخرج ونعرض رسالة واضحة بدل ما المستخدم يشوف محل فاضي.
Future<void> guardSession() async {
  // بوابة كود التفعيل شاشة مسجّل فيها الدخول: مفيش طرد منها لشاشة الدخول.
  if (AccountStore.instance.signedIn && AccountStore.instance.inviteBlocked) return;
  // جلسة واحدة لكل حساب: الجلسة اللي اتقفلت بتخرج على طول، من غير أي رسالة.
  if (!await sessionAliveOnServer()) {
    AccountStore.instance.sessionRevokedNotice = '';
    await AccountStore.instance.signOut();
  }
}

/// الجلسة الحالية لسه سارية على السيرفر؟ (سقف الجلسات بيسقط الأقدم)
Future<bool> sessionAliveOnServer() async {
  try {
    if (!cloudReady) return true;
    if (Supabase.instance.client.auth.currentUser == null) return true;
    final r = await Supabase.instance.client.rpc('session_is_current').timeout(const Duration(seconds: 10));
    // الرد الصريح false بس معناه إن الجلسة اتقفلت. أي رد تاني (null/ناقص) مش دليل:
    // الحساب اللي كود تفعيله متوقف بيرجع ردود ناقصة، ومينفعش نطرد صاحبه لشاشة الدخول.
    if (r == null) return true;
    return r != false;
  } catch (e) {
    logIt('MartIQ session check: $e');
    return true; // مفيش نت: منقفلش على المستخدم
  }
}

/// آخر فتح للتطبيق: بيتكتب على البروفايل مع throttle (١٠ دقايق)، وأول فتح في اليوم دايمًا.
Future<void> touchLastSeen({bool force = false}) async {
  try {
    if (!cloudReady) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    final key = accountScopedKey('last_seen_sent');
    final now = DateTime.now();
    final last = DateTime.tryParse(prefs.getString(key) ?? '');
    final sameDay = last != null && last.year == now.year && last.month == now.month && last.day == now.day;
    if (!force && last != null && sameDay && now.difference(last) < const Duration(minutes: 10)) return;
    // نبضة آخر فتح: دالة على السيرفر عشان ماتتقفلش ببوابة التفعيل ولا بسياسات الجدول
    await Supabase.instance.client.rpc('martiq_touch_last_seen').timeout(const Duration(seconds: 10));
    await prefs.setString(key, now.toIso8601String());
  } catch (e) {
    logIt('MartIQ last seen: $e');
  }
}

/// كود الجهاز: حرف لاتين كبير + حرف أو رقم (AB أو A1) بيتحطوا قبل رقم الأوردر الجديد.
/// الأوردرات القديمة (OR-10001) بتفضل بأرقامها زي ما هي.
const String kDeviceTagKey = 'device_tag';
const String kDeviceIdKey = 'device_id';

bool isValidDeviceTag(String t) => RegExp(r'^[A-Z][A-Z0-9]$').hasMatch(t);

String _randomDeviceTag() {
  // من غير I و O عشان ما يتلخبطوش مع 1 و 0
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  final r = Random.secure();
  return '${letters[r.nextInt(letters.length)]}${letters[r.nextInt(letters.length)]}';
}

/// معرّف ثابت للجهاز، بيتولّد مرة واحدة وبيفضل مع التحديثات.
Future<String> deviceId() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = (prefs.getString(kDeviceIdKey) ?? '').trim();
  if (saved.isNotEmpty) return saved;
  final id = newUuid();
  await prefs.setString(kDeviceIdKey, id);
  return id;
}

/// كود الجهاز الحالي. بيتولّد تلقائيًا أول مرة، والمستخدم يقدر يغيّره من الإعدادات.
/// الكود مربوط بالجهاز + الحساب: كل حساب على نفس الموبايل ليه كوده المستقل،
/// ومش بيقرا كود حساب تاني.
String deviceTagKey() => accountScopedKey(kDeviceTagKey);

Future<String> deviceTag() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = (prefs.getString(deviceTagKey()) ?? '').trim().toUpperCase();
  if (isValidDeviceTag(saved)) return saved;
  final tag = _randomDeviceTag();
  await prefs.setString(deviceTagKey(), tag);
  return tag;
}

Future<void> saveDeviceTag(String tag) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(deviceTagKey(), tag.trim().toUpperCase());
}

/// كود جديد عند التعارض مع جهاز تاني.
Future<String> newDeviceTag() async {
  final tag = _randomDeviceTag();
  await saveDeviceTag(tag);
  return tag;
}

/// رقم الأوردر: OR-<رقم> — من غير كود جهاز (جهاز واحد لكل حساب).
String formatOrderNo(int n, [String? tag]) => 'OR-${n.toString().padLeft(5, '0')}';

Future<Set<String>> _usedOrderNos(DatabaseExecutor db) async {
  final rows = await db.query('sales', columns: ['order_no'], where: "order_no IS NOT NULL AND order_no <> ''");
  return rows.map((r) => '${r['order_no']}').toSet();
}

Future<int> _seq5(DatabaseExecutor db) async {
  final meta = await db.query('meta', where: 'key = ?', whereArgs: ['order_seq5']);
  if (meta.isEmpty) return kOrderMin - 1;
  return int.tryParse('${meta.first['value']}') ?? (kOrderMin - 1);
}

Future<void> _saveSeq5(DatabaseExecutor db, int n) =>
    db.insert('meta', {'key': 'order_seq5', 'value': '$n'}, conflictAlgorithm: ConflictAlgorithm.replace);

/// أول رقم فاضي من n، ولو العدد خلص بيلف من الأول.
int _nextFreeOrderNo(int n, Set<String> used, [String? tag]) {
  var v = (n < kOrderMin || n > kOrderMax) ? kOrderMin : n;
  var guard = 0;
  while (used.contains(formatOrderNo(v, tag)) && guard <= (kOrderMax - kOrderMin)) {
    v += 1;
    if (v > kOrderMax) v = kOrderMin;
    guard += 1;
  }
  return v;
}

Future<String> allocateOrderNo(DatabaseExecutor db) async {
  final used = await _usedOrderNos(db);
  // الترقيم الجديد بيبدأ من OR-10001: بنحسب من أعلى رقم OR- موجود فعلاً،
  // والأرقام القديمة بكود الجهاز (JT-10001) مش بتأثر عليه.
  var maxOr = kOrderMin - 1;
  for (final no in used) {
    if (no.startsWith('OR-')) {
      final v = int.tryParse(no.substring(3));
      if (v != null && v > maxOr) maxOr = v;
    }
  }
  final n = _nextFreeOrderNo(maxOr + 1, used);
  await _saveSeq5(db, n);
  return formatOrderNo(n);
}

/// بيكمل رقم الأوردر لأي صف ناقص (صفوف قديمة، أو جاية من السحابة أو نسخة قديمة).
/// بيقرأ الأرقام المستخدمة مرة واحدة، فالاستعادة الكبيرة ما بتعلقش.
Future<void> ensureOrderNumbers(DatabaseExecutor d) async {
  try {
    final missing = await d.query('sales', columns: ['id'], where: "order_no IS NULL OR order_no = ''", orderBy: 'created_at ASC, id ASC');
    if (missing.isEmpty) return;
    final used = await _usedOrderNos(d);
    final tag = await deviceTag();
    var n = await _seq5(d);
    for (final row in missing) {
      n = _nextFreeOrderNo(n + 1, used, tag);
      final no = formatOrderNo(n, tag);
      used.add(no);
      await d.update('sales', {'order_no': no}, where: 'id = ?', whereArgs: [row['id']]);
    }
    await _saveSeq5(d, n);
  } catch (e) {
    logIt('MartIQ ensureOrderNumbers: $e');
  }
}

/// جداول وأعمدة المخزون على السيرفر: صفوف مرفوضة + علامة «مرفوضة» على البيعة + نوع الحركة.
Future<void> ensureStockTables(Database d) async {
  await d.execute('CREATE TABLE IF NOT EXISTS sync_rejects(sync_id TEXT PRIMARY KEY, table_name TEXT, code TEXT, qty REAL, server_code TEXT, server_message TEXT, created_at TEXT NOT NULL)');
  try {
    final cols = await d.rawQuery('PRAGMA table_info(sales)');
    final names = cols.map((c) => '${c['name']}').toSet();
    if (names.isNotEmpty && !names.contains('rejected')) {
      await d.execute('ALTER TABLE sales ADD COLUMN rejected INTEGER NOT NULL DEFAULT 0');
    }
  } catch (e) {
    logIt('MartIQ ensure rejected column: $e');
  }
  // حركات قديمة من غير نوع: الموجب شراء والسالب مرتجع شراء (دي كانت المصادر الوحيدة)
  try {
    await d.execute("UPDATE stock_moves SET type = CASE WHEN qty > 0 THEN 'purchase' ELSE 'return_purchase' END WHERE type IS NULL OR type = ''");
  } catch (e) {
    logIt('MartIQ backfill move kind: $e');
  }
}

Future<void> ensureSyncColumns(Database d) async {
  for (final t in kSyncTables) {
    final cols = await d.rawQuery('PRAGMA table_info($t)');
    if (cols.isEmpty) continue; // الجدول مش موجود، مش هنعمله هنا
    final names = cols.map((c) => '${c['name']}').toSet();
    if (!names.contains('updated_at')) await d.execute('ALTER TABLE $t ADD COLUMN updated_at TEXT');
    if (!names.contains('sync_id')) await d.execute('ALTER TABLE $t ADD COLUMN sync_id TEXT');
    if (!names.contains('dirty')) await d.execute('ALTER TABLE $t ADD COLUMN dirty INTEGER NOT NULL DEFAULT 1');
    if (!names.contains('deleted')) await d.execute('ALTER TABLE $t ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0');
    if (!names.contains('remote_updated_at')) await d.execute('ALTER TABLE $t ADD COLUMN remote_updated_at TEXT');
    if (t == 'stock_moves' && !names.contains('kind')) await ensureStockTables(d);
    if ((t == 'sales' || t == 'stock_moves') && !names.contains('local_id')) await d.execute('ALTER TABLE $t ADD COLUMN local_id TEXT');
    if (t == 'sales' && !names.contains('order_no')) await d.execute('ALTER TABLE sales ADD COLUMN order_no TEXT');
    if (t == 'stock_moves' && !names.contains('type')) await d.execute("ALTER TABLE stock_moves ADD COLUMN type TEXT");
    // الكمية النهائية في حركة الجرد (السيرفر بيظبط عليها)
    if (t == 'stock_moves' && !names.contains('target_qty')) await d.execute('ALTER TABLE stock_moves ADD COLUMN target_qty REAL');
    // صفوف جاية من استرجاع نسخة احتياطية: الكمية متحسوبة أصلاً على السيرفر
    if (t == 'stock_moves' && !names.contains('restored')) await d.execute('ALTER TABLE stock_moves ADD COLUMN restored INTEGER NOT NULL DEFAULT 0');
    if (t == 'expenses' && !names.contains('due_date')) await d.execute("ALTER TABLE expenses ADD COLUMN due_date TEXT");
    if ((t == 'expenses' || t == 'customers' || t == 'suppliers') && !names.contains('paid')) await d.execute('ALTER TABLE $t ADD COLUMN paid INTEGER NOT NULL DEFAULT 0');
    // مردود اتسجل قبل بداية المخزون على السيرفر: بيتحسب في الأرباح بس من غير حركة مخزون
    if (t == 'returns' && !names.contains('stock_applied')) await d.execute('ALTER TABLE returns ADD COLUMN stock_applied INTEGER NOT NULL DEFAULT 1');
  }
  await d.execute('CREATE TABLE IF NOT EXISTS notif_cache(id TEXT PRIMARY KEY, title TEXT, body TEXT, created_at TEXT, user_id TEXT)');
  await ensureReturnsTable(d);
  await ensurePartyTables(d);
  await ensureSourceTable(d);
  await ensureBarcodeTable(d);
}

/// جدول الباركودات: باركود ← كود الصنف. الباركود اسم بديل للبحث، والكود الرباعي هو المفتاح.
Future<void> ensureBarcodeTable(Database d) async {
  await d.execute('CREATE TABLE IF NOT EXISTS product_barcodes(barcode TEXT PRIMARY KEY, product_code TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT, local_id INTEGER, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0)');
  final bcols = await d.rawQuery('PRAGMA table_info(product_barcodes)');
  final bnames = bcols.map((c) => '${c['name']}').toSet();
  if (!bnames.contains('local_id')) await d.execute('ALTER TABLE product_barcodes ADD COLUMN local_id INTEGER');
  if (!bnames.contains('dirty')) await d.execute('ALTER TABLE product_barcodes ADD COLUMN dirty INTEGER NOT NULL DEFAULT 1');
  if (!bnames.contains('deleted')) await d.execute('ALTER TABLE product_barcodes ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0');
  await d.execute('CREATE INDEX IF NOT EXISTS idx_barcode_product ON product_barcodes(product_code)');
}

/// عمود تاريخ الاستحقاق في المصروفات: كان ناقص من الجدول المحلي والسحب بيحاول يكتبه،
/// فكان كل صف مصروف بيفشل. الترحيل بيضيفه مرة واحدة على الأجهزة الموجودة.
Future<void> ensureExpensesDueDate(Database d) async {
  try {
    final cols = await d.rawQuery('PRAGMA table_info(expenses)');
    final names = cols.map((c) => '${c['name']}').toSet();
    if (names.isNotEmpty && !names.contains('due_date')) {
      await d.execute('ALTER TABLE expenses ADD COLUMN due_date TEXT');
    }
  } catch (e) {
    logIt('MartIQ expenses due_date: $e');
  }
}

/// جدول «مصدري»: كود المصدر ومقابله اسم الصنف. بيتعبى يدوي، والبحث فيه واحد
/// للمكتوب يدوي وللسكان لما يتفعل.
Future<void> ensureSourceTable(Database d) async {
  await d.execute('CREATE TABLE IF NOT EXISTS source_products(source_code TEXT PRIMARY KEY, product_name TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT, local_id INTEGER, dirty INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0)');
  final scols = await d.rawQuery('PRAGMA table_info(source_products)');
  final snames = scols.map((c) => '${c['name']}').toSet();
  if (!snames.contains('local_id')) await d.execute('ALTER TABLE source_products ADD COLUMN local_id INTEGER');
  if (!snames.contains('dirty')) await d.execute('ALTER TABLE source_products ADD COLUMN dirty INTEGER NOT NULL DEFAULT 1');
  if (!snames.contains('deleted')) await d.execute('ALTER TABLE source_products ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0');
  await d.execute('CREATE INDEX IF NOT EXISTS idx_source_code ON source_products(source_code)');
}

/// مردود مشتريات: الكمية تنقص بقيمة متوسط التكلفة الحالي، والمتوسط يفضل زي ما هو.
/// مرتجع مشتريات: الكمية تنقص من المخزون، ولو اتحدد مورد بيتخصم المبلغ من رصيده.
Future<Map<String, Object?>> purchaseReturnRows(Database db, {required String code, required double qty, String? reason, String? at, int? supplierId}) async {
  final sku = code.trim();
  if (sku.isEmpty) throw Exception('اكتب كود المنتج');
  if (!qty.isFinite || qty <= 0) throw Exception('يجب أن تكون الكمية أكبر من صفر');
  final now = utcIso(DateTime.now());
  final when = (at != null && at.trim().isNotEmpty) ? at.trim() : now;
  late Map<String, Object?> out;
  await db.transaction((txn) async {
    final rows = await txn.query('products', where: 'code = ?', whereArgs: [sku], limit: 1);
    if (rows.isEmpty) throw Exception('هذا الكود غير موجود في المخزون');
    final p = rows.first;
    final available = numOf(p['quantity']);
    final avg = numOf(p['avg_cost']);
    if (qty > available) throw Exception('الكمية المتاحة $available فقط، ولا يمكن إرجاع $qty');
    final remaining = available - qty;
    final amount = qty * avg;
    await txn.update('products', {'quantity': remaining, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [sku]);
    await txn.insert('stock_moves', {'code': sku, 'qty': -qty, 'unit_cost': avg, 'total_cost': -amount, 'type': 'return_purchase', 'created_at': now, 'sync_id': newUuid(), 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1});
    await txn.insert('returns', {'code': sku, 'product_name': '${p['name']}', 'kind': 'purchase', 'qty': qty, 'unit_price': avg, 'unit_cost': avg, 'amount': amount, 'profit_delta': 0.0, 'reason': reason?.trim(), 'created_at': when, 'updated_at': now, 'sync_id': newUuid(), 'dirty': 1});
    var supplierLeft = 0.0;
    if (supplierId != null) {
      final sup = await txn.query('suppliers', where: 'id = ?', whereArgs: [supplierId], limit: 1);
      if (sup.isNotEmpty) {
        final before = numOf(sup.first['amount']);
        supplierLeft = before - amount;
        if (supplierLeft < 0) supplierLeft = 0;
        await txn.update('suppliers', {'amount': round2(supplierLeft), 'paid': supplierLeft <= 0 ? 1 : 0, 'dirty': 1, 'updated_at': now}, where: 'id = ?', whereArgs: [supplierId]);
      }
    }
    out = {'code': sku, 'name': '${p['name']}', 'qty': qty, 'amount': amount, 'remaining': remaining, 'avg_cost': avg, 'supplier_left': supplierLeft};
  });
  return out;
}

/// مرتجع مبيعات: الكمية ترجع للمخزون بمتوسط التكلفة الحالي، والإيراد والربح بيتعكسوا في جدول returns.
Future<Map<String, Object?>> saleReturnRows(Database db, {required String code, required double qty, double? unitPrice, String? reason, String? at}) async {
  final sku = code.trim();
  if (sku.isEmpty) throw Exception('اكتب كود المنتج');
  if (!qty.isFinite || qty <= 0) throw Exception('يجب أن تكون الكمية أكبر من صفر');
  final now = utcIso(DateTime.now());
  final when = (at != null && at.trim().isNotEmpty) ? at.trim() : now;
  late Map<String, Object?> out;
  await db.transaction((txn) async {
    final rows = await txn.query('products', where: 'code = ?', whereArgs: [sku], limit: 1);
    if (rows.isEmpty) throw Exception('هذا الكود غير موجود في المخزون');
    final p = rows.first;
    final available = numOf(p['quantity']);
    final avg = numOf(p['avg_cost']);
    final listPrice = numOf(p['sale_price']);
    final price = unitPrice ?? listPrice;
    if (!price.isFinite || price < 0) throw Exception('سعر البيع غير صحيح');
    // سقف الإرجاع: ممنوع يتعدى سعر بيع الصنف (حتى لو دخل من مسار تاني)
    if (price > listPrice + 0.0000001) throw Exception('سعر الإرجاع لا يمكن أن يتجاوز سعر البيع.');
    final newQty = available + qty;
    final amount = qty * price;
    final profitDelta = -(qty * (price - avg));
    await txn.update('products', {'quantity': newQty, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [sku]);
    await txn.insert('stock_moves', {'code': sku, 'qty': qty, 'unit_cost': avg, 'total_cost': round2(qty * avg), 'type': 'return_sale', 'created_at': now, 'sync_id': newUuid(), 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1});
    await txn.insert('returns', {'code': sku, 'product_name': '${p['name']}', 'kind': 'sale', 'qty': qty, 'unit_price': price, 'unit_cost': avg, 'amount': amount, 'profit_delta': profitDelta, 'reason': reason?.trim(), 'created_at': when, 'updated_at': now, 'sync_id': newUuid(), 'dirty': 1});
    out = {'code': sku, 'name': '${p['name']}', 'qty': qty, 'amount': amount, 'profit_delta': profitDelta, 'remaining': newQty};
  });
  return out;
}

/// بتدي sync_id لكل صف لسه من غير واحد، بمفتاح الجدول الصح
Future<void> backfillSyncIds(Database db) async {
  for (final t in kSyncTables) {
    final key = kSyncKeyColumn[t] ?? 'id';
    final rows = await db.query(t, columns: [key], where: 'sync_id IS NULL');
    for (final r in rows) {
      await db.update(t, {'sync_id': newUuid()}, where: 'sync_id IS NULL AND $key = ?', whereArgs: [r[key]]);
    }
  }
}

final RegExp kEmailPattern = RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$');

/// إيميل كامل وسليم: مفيش مسافات ولا نقط متكررة ولا آخر جزء ناقص.
bool isValidEmail(String value) {
  final s = value.trim();
  if (s.isEmpty || s.length > 254 || s.contains(' ') || s.contains('..')) return false;
  if (s.startsWith('.') || s.contains('@.')) return false;
  return kEmailPattern.hasMatch(s);
}

class WrongPasswordException implements Exception { const WrongPasswordException(); }

/// تنبيهات المخزون القليل — محلية بالكامل، من غير أي اتصال بالسيرفر.
class LocalAlerts {
  LocalAlerts._();
  static final instance = LocalAlerts._();
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static const _itemsKey = 'low_stock_items';
  static const _armedKey = 'low_stock_armed';
  static const lowLimit = 5.0;

  Future<List<Map<String, dynamic>>> items() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(accountScopedKey(_itemsKey));
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> unreadCount() async => (await items()).where((e) => e['read'] != true).length;

  /// مسح كل إشعارات الجهاز للحساب الحالي.
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(accountScopedKey(_itemsKey));
    revision.value++;
  }

  Future<void> markAllRead() async {
    final list = await items();
    if (list.isEmpty) return;
    var touched = false;
    for (final e in list) {
      if (e['read'] != true) { e['read'] = true; touched = true; }
    }
    if (!touched) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(accountScopedKey(_itemsKey), jsonEncode(list));
    revision.value++;
  }

  /// بتتنادى بعد أي عملية بتغير المخزون. بتنبه مرة واحدة بس كل ما صنف ينزل تحت ٥.
  Future<void> checkStock() async {
    final key = AccountStore.instance.sessionKey.trim().toLowerCase();
    if (key.isEmpty || ShopDb.instance.ownerKey != key) return; // مفيش قراءة قبل ما الحساب يتحدد
    List<Map<String, Object?>> products;
    try {
      products = await ShopDb.instance.products();
    } catch (_) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> armed = {};
    try {
      final raw = prefs.getString(accountScopedKey(_armedKey));
      if (raw != null && raw.isNotEmpty) {
        final m = jsonDecode(raw);
        if (m is Map) armed = Map<String, dynamic>.from(m);
      }
    } catch (_) {}
    final list = await items();
    var changed = false;
    for (final pr in products) {
      final code = '${pr['code']}';
      final qty = numOf(pr['quantity']);
      final low = qty < lowLimit;
      if (low && armed[code] != true) {
        armed[code] = true;
        list.insert(0, {
          'id': 'low-$code-${DateTime.now().millisecondsSinceEpoch}',
          'code': code,
          'name': '${pr['name']}',
          'qty': qty,
          'at': utcIso(DateTime.now()),
          'read': false,
        });
        changed = true;
      } else if (!low && armed[code] == true) {
        armed.remove(code); // رجع فوق ٥: بنسلح التنبيه تاني للمرة الجاية
        changed = true;
      }
    }
    await prefs.setString(accountScopedKey(_armedKey), jsonEncode(armed));
    if (!changed) return;
    final trimmed = list.take(60).toList();
    await prefs.setString(accountScopedKey(_itemsKey), jsonEncode(trimmed));
    revision.value++;
  }
}

/// ---- تشفير ملف البيانات المحلي ----
/// المفتاح عشوائي ٣٢ بايت، بيتحفظ في المخزن المشفر (Keystore) ومعاه نسخة
/// احتياطية في مجلد التطبيق الخاص. مش مشتق من رمز القفل: لو الرمز اتنسي
/// واستُعيد الحساب، البيانات تفضل مقروءة. القفل بيمنع الواجهة، والتشفير
/// بيمنع قراءة الملف من بره التطبيق.
const String kDbKeyName = 'db_key';
const String _kPlainSqliteHeader = 'SQLite format 3\u0000';

/// التست بيشتغل على قاعدة عادية (ffi): مفيش Keystore ولا مكتبة تشفير.
final bool kPlainDbForTests = _detectFlutterTest();
bool _detectFlutterTest() {
  try {
    return Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

String _dbKeyNameFor(String accountKey) {
  final k = accountKey.trim().toLowerCase();
  if (k.isEmpty) return kDbKeyName;
  return '${kDbKeyName}_${sha256.convert(utf8.encode(k)).toString().substring(0, 10)}';
}

/// مفتاح تشفير ملف الحساب. الترتيب: المخزن المشفر، وبعده النسخة الاحتياطية
/// على الجهاز، وبعدهم مفتاح جديد بيتحفظ في الاتنين. عمرنا ما بنولّد مفتاح
/// جديد وملف البيانات موجود ومشفر بمفتاح تاني.
Future<String> dbKeyFor(String accountKey) async {
  final name = _dbKeyNameFor(accountKey);
  var backupPath = '';
  try {
    final dir = await getApplicationDocumentsDirectory();
    backupPath = p.join(dir.path, '$name.key');
  } catch (e) {
    logIt('MartIQ db key dir: $e');
  }
  try {
    final saved = (await lockStore.readAll())[name] ?? '';
    if (saved.trim().isNotEmpty) return saved.trim();
  } catch (e) {
    logIt('MartIQ db key read: $e');
  }
  if (backupPath.isNotEmpty) {
    try {
      final f = File(backupPath);
      if (await f.exists()) {
        final saved = (await f.readAsString()).trim();
        if (saved.isNotEmpty) {
          try {
            await lockStore.write(name, saved);
          } catch (_) {}
          return saved;
        }
      }
    } catch (e) {
      logIt('MartIQ db key backup read: $e');
    }
  }
  final r = Random.secure();
  final key = base64UrlEncode(List<int>.generate(32, (_) => r.nextInt(256)));
  try {
    await lockStore.write(name, key);
  } catch (e) {
    logIt('MartIQ db key write: $e');
  }
  if (backupPath.isNotEmpty) {
    try {
      await File(backupPath).writeAsString(key, flush: true);
    } catch (e) {
      logIt('MartIQ db key backup write: $e');
    }
  }
  return key;
}

/// ملف SQLite عادي (مش مشفر)؟ أول ١٦ بايت هي اللي بتحكم.
Future<bool> _isPlainDbFile(File f) async {
  try {
    final raf = await f.open();
    try {
      final head = await raf.read(_kPlainSqliteHeader.length);
      if (head.length < _kPlainSqliteHeader.length) return false;
      return utf8.decode(head, allowMalformed: true) == _kPlainSqliteHeader;
    } finally {
      await raf.close();
    }
  } catch (_) {
    return false;
  }
}

/// ترقية الملف القديم (غير المشفر): تصدير كامل جوه ملف مشفر جديد، والتأكد إن
/// عدد صفوف كل جدول زي ما هو، وبعد كده بس بنستبدل الملف الأصلي. أي فشل
/// بيسيب الملف القديم زي ما هو والتطبيق بيفتحه عادي ويحاول تاني بعدين.
Future<void> encryptDbIfPlain(String path, String key) async {
  final bak = File('$path.plain.bak');
  try {
    final f0 = File(path);
    // قفل أمان: لو الملف اختفى والنسخة القديمة موجودة (توقفنا في نص الاستبدال) نرجّعها
    if (!await f0.exists() && await bak.exists()) {
      await bak.rename(path);
      logIt('MartIQ db encrypt: restored the previous file');
    }
    final f = File(path);
    if (!await f.exists()) return;
    if (!await _isPlainDbFile(f)) return;
    final encPath = '$path.enc';
    final encFile = File(encPath);
    if (await encFile.exists()) await encFile.delete();
    final counts = <String, int>{};
    var userVersion = 0;
    final plain = await sqlc.openDatabase(path);
    try {
      try {
        final uv = await plain.rawQuery('PRAGMA user_version');
        userVersion = ((uv.first.values.first as num?) ?? 0).toInt();
      } catch (_) {}
      for (final t in const ['products', 'sales', 'stock_moves', 'expenses', 'customers', 'suppliers', 'returns', 'source_products', 'product_barcodes', 'notes', 'meta']) {
        try {
          final r = await plain.rawQuery('SELECT COUNT(*) AS c FROM $t');
          counts[t] = (r.first['c'] as num).toInt();
        } catch (_) {}
      }
      final escPath = encPath.replaceAll("'", "''");
      final escKey = key.replaceAll("'", "''");
      await plain.execute("ATTACH DATABASE '$escPath' AS enc KEY '$escKey'");
      try {
        await plain.rawQuery("SELECT sqlcipher_export('enc')");
      } finally {
        await plain.execute('DETACH DATABASE enc');
      }
    } finally {
      await plain.close();
    }
    var ok = true;
    final check = await sqlc.openDatabase(encPath, password: key);
    try {
      // رقم إصدار المخطط لازم يفضل زي ما هو، وإلا الترقيات هتشتغل تاني من الصفر
      await check.execute('PRAGMA user_version = $userVersion');
      for (final e in counts.entries) {
        final r = await check.rawQuery('SELECT COUNT(*) AS c FROM ${e.key}');
        if ((r.first['c'] as num).toInt() != e.value) {
          ok = false;
          break;
        }
      }
      final uv2 = await check.rawQuery('PRAGMA user_version');
      if (((uv2.first.values.first as num?) ?? 0).toInt() != userVersion) ok = false;
    } finally {
      await check.close();
    }
    if (!ok) {
      try {
        await encFile.delete();
      } catch (_) {}
      logIt('MartIQ db encrypt: verification failed, keeping the old file');
      return;
    }
    // الاستبدال بخطوتين: الأصل يتحول نسخة احتياطية، والمشفر ياخد مكانه
    try {
      if (await bak.exists()) await bak.delete();
    } catch (_) {}
    await f.rename(bak.path);
    try {
      await encFile.rename(path);
    } catch (e) {
      try {
        await bak.rename(path);
      } catch (_) {}
      rethrow;
    }
    try {
      await bak.delete();
    } catch (_) {}
    logIt('MartIQ db encrypted (${counts.length} tables, version $userVersion)');
  } catch (e) {
    logIt('MartIQ db encrypt: $e');
  }
}

class ShopDb {
  /// الحساب الموقوف يقرا بس — أي كتابة بتترفض من هنا.
  void _ensureWritable() {
    if (AccountStore.instance.isFrozen) {
      throw Exception('الحساب موقوف. يمكنك عرض بياناتك، لكن لا يمكنك التعديل حتى يرفع الإيقاف.');
    }
    // الصلاحية منتهية: مفيش أي كتابة على الجهاز لحد ما يتفعّل كود جديد
    if (AccountStore.instance.inviteBlocked && !inviteGateBypassForTests && !AccountStore.instance.adminVisible) {
      throw Exception('فعّل حسابك للمتابعة. بياناتك محفوظة كما هي.');
    }
  }


  ShopDb._();
  static final instance = ShopDb._();
  Database? _db;
  Database get db => _db!;
  String _accountKey = '';

  /// اسم ملف مستقل لكل حساب. من غير حساب = الملف القديم زي ما هو.
  static String fileNameFor(String accountKey) {
    final k = accountKey.trim().toLowerCase();
    // من غير حساب: ملف ضيف منفصل — عمرنا ما بنفتح ملف البيانات القديم كقاعدة شغالة
    if (k.isEmpty) return 'martiq_guest.db';
    return 'martiq_${sha256.convert(utf8.encode(k)).toString().substring(0, 16)}.db';
  }

  Future<Database> _openDb(String path) async {
    // التست: قاعدة عادية على ffi
    if (kPlainDbForTests) {
      return openDatabase(path, version: 13, onCreate: (d, v) => createMartiqSchema(d), onUpgrade: _upgradeDb);
    }
    final key = await dbKeyFor(_accountKey);
    await encryptDbIfPlain(path, key);
    // التشفير فشل لأي سبب: منقفلش التطبيق على صاحبه — بنفتح الملف زي ما هو ونحاول تاني بعدين
    if (await _isPlainDbFile(File(path))) {
      logIt('MartIQ db: file is still plain, opening it unencrypted');
      return openDatabase(path, version: 13, onCreate: (d, v) => createMartiqSchema(d), onUpgrade: _upgradeDb);
    }
    return sqlc.openDatabase(path, password: key, version: 13, onCreate: (d, v) => createMartiqSchema(d), onUpgrade: _upgradeDb);
  }

  Future<void> _upgradeDb(Database d, int old, int current) async {
      if (old < 2) {
        await d.execute('CREATE TABLE IF NOT EXISTS expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount REAL NOT NULL, created_at TEXT NOT NULL)');
      }
      await ensureSyncColumns(d);
      if (old < 8) await ensureBarcodeTable(d);
      if (old < 9) await ensureExpensesDueDate(d);
      if (old < 10) await ensureNotesTable(d);
      if (old < 11) await fixLegacyReturnProfit(d);
      if (old < 12) {
        // إصلاح خطأ تطبيق الصفوف (id السيرفر كان بيتكتب في العمود المحلي):
        // أي صفوف ضاعت قبل كده لازم تتنزّل تاني، فبنصفّر مؤشرات السحب مرة واحدة.
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(accountScopedKey('delta_cursors'));
          await prefs.remove(accountScopedKey('delta_initialized'));
          await prefs.remove(accountScopedKey('last_pull'));
        } catch (_) {}
      }
      if (old < 13) {
        // الملاحظات كانت بتفشل في التطبيق (محتواها jsonb مش نص)، فمحليًا محتواها فاضي.
        // سحب كامل مرة واحدة بيعيد كتابة المحتوى الصح من السيرفر.
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(accountScopedKey('delta_cursors'));
          await prefs.remove(accountScopedKey('delta_initialized'));
        } catch (_) {}
      }
  }

  /// نفس صيغة accountScopedKey بس بالمفتاح اللي معانا مش من الجلسة.
  String _prefKey(String base) {
    final k = _accountKey.trim().toLowerCase();
    if (k.isEmpty) return base;
    return '${base}_${sha256.convert(utf8.encode(k)).toString().substring(0, 10)}';
  }

  /// بصمة صاحب الملف جوه القاعدة نفسها — أي إسناد غلط بيتكشف قبل ما نعرض بيانات.
  Future<String?> _readOwner() async {
    try {
      await _db!.execute('CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT)');
      final rows = await _db!.query('meta', where: 'key = ?', whereArgs: ['owner'], limit: 1);
      return rows.isEmpty ? null : '${rows.first['value']}';
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeOwner(String email) async {
    try {
      await _db!.execute('CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT)');
      await _db!.insert('meta', {'key': 'owner', 'value': email}, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      logIt('MartIQ db owner write: $e');
    }
  }

  Future<void> init({String accountKey = '', bool allowMigrate = false}) async {
    final dir = await getApplicationDocumentsDirectory();
    final key = accountKey.trim().toLowerCase();
    final target = p.join(dir.path, fileNameFor(accountKey));
    final legacy = p.join(dir.path, 'martiq.db');
    // الترحيل مرة واحدة بس، ووقت فتح التطبيق بحساب محفوظ — مش بعد أي دخول
    if (allowMigrate && key.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getBool('db_migrated_v1') != true) {
          if (!File(target).existsSync() && File(legacy).existsSync()) {
            // الترحيل بس لو الملف القديم ملوش صاحب تاني
            String? legacyOwner;
            try {
              final ldb = await openDatabase(legacy, readOnly: true);
              try {
                final rows = await ldb.query('meta', where: 'key = ?', whereArgs: ['owner'], limit: 1);
                if (rows.isNotEmpty) legacyOwner = '${rows.first['value']}';
              } catch (_) {}
              await ldb.close();
            } catch (e) {
              logIt('MartIQ legacy owner read: $e');
            }
            if (legacyOwner == null || legacyOwner == key) {
              await File(legacy).rename(target);
              logIt('MartIQ db moved to per-account file');
            } else {
              logIt('MartIQ legacy file belongs to another account, not migrating');
            }
          }
          await prefs.setBool('db_migrated_v1', true);
        }
      } catch (e) {
        logIt('MartIQ db migrate: $e');
      }
    }
    _accountKey = key;
    var fresh = !File(target).existsSync();
    _db = await _openDb(target);
    if (key.isNotEmpty) {
      final owner = await _readOwner();
      if (owner == null && !await _hasRows()) {
        // ملف فاضي: ناخده ونسجل صاحبه
        await _writeOwner(key);
      } else if (owner == null || owner != key) {
        // الملف ده مش بتاع الحساب اللي داخل — بنبعده على جنب ونفتح ملف الحساب فاضي
        logIt('MartIQ db owner mismatch, parking the foreign file');
        try {
          await _db!.close();
        } catch (_) {}
        try {
          final parked = p.join(dir.path, '${fileNameFor(accountKey).replaceFirst('.db', '')}.other.db');
          final f = File(target);
          if (await f.exists()) {
            final old = File(parked);
            if (await old.exists()) await old.delete();
            await f.rename(parked);
          }
        } catch (e) {
          logIt('MartIQ db park: $e');
        }
        _db = await _openDb(target);
        await _writeOwner(key);
        fresh = true;
      }
    }
    if (fresh) {
      // ملف جديد فاضي: لازم سحب كامل من السحابة، فبنمسح علامة آخر سحب
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefKey('last_pull'));
      } catch (e) {
        logIt('MartIQ reset last_pull: $e');
      }
    }
    // إصلاح ذاتي في كل فتح: لو أي عمود ناقص لأي سبب، يتضاف من غير ما نلمس البيانات
    try {
      await ensureSyncColumns(_db!);
    } catch (e) {
      logIt('MartIQ ensureSyncColumns: $e');
    }
    // أي عملية بيع من غير رقم أوردر بتاخد رقم قبل ما الشاشات تقرأ
    await ensureOrderNumbers(_db!);
  }

  /// صاحب الملف المفتوح الآن (فاضي = ملف الضيف).
  String get ownerKey => _accountKey;

  /// المسار الوحيد اللي بيبدل ملف البيانات: ملف المستخدم اللي داخل، أو ملف الضيف لو مفيش حد.
  Future<void> ensureFor(String accountKey, {bool allowMigrate = false}) async {
    final key = accountKey.trim().toLowerCase();
    if (_db != null && _accountKey == key && !allowMigrate) return;
    // ممنوع نقفل الملف وفي مزامنة شغالة عليه: نوقفها بهدوء ونستناها تسيبه
    await SyncService.stopForDbSwitch();
    try {
      await _db?.close();
    } catch (e) {
      logIt('MartIQ db close: $e');
    }
    _db = null;
    _accountKey = '';
    await init(accountKey: key, allowMigrate: allowMigrate);
  }

  Future<bool> _hasRows() async {
    var total = 0;
    for (final t in kSyncTables) {
      try {
        final c = await _db!.rawQuery('SELECT COUNT(*) AS c FROM $t');
        total += ((c.first['c'] as num?) ?? 0).toInt();
      } catch (_) {}
      if (total > 0) return true;
    }
    return total > 0;
  }

  /// مسح ملف الحساب من الجهاز — بعد حذف الحساب مفيش أي بيانات تفضل.
  Future<void> destroyLocal() async {
    final dir = await getApplicationDocumentsDirectory();
    final target = p.join(dir.path, fileNameFor(_accountKey));
    // نفس القاعدة: مفيش قفل للملف وفي مزامنة شغالة
    await SyncService.stopForDbSwitch();
    try { await _db?.close(); } catch (e) { logIt('MartIQ db close: $e'); }
    _db = null;
    try {
      final f = File(target);
      if (await f.exists()) await f.delete();
    } catch (e) {
      logIt('MartIQ db delete: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('db_migrated_v1');
    } catch (_) {}
  }

  /// إعادة الفتح على حساب تاني: نفس المسار الوحيد.
  Future<void> reopenFor(String accountKey) => ensureFor(accountKey);

  Future<void> upsertStock({required String code, required String name, required double qty, required double purchaseCost, required double salePrice}) async {
    _ensureWritable();
    ensureNotFrozen();
    final sku = code.trim();
    if (sku.isEmpty || name.trim().isEmpty || !qty.isFinite || !purchaseCost.isFinite || !salePrice.isFinite || qty <= 0 || purchaseCost < 0 || salePrice < 0) throw Exception('راجع الكود والاسم والكمية والأسعار');
    final now = utcIso(DateTime.now());
    await db.transaction((txn) async {
      final rows = await txn.query('products', where: 'code = ?', whereArgs: [sku]);
      if (rows.isEmpty) {
        // صنف جديد لازم يكون له سعر بيع أكبر من صفر
        if (salePrice <= 0) throw Exception('سعر البيع لازم يكون أكبر من صفر');
        await txn.insert('products', {'code': sku, 'name': name.trim(), 'quantity': qty, 'avg_cost': purchaseCost, 'sale_price': salePrice, 'created_at': now, 'updated_at': now, 'sync_id': newUuid(), 'dirty': 1});
      } else {
        final old = rows.first;
        final oldQty = numOf(old['quantity']);
        final oldCost = numOf(old['avg_cost']);
        final totalQty = oldQty + qty;
        final avg = totalQty == 0 ? 0 : ((oldQty * oldCost) + (qty * purchaseCost)) / totalQty;
        await txn.update('products', {'name': name.trim(), 'quantity': totalQty, 'avg_cost': avg, 'sale_price': salePrice, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [sku]);
      }
      await txn.insert('stock_moves', {'code': sku, 'qty': qty, 'unit_cost': purchaseCost, 'total_cost': round2(qty * purchaseCost), 'type': 'purchase', 'created_at': now, 'sync_id': newUuid(), 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1});
    });
    bumpDataRevision();
    await LocalAlerts.instance.checkStock();
  }

  Future<List<Map<String, Object?>>> products() => db.query('products', where: 'deleted = 0', orderBy: 'CAST(code AS INTEGER) ASC, code ASC');

  /// تعديل بيانات منتج موجود من غير ما يلمس حركاته القديمة.
  Future<void> updateProduct({required String code, required String name, required double qty, required double avgCost, required double salePrice}) async {
    _ensureWritable();
    ensureNotFrozen();
    if (name.trim().isEmpty || !qty.isFinite || qty < 0 || !avgCost.isFinite || avgCost < 0 || !salePrice.isFinite || salePrice < 0) throw Exception('راجع الاسم والكمية والأسعار');
    final now = utcIso(DateTime.now());
    await db.transaction((txn) async {
      final old = await txn.query('products', where: 'code = ?', whereArgs: [code], limit: 1);
      final oldQty = old.isEmpty ? qty : numOf(old.first['quantity']);
      final diff = qty - oldQty;
      await txn.update('products', {'name': name.trim(), 'quantity': qty, 'avg_cost': avgCost, 'sale_price': salePrice, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [code]);
      // جرد من الشاشة: الفرق بيتبعت حركة «adjust» عشان السيرفر يعرف يظبط الكمية
      if (diff != 0) {
        // qty = الفرق زي ما كان، وtarget_qty = الكمية النهائية اللي المستخدم كتبها.
        // السيرفر بيظبط على target_qty لو موجود، وإلا بيرجع للفرق (النسخ القديمة).
        await txn.insert('stock_moves', {'code': code.trim(), 'qty': diff, 'target_qty': qty, 'unit_cost': avgCost, 'total_cost': round2(diff * avgCost), 'type': 'adjust', 'created_at': now, 'sync_id': newUuid(), 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1});
      }
    });
    bumpDataRevision();
  }

  /// حذف ناعم للمنتج — بيتشال من الشاشة وبيتبعت للسحابة كصف محذوف.
  Future<void> deleteProduct(String code) async {
    _ensureWritable();
    ensureNotFrozen();
    await db.update('products', {'deleted': 1, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'code = ?', whereArgs: [code.trim()]);
    bumpDataRevision();
  }
  Future<Map<String, Object?>?> productByCode(String code) async {
    final rows = await db.query('products', where: 'code = ? AND deleted = 0', whereArgs: [code.trim()], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }
  Future<List<Map<String, Object?>>> sales({int days = 0}) async {
    if (days <= 0) return db.query('sales', orderBy: 'created_at DESC');
    final since = DateTime.now().subtract(Duration(days: days)).toIso8601String();
    return db.query('sales', where: 'created_at >= ? AND deleted = 0', whereArgs: [since], orderBy: 'created_at DESC');
  }

  /// رقم الأوردر: خمس خانات (OR-10000 وأعلى)، بيتولد على الجهاز من عداد في meta.
  Future<String> _nextOrderNo(Transaction txn) => allocateOrderNo(txn);

  /// حذف عملية بيع: الصف بيتشال (soft delete) والكمية بترجع للمخزون في نفس العملية.
  Future<void> deleteSale(int id) async {
    _ensureWritable();
    ensureNotFrozen();
    final now = utcIso(DateTime.now());
    await db.transaction((txn) async {
      final rows = await txn.query('sales', where: 'id = ? AND deleted = 0', whereArgs: [id]);
      if (rows.isEmpty) return;
      final sale = rows.first;
      final code = '${sale['code']}';
      final qty = numOf(sale['qty']);
      // نفس قاعدة السيرفر: البيعة تتشال لو المبيعات الباقية لنفس الكود لسه مغطية الكمية المرتجعة
      final soldRow = await txn.rawQuery('SELECT COALESCE(SUM(qty),0) AS q FROM sales WHERE deleted = 0 AND code = ?', [code]);
      final retRow = await txn.rawQuery("SELECT COALESCE(SUM(qty),0) AS q FROM returns WHERE deleted = 0 AND kind = 'sale' AND code = ?", [code]);
      final remaining = numOf(soldRow.first['q']) - qty;
      final returned = numOf(retRow.first['q']);
      if (returned > 0 && remaining < returned) {
        throw Exception('لا يمكن حذف عملية بيع لها مرتجع، احذف المرتجع قبل ذلك');
      }
      await txn.update('sales', {'deleted': 1, 'dirty': 1, 'updated_at': now}, where: 'id = ?', whereArgs: [id]);
      final prows = await txn.query('products', where: 'code = ?', whereArgs: [code]);
      if (prows.isNotEmpty) {
        final have = numOf(prows.first['quantity']);
        await txn.update('products', {'quantity': have + qty, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [code]);
      }
    });
    bumpDataRevision();
  }

  /// حذف مردود: حذف ناعم، والكمية بترجع للمخزون عكس اللي تم إنشاء وقت تسجيله.
  Future<void> deleteReturn(int id) async {
    _ensureWritable();
    ensureNotFrozen();
    final now = utcIso(DateTime.now());
    await db.transaction((txn) async {
      final rows = await txn.query('returns', where: 'id = ? AND deleted = 0', whereArgs: [id]);
      if (rows.isEmpty) return;
      final r = rows.first;
      final code = '${r['code']}';
      final qty = numOf(r['qty']);
      // مردود مشتريات كان بينقص المخزون، ومردود مبيعات كان بيزيده — الحذف بيعكس الاتجاه
      final delta = '${r['kind']}' == 'purchase' ? qty : -qty;
      final prows = await txn.query('products', where: 'code = ?', whereArgs: [code]);
      if (prows.isNotEmpty) {
        final have = numOf(prows.first['quantity']);
        await txn.update('products', {'quantity': have + delta, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [code]);
      }
      await txn.update('returns', {'deleted': 1, 'dirty': 1, 'updated_at': now}, where: 'id = ?', whereArgs: [id]);
    });
    bumpDataRevision();
  }

  /// حذف مصروف: حذف ناعم عادي، من غير أي تأثير على المخزون.
  Future<void> deleteExpense(int id) async {
    _ensureWritable();
    ensureNotFrozen();
    await db.update('expenses', {'deleted': 1, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'id = ?', whereArgs: [id]);
  }

  /// أحدث عمليات البيع للسجل.
  /// بيسجل صف ات رفضه السيرفر عشان يفضل معروف وميتعادش.
  Future<void> recordReject({required String table, required Map<String, Object?> row, required String serverCode, required String message}) async {
    await db.insert('sync_rejects', {
      'sync_id': '${row['sync_id']}',
      'table_name': table,
      'code': '${row['code'] ?? ''}',
      'qty': numOf(row['qty']),
      'server_code': serverCode,
      'server_message': message,
      'created_at': utcIso(DateTime.now()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// إعادة صف محجوز في sync_rejects لطابور المزامنة تاني — بحالة نظيفة:
  /// مش محذوف ومش مرفوض، وجاهز للرفع من جديد.
  Future<int> retryQuarantined(String syncId) async {
    _ensureWritable();
    final rows = await db.query('sync_rejects', where: 'sync_id = ?', whereArgs: [syncId]);
    if (rows.isEmpty) return 0;
    final t = '${rows.first['table_name']}';
    await db.delete('sync_rejects', where: 'sync_id = ?', whereArgs: [syncId]);
    final values = <String, Object?>{'dirty': 1, 'deleted': 0};
    // «مرفوضة» موجودة في المبيعات بس، وأي صف اتحجز قبل كده بـMQS01 اتعلم إنه محذوف
    if (t == 'sales') values['rejected'] = 0;
    final n = await db.update(t, values, where: 'sync_id = ?', whereArgs: [syncId]);
    return n;
  }

  /// إعادة كل الصفوف المحجوزة مرة واحدة وبمعاملة واحدة: كل صف يرجّع للطابور
  /// (مش محذوف ومش مرفوض) وسطر الحجز يتشال — بدل ١٥٩ عملية منفصلة.
  Future<int> retryAllQuarantined() async {
    _ensureWritable();
    var n = 0;
    await db.transaction((txn) async {
      final rejects = await txn.query('sync_rejects');
      for (final r in rejects) {
        final t = '${r['table_name']}';
        final values = <String, Object?>{'dirty': 1, 'deleted': 0};
        if (t == 'sales') values['rejected'] = 0;
        n += await txn.update(t, values, where: 'sync_id = ?', whereArgs: ['${r['sync_id']}']);
      }
      await txn.delete('sync_rejects');
    });
    return n;
  }

  /// حذف صف محجوز من القائمة نهائيًا (المستخدم قرر يستغنى عنه).
  Future<void> dropQuarantined(String syncId) async {
    _ensureWritable();
    await db.delete('sync_rejects', where: 'sync_id = ?', whereArgs: [syncId]);
  }

  /// كل الصفوف المحجوزة — للعرض أو لإعادة المحاولة.
  Future<List<Map<String, Object?>>> quarantinedRows({int limit = 100}) =>
      db.query('sync_rejects', orderBy: 'created_at DESC', limit: limit);

  Future<List<Map<String, Object?>>> rejectedSales({int limit = 50}) =>
      db.query('sales', where: 'rejected = 1', orderBy: 'created_at DESC', limit: limit);

  /// حذف صف محجوز نهائيًا من القائمة (المستخدم قرر إنه مش هيتسجل).
  Future<void> deleteQuarantined(String syncId) async {
    _ensureWritable();
    await db.delete('sync_rejects', where: 'sync_id = ?', whereArgs: [syncId]);
  }

  /// بيمسح صف مرفوض بعد ما المستخدم يعيده.
  Future<void> dropRejectedSale(int id) async {
    _ensureWritable();
    await db.delete('sales', where: 'id = ? AND rejected = 1', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> salesLog({int limit = 500}) =>
      db.query('sales', where: 'deleted = 0 OR rejected = 1', orderBy: 'id DESC', limit: limit);

  /// «مصدري»: البحث بالكود — نفس الدالة للمكتوب يدوي وللسكان بعدين.
  Future<Map<String, Object?>?> findSourceProduct(String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    final rows = await db.query('source_products', where: 'source_code = ? AND deleted = 0', whereArgs: [c], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  /// كل أكواد «مصدري» — مفيش سقف. العرض في الشاشة بيتم على دفعات.
  Future<List<Map<String, Object?>>> sourceProducts() =>
      db.query('source_products', where: 'deleted = 0', orderBy: 'CAST(source_code AS INTEGER) ASC, source_code ASC');

  Future<void> saveSourceProduct(String code, String name) async {
    _ensureWritable();
    final c = code.trim(), n = name.trim();
    if (c.isEmpty || n.isEmpty) throw Exception('اكتب كود المصدر واسم الصنف');
    final now = utcIso(DateTime.now());
    final rows = await db.query('source_products', where: 'source_code = ?', whereArgs: [c], limit: 1);
    if (rows.isEmpty) {
      await db.insert('source_products', {'source_code': c, 'product_name': n, 'created_at': now, 'updated_at': now, 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1, 'deleted': 0});
    } else {
      // إعادة إضافة كود كان متشال: نفس الصف يرجع للحياة (deleted = 0) مش صف جديد
      await db.update('source_products', {'product_name': n, 'updated_at': now, 'dirty': 1, 'deleted': 0}, where: 'source_code = ?', whereArgs: [c]);
    }
    bumpDataRevision();
  }

  Future<void> deleteSourceProduct(String code) async {
    _ensureWritable();
    final c = code.trim();
    if (c.isEmpty) return;
    final now = utcIso(DateTime.now());
    await db.update('source_products', {'deleted': 1, 'dirty': 1, 'updated_at': now}, where: 'source_code = ?', whereArgs: [c]);
    bumpDataRevision();
  }

  /// الكود المولّد: ٤ أرقام، يبدأ من ١٠٠١، والجديد = أعلى كود موجود + ١.
  Future<String> nextSourceCode() async {
    var maxN = 1000;
    for (final row in await db.rawQuery('SELECT CAST(source_code AS INTEGER) AS n FROM source_products')) {
      final n = int.tryParse('${row['n']}');
      if (n != null && n > maxN) maxN = n;
    }
    for (final row in await db.rawQuery('SELECT CAST(code AS INTEGER) AS n FROM products')) {
      final n = int.tryParse('${row['n']}');
      if (n != null && n > maxN) maxN = n;
    }
    if (maxN >= 9999) throw Exception('انتهت الأكواد المتاحة (٩٩٩٩). احذف كودًا قديمًا ليُولَّد كود جديد');
    return (maxN + 1).toString().padLeft(4, '0');
  }

  /// مين حاجز الكود ده: المخزون ولا المترجم، واسم الصنف. null لو الكود فاضي.
  Future<Map<String, String>?> codeOwner(String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    final p = await db.query('products', columns: ['name'], where: 'code = ? AND deleted = 0', whereArgs: [c], limit: 1);
    if (p.isNotEmpty) return {'where': 'stock', 'name': '${p.first['name'] ?? ''}'};
    final s = await db.query('source_products', columns: ['product_name'], where: 'source_code = ? AND deleted = 0', whereArgs: [c], limit: 1);
    if (s.isNotEmpty) return {'where': 'source', 'name': '${s.first['product_name'] ?? ''}'};
    return null;
  }

  /// مزامنة «مصدري» في الخلفية: upsert على (user_id, source_code). القراءة على الدوام من المحلي.
  Future<void> syncSourceProducts(dynamic client, String userId) async {
    // الرفع والسحب منفصلين: فشل الرفع مايمنعش السحب، والعكس.
    Object? firstError;
    try {
      await _pushSourceProducts(client, userId);
    } catch (e) {
      logIt('MartIQ source_products push: $e');
      firstError ??= e;
    }
    try {
      await _pullSourceProducts(client, userId);
    } catch (e) {
      logIt('MartIQ source_products pull: $e');
      firstError ??= e;
    }
    // بره بيتسجل في نفس مسار أخطاء المزامنة، والإشعار بيطلع مرة واحدة.
    if (firstError != null) throw firstError;
  }

  Future<void> _pushSourceProducts(dynamic client, String userId) async {
    while (true) {
      final dirtyRows = await db.query('source_products', where: 'dirty = 1', limit: kCatalogBatch * kCatalogConcurrency);
      if (dirtyRows.isEmpty) break;
      final chunks = <List<Map<String, Object?>>>[];
      for (var i = 0; i < dirtyRows.length; i += kCatalogBatch) {
        chunks.add(dirtyRows.sublist(i, min(i + kCatalogBatch, dirtyRows.length)));
      }
      var failed = false;
      for (var i = 0; i < chunks.length; i += kCatalogConcurrency) {
        final group = chunks.sublist(i, min(i + kCatalogConcurrency, chunks.length));
        // upsert واحد لكل دفعة على (user_id, source_code)، والدفعات مع بعض في نفس الوقت
        final results = await Future.wait(group.map((rows) async {
          final payload = <Map<String, dynamic>>[
            for (final row in rows)
              <String, dynamic>{
                'user_id': userId,
                'source_code': '${row['source_code']}',
                'product_name': '${row['product_name']}',
                'local_id': row['local_id'] ?? DateTime.now().microsecondsSinceEpoch,
                'deleted': (row['deleted'] as int? ?? 0) == 1,
              },
          ];
          try {
            await client.from('source_products').upsert(payload, onConflict: 'user_id,source_code');
            return true;
          } catch (e) {
            logIt('MartIQ source_products batch failed: $e');
            if (SyncService.lastErrorDetail.isEmpty) await SyncService.rememberSyncError('source_products', e);
            return false;
          }
        }));
        for (var g = 0; g < group.length; g++) {
          if (!results[g]) {
            // الدفعة فشلت: صفوفها تفضل dirty وتتعاد في الدورة الجاية
            failed = true;
            continue;
          }
          final codes = group[g].map((r) => '${r['source_code']}').toList();
          final marks = List.filled(codes.length, '?').join(',');
          await db.rawUpdate('UPDATE source_products SET dirty = 0 WHERE source_code IN ($marks)', codes);
        }
        if (failed) break;
      }
      if (failed) break;
      if (dirtyRows.length < kCatalogBatch * kCatalogConcurrency) break;
    }
  }

  /// سحب «مصدري» بصفحات زي باقي الجداول: من غير range السيرفر بيقطع عند ١٠٠٠ صف.
  Future<void> _pullSourceProducts(dynamic client, String userId) async {
    var offset = 0;
    while (true) {
      final remote = await client
          .from('source_products')
          .select('source_code, product_name, updated_at, deleted')
          .eq('user_id', userId)
          .order('updated_at', ascending: true)
          .range(offset, offset + kCatalogPage - 1);
      final page = remote as List;
      for (final r in page) {
        final m = Map<String, dynamic>.from(r as Map);
        final code = '${m['source_code']}'.trim();
        if (code.isEmpty) continue;
        final local = await db.query('source_products', where: 'source_code = ?', whereArgs: [code], limit: 1);
        if (local.isNotEmpty && (local.first['dirty'] as int? ?? 0) == 1) continue;
        final now = utcIso(DateTime.now());
        final del = m['deleted'] == true ? 1 : 0;
        if (local.isEmpty) {
          await db.insert('source_products', {'source_code': code, 'product_name': '${m['product_name'] ?? ''}', 'created_at': now, 'updated_at': '${m['updated_at'] ?? now}', 'dirty': 0, 'deleted': del});
        } else {
          await db.update('source_products', {'product_name': '${m['product_name'] ?? ''}', 'updated_at': '${m['updated_at'] ?? now}', 'dirty': 0, 'deleted': del}, where: 'source_code = ?', whereArgs: [code]);
        }
      }
      if (page.length < kCatalogPage) break;
      offset += kCatalogPage;
    }
  }

  // ── الباركود ────────────────────────────────────────────────
  /// بيبني الباركود للبحث: أرقام بس، والمسافات بتتشال.
  static String normBarcode(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

  /// الصنف المرتبط بباركود، أو null لو الباركود مش متسجل.
  Future<Map<String, Object?>?> productByBarcode(String raw) async {
    final b = normBarcode(raw);
    if (b.isEmpty) return null;
    final rows = await db.rawQuery(
      'SELECT p.* FROM product_barcodes b JOIN products p ON p.code = b.product_code '
      'WHERE b.barcode = ? AND b.deleted = 0 AND p.deleted = 0 LIMIT 1', [b]);
    return rows.isEmpty ? null : rows.first;
  }

  /// صاحب الباركود دلوقتي (كود الصنف) — بيتستخدم في تنبيه التكرار.
  Future<String?> barcodeOwner(String raw) async {
    final b = normBarcode(raw);
    if (b.isEmpty) return null;
    final rows = await db.query('product_barcodes', columns: ['product_code'], where: 'barcode = ? AND deleted = 0', whereArgs: [b], limit: 1);
    return rows.isEmpty ? null : '${rows.first['product_code']}';
  }

  /// بيربط باركود بصنف. لو الباركود كان مربوط بصنف تاني، الربط بيتغيّر (المستخدم وافق).
  Future<void> saveBarcode(String raw, String productCode) async {
    _ensureWritable();
    final b = normBarcode(raw);
    final code = productCode.trim();
    if (b.length < 6 || b.length > 32 || code.isEmpty) throw Exception('تحقق من الباركود وكود الصنف');
    final now = utcIso(DateTime.now());
    final rows = await db.query('product_barcodes', where: 'barcode = ?', whereArgs: [b], limit: 1);
    if (rows.isEmpty) {
      await db.insert('product_barcodes', {'barcode': b, 'product_code': code, 'created_at': now, 'updated_at': now, 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1, 'deleted': 0});
    } else {
      await db.update('product_barcodes', {'product_code': code, 'updated_at': now, 'dirty': 1, 'deleted': 0}, where: 'barcode = ?', whereArgs: [b]);
    }
    bumpDataRevision();
  }

  /// خريطة كود الصنف → أول باركود (للعرض فقط في جدول «كود المنتج»).
  Future<Map<String, String>> barcodeMapByCode() async {
    final rows = await db.query('product_barcodes', columns: ['product_code', 'barcode'], where: 'deleted = 0', orderBy: 'barcode ASC');
    final m = <String, String>{};
    for (final r in rows) {
      final c = '${r['product_code']}'.trim();
      if (c.isEmpty) continue;
      m.putIfAbsent(c, () => '${r['barcode']}');
    }
    return m;
  }

  /// باركودات صنف معيّن.
  Future<List<String>> barcodesFor(String productCode) async {
    final rows = await db.query('product_barcodes', columns: ['barcode'], where: 'product_code = ? AND deleted = 0', whereArgs: [productCode.trim()], orderBy: 'barcode ASC');
    return rows.map((r) => '${r['barcode']}').toList();
  }

  /// مزامنة الباركودات: upsert على (user_id, barcode)، والقراءة على الدوام من المحلي.
  Future<void> syncProductBarcodes(dynamic client, String userId) async {
    while (true) {
      final dirtyRows = await db.query('product_barcodes', where: 'dirty = 1', limit: kCatalogBatch * kCatalogConcurrency);
      if (dirtyRows.isEmpty) break;
      final chunks = <List<Map<String, Object?>>>[];
      for (var i = 0; i < dirtyRows.length; i += kCatalogBatch) {
        chunks.add(dirtyRows.sublist(i, min(i + kCatalogBatch, dirtyRows.length)));
      }
      var failed = false;
      for (var i = 0; i < chunks.length; i += kCatalogConcurrency) {
        final group = chunks.sublist(i, min(i + kCatalogConcurrency, chunks.length));
        final results = await Future.wait(group.map((rows) async {
          final payload = <Map<String, dynamic>>[
            for (final row in rows)
              <String, dynamic>{
                'user_id': userId,
                'barcode': '${row['barcode']}',
                'product_code': '${row['product_code']}',
                'local_id': row['local_id'] ?? DateTime.now().microsecondsSinceEpoch,
                'deleted': (row['deleted'] as int? ?? 0) == 1,
              },
          ];
          try {
            await client.from('product_barcodes').upsert(payload, onConflict: 'user_id,barcode');
            return true;
          } catch (e) {
            logIt('MartIQ barcode batch failed: $e');
            if (SyncService.lastErrorDetail.isEmpty) await SyncService.rememberSyncError('product_barcodes', e);
            return false;
          }
        }));
        for (var g = 0; g < group.length; g++) {
          if (!results[g]) {
            failed = true;
            continue;
          }
          final codes = group[g].map((r) => '${r['barcode']}').toList();
          final marks = List.filled(codes.length, '?').join(',');
          await db.rawUpdate('UPDATE product_barcodes SET dirty = 0 WHERE barcode IN ($marks)', codes);
        }
        if (failed) break;
      }
      if (failed) break;
      if (dirtyRows.length < kCatalogBatch * kCatalogConcurrency) break;
    }
    // سحب بصفحات زي باقي الجداول: من غير range السيرفر بيقطع عند ١٠٠٠ صف
    var offset = 0;
    while (true) {
      final remote = await client
          .from('product_barcodes')
          .select('barcode, product_code, updated_at, deleted')
          .eq('user_id', userId)
          .order('updated_at', ascending: true)
          .range(offset, offset + kCatalogPage - 1);
      final page = remote as List;
      for (final r in page) {
        final m = Map<String, dynamic>.from(r as Map);
        final b = '${m['barcode']}'.trim();
        if (b.isEmpty) continue;
        final local = await db.query('product_barcodes', where: 'barcode = ?', whereArgs: [b], limit: 1);
        if (local.isNotEmpty && (local.first['dirty'] as int? ?? 0) == 1) continue;
        final now = utcIso(DateTime.now());
        final del = m['deleted'] == true ? 1 : 0;
        if (local.isEmpty) {
          await db.insert('product_barcodes', {'barcode': b, 'product_code': '${m['product_code'] ?? ''}', 'created_at': now, 'updated_at': '${m['updated_at'] ?? now}', 'dirty': 0, 'deleted': del});
        } else {
          await db.update('product_barcodes', {'product_code': '${m['product_code'] ?? ''}', 'updated_at': '${m['updated_at'] ?? now}', 'dirty': 0, 'deleted': del}, where: 'barcode = ?', whereArgs: [b]);
        }
      }
      if (page.length < kCatalogPage) break;
      offset += kCatalogPage;
    }
  }

  Future<void> recordSale(String code, double qty, {double? customPrice}) async {
    _ensureWritable();
    ensureNotFrozen();
    if (!qty.isFinite || qty <= 0) throw Exception('الكمية غير صحيحة');
    if (customPrice != null && (!customPrice.isFinite || customPrice < 0)) throw Exception('سعر البيع غير صحيح');
    final now = utcIso(DateTime.now());
    await db.transaction((txn) async {
      final rows = await txn.query('products', where: 'code = ? AND deleted = 0', whereArgs: [code.trim()]);
      if (rows.isEmpty) throw Exception('هذا الكود غير موجود في المخزون. أضفه من شريط إضافة صنف قبل ذلك');
      final item = rows.first;
      final available = numOf(item['quantity']);
      if (qty > available) throw Exception('الكمية المطلوبة أكبر من المخزون المتاح');
      final price = customPrice ?? numOf(item['sale_price']);
      final cost = numOf(item['avg_cost']);
      final revenue = qty * price;
      final orderNo = await _nextOrderNo(txn);
      await txn.insert('sales', {'code': code.trim(), 'product_name': item['name'], 'qty': qty, 'unit_price': price, 'unit_cost': cost, 'revenue': round2(revenue), 'gross_profit': round2(qty * (price - cost)), 'order_no': orderNo, 'created_at': now, 'sync_id': newUuid(), 'local_id': DateTime.now().microsecondsSinceEpoch, 'dirty': 1});
      await txn.update('products', {'quantity': available - qty, 'updated_at': now, 'dirty': 1}, where: 'code = ?', whereArgs: [code.trim()]);
    });
    bumpDataRevision();
    await LocalAlerts.instance.checkStock(); // لحظة ما المخزون ينزل تحت ٥
  }

  Future<void> addExpense(String title, double amount, {String? dueDate}) async {
    _ensureWritable();
    ensureNotFrozen();
    if (title.trim().isEmpty || !amount.isFinite || amount <= 0) throw Exception('أدخل وصف المصروف ومبلغًا صحيحًا');
    final now = utcIso(DateTime.now());
    await db.insert('expenses', {'title': title.trim(), 'amount': amount, 'due_date': dueDate, 'created_at': now, 'updated_at': now, 'sync_id': newUuid(), 'dirty': 1});
  }
  Future<List<Map<String, Object?>>> allExpenses() =>
      db.query('expenses', where: 'deleted = 0', orderBy: 'created_at DESC');

  Future<List<Map<String, Object?>>> expenses({int days = 30}) async {
    final since = DateTime.now().subtract(Duration(days: days)).toIso8601String();
    return db.query('expenses', where: 'created_at >= ? AND deleted = 0', whereArgs: [since], orderBy: 'created_at DESC');
  }

  static const syncTables = kSyncTables;

  Future<void> ensureSyncIds() => backfillSyncIds(db);

  Future<Map<String, Object?>> purchaseReturn({required String code, required double qty, String? reason, String? at, int? supplierId}) async {
    final r = await purchaseReturnRows(db, code: code, qty: qty, reason: reason, at: at, supplierId: supplierId);
    await LocalAlerts.instance.checkStock();
    return r;
  }

  Future<Map<String, Object?>> saleReturn({required String code, required double qty, double? unitPrice, String? reason, String? at}) async {
    final r = await saleReturnRows(db, code: code, qty: qty, unitPrice: unitPrice, reason: reason, at: at);
    await LocalAlerts.instance.checkStock();
    return r;
  }

  Future<List<Map<String, Object?>>> movesSince(int days) async {
    final since = DateTime.now().subtract(Duration(days: days)).toIso8601String();
    return db.query('stock_moves', where: 'created_at >= ?', whereArgs: [since]);
  }

  Future<List<Map<String, Object?>>> returnsSince(int days) async {
    final since = DateTime.now().subtract(Duration(days: days)).toIso8601String();
    return db.query('returns', where: 'created_at >= ? AND deleted = 0', whereArgs: [since]);
  }

  Future<List<Map<String, Object?>>> returnsList({int limit = 100}) =>
      db.query('returns', where: 'deleted = 0', orderBy: 'created_at DESC', limit: limit);

  /// ملخص مبيعات النهارده، صافي بعد مرتجعات المبيعات
  Future<List<Map<String, Object?>>> parties(String table) =>
      db.query(table, where: 'deleted = 0', orderBy: 'created_at DESC');

  Future<void> addParty(String table, {required String name, required double amount, String? dueDate, String? note}) async {
    _ensureWritable();
    ensureNotFrozen();
    final n = name.trim();
    if (n.isEmpty) throw Exception('اكتب الاسم');
    if (!amount.isFinite || amount < 0) throw Exception('المبلغ غير صحيح');
    final now = utcIso(DateTime.now());
    await db.insert(table, {'name': n, 'amount': amount, 'due_date': dueDate, 'note': note, 'created_at': now, 'updated_at': now, 'sync_id': newUuid(), 'dirty': 1});
  }

  Future<void> deleteParty(String table, int id) async {
    _ensureWritable();
    ensureNotFrozen();
    await db.update(table, {'deleted': 1, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'id = ?', whereArgs: [id]);
  }

  /// تعليم صف إنه اتدفع.
  Future<void> markPaid(String table, int id) async {
    ensureNotFrozen();
    final now = DateTime.now();
    final values = <String, Object?>{'paid': 1, 'dirty': 1, 'updated_at': now.toIso8601String()};
    // المصروف: «تاريخ الدفع» هو تاريخ السداد. لو المستخدم ما كتبهوش، بيتكتب تاريخ اليوم وقت التعليم،
    // وصافي ربح الشهر بيتحسب عليه. لو مكتوب من قبل بيفضل زي ما هو.
    if (table == 'expenses') {
      final rows = await db.query('expenses', columns: ['due_date'], where: 'id = ?', whereArgs: [id], limit: 1);
      final current = rows.isEmpty ? '' : '${rows.first['due_date'] ?? ''}'.trim();
      if (current.isEmpty) values['due_date'] = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    }
    await db.update(table, values, where: 'id = ?', whereArgs: [id]);
  }

  /// تصفير جدول كامل: حذف ناعم لكل الصفوف عشان المزامنة تشيلهم من السحابة كمان.
  /// تصفير المردودات من نوع واحد: حذف ناعم بيتزامن مع السحابة زي باقي الجداول.
  Future<int> clearReturns(String kind) async {
    _ensureWritable();
    ensureNotFrozen();
    return db.update('returns', {'deleted': 1, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'deleted = 0 AND kind = ?', whereArgs: [kind]);
  }

  /// مسح كل بيانات المحل من ملف الحساب (مش الحساب نفسه).
  /// الأصناف الممحوة (حذف ناعم) — بنقدر نرجعها.
  Future<List<Map<String, Object?>>> deletedProducts() =>
      db.query('products', where: 'deleted = 1', orderBy: 'name COLLATE NOCASE');

  Future<void> restoreProduct(String code) async {
    _ensureWritable();
    ensureNotFrozen();
    await db.update('products', {'deleted': 0, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'code = ?', whereArgs: [code.trim()]);
    bumpDataRevision();
  }

  /// بيمسح كل صفوف كل الجداول (المخزون وحركاته والمبيعات والمشتريات والمردودات
  /// والمصروفات والعملاء والموردين والكتالوج وسجل الرفض) وبيرجع عدد اللي اتحذف،
  /// وبعدها بيتأكد إن كل جدول فاضي فعلًا — لو فيه صفوف باقية بيرمي خطأ بالمتبقي.
  /// بيتأكد إن ملف البيانات مفتوح وشغال — لو اتقفل (تبديل حساب أو خطأ) بيفتحه تاني.
  Future<void> ensureOpen() async {
    if (_db != null) {
      try {
        await _db!.rawQuery('SELECT 1');
        return;
      } catch (e) {
        logIt('MartIQ db ensureOpen: reopening ($e)');
      }
    }
    await init(accountKey: _accountKey);
  }

  Future<Map<String, int>> _wipeOnce(List<String> tables, void Function(int, int, String)? onProgress) async {
    final counts = <String, int>{};
    var done = 0;
    await db.transaction((txn) async {
      for (final t in tables) {
        counts[t] = await txn.delete(t);
        done++;
        onProgress?.call(done, tables.length, t == 'sync_rejects' ? 'سجل الرفض' : (tableLabelAr(t)));
      }
    });
    return counts;
  }

  Future<Map<String, int>> wipeAllData({void Function(int done, int total, String label)? onProgress}) async {
    ensureNotFrozen();
    // ممنوع نمسح وفي مزامنة شغالة على نفس الملف
    await SyncService.stopForDbSwitch();
    await ensureOpen();
    final tables = kLocalWipeTables;
    Map<String, int> counts;
    try {
      counts = await _wipeOnce(tables, onProgress);
    } catch (e) {
      // القاعدة اتقفلت في نص المسح: المعاملة اترجعت، بنفتح الملف ونجرب مرة واحدة تانية
      if (!SyncService.isDatabaseClosed(e)) rethrow;
      logIt('MartIQ wipe: db closed mid-transaction, reopening and retrying once');
      await ensureOpen();
      counts = await _wipeOnce(tables, onProgress);
    }
    final left = <String>[];
    for (final t in tables) {
      final n = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM "$t"')) ?? 0;
      if (n > 0) left.add('$t ($n)');
    }
    if (left.isNotEmpty) throw Exception('المسح ما اكتملش: باقي صفوف في ${left.join('، ')}');
    return counts;
  }

  /// عدد الأصناف وحركات المخزون اللي كودها مش ٤ أرقام (للعرض قبل الحذف).
  Future<Map<String, int>> oldCodeCounts() async {
    final p = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM products WHERE deleted = 0 AND length(code) <> 4")) ?? 0;
    final m = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM stock_moves WHERE deleted = 0 AND length(code) <> 4")) ?? 0;
    return {'products': p, 'moves': m};
  }

  /// حذف ناعم للأصناف اللي كودها مش ٤ أرقام + حركات المخزون بتاعتها.
  /// الحذف الناعم بيتزامن مع السيرفر، فالصفوف بتتمسح هناك كمان ومش بترجع.
  Future<Map<String, int>> deleteOldCodeRows() async {
    _ensureWritable();
    ensureNotFrozen();
    final now = utcIso(DateTime.now());
    var products = 0, moves = 0;
    await db.transaction((txn) async {
      final rows = await txn.rawQuery("SELECT code FROM products WHERE deleted = 0 AND length(code) <> 4");
      final codes = rows.map((r) => '${r['code']}').toList();
      products = await txn.update('products', {'deleted': 1, 'dirty': 1, 'updated_at': now}, where: "deleted = 0 AND length(code) <> 4");
      if (codes.isNotEmpty) {
        final marks = List.filled(codes.length, '?').join(',');
        moves = await txn.update('stock_moves', {'deleted': 1, 'dirty': 1, 'updated_at': now}, where: "deleted = 0 AND code IN ($marks)", whereArgs: codes);
      }
    });
    bumpDataRevision();
    return {'products': products, 'moves': moves};
  }

  /// بعد مسح كل البيانات: نمسح علامات المزامنة عشان مايفضلش طابور رفع قديم
  /// ولا سحب جزئي، والبداية الجاية تبقى نضيفة.
  Future<void> clearSyncMarkers() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(accountScopedKey('last_pull'));
    await prefs.setBool(accountScopedKey('pending_full_pull'), false);
    await prefs.remove(accountScopedKey('pending_full_pull_tries'));
    await prefs.remove(accountScopedKey('last_sync_label'));
    // مؤشرات نظام دلتا كمان: من غير كده أي صف محلي أقدم من آخر رفعة
    // مستحيل يترفع، والمزامنة تقول «رفع 0» والجهاز مليان بيانات
    await prefs.remove(accountScopedKey('delta_cursors'));
    await prefs.remove(accountScopedKey('delta_initialized'));
  }

  /// تصفير كل المبيعات: حذف ناعم بيتزامن مع السحابة، من غير أي تغيير في المخزون.
  /// ممنوع لو فيه مرتجعات مبيعات مسجلة — نطلب تصفير المردودات الأول (زي قاعدة السيرفر).
  Future<int> clearSales() async {
    _ensureWritable();
    ensureNotFrozen();
    final retRow = await db.rawQuery("SELECT COUNT(*) AS n FROM returns WHERE deleted = 0 AND kind = 'sale'");
    if (numOf(retRow.first['n']) > 0) {
      throw Exception('توجد مرتجعات مبيعات مسجلة. صفر مردودات المبيعات قبل ذلك ثم صفر المبيعات');
    }
    return db.update('sales', {'deleted': 1, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'deleted = 0');
  }

  Future<int> clearTable(String table) async {
    _ensureWritable();
    ensureNotFrozen();
    return db.update(table, {'deleted': 1, 'dirty': 1, 'updated_at': utcIso(DateTime.now())}, where: 'deleted = 0');
  }

  Future<Map<String, Object?>> todaySummary() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toIso8601String();
    final sale = (await db.rawQuery('SELECT COUNT(*) AS c, COALESCE(SUM(qty),0) AS u, COALESCE(SUM(revenue),0) AS r, COALESCE(SUM(gross_profit),0) AS p FROM sales WHERE created_at >= ?', [start])).first;
    final ret = (await db.rawQuery("SELECT COALESCE(SUM(qty),0) AS u, COALESCE(SUM(amount),0) AS a, COALESCE(SUM(profit_delta),0) AS pd FROM returns WHERE kind = 'sale' AND created_at >= ?", [start])).first;
    final top = await db.rawQuery('SELECT product_name, SUM(qty) AS q FROM sales WHERE created_at >= ? GROUP BY product_name ORDER BY q DESC LIMIT 1', [start]);
    final todaySales = await db.query('sales', where: 'created_at >= ? AND deleted = 0', whereArgs: [start]);
    final avg = avgCostByCode(await products());
    final rev = todaySales.fold<double>(0, (v, r) => v + saleRevenueOf(r));
    final prof = todaySales.fold<double>(0, (v, r) => v + (saleProfitOf(r, avg) ?? 0));
    return {
      'count': (sale['c'] as int?) ?? 0,
      'units': numOf(sale['u']) - numOf(ret['u']),
      'revenue': rev - numOf(ret['a']),
      'profit': prof + numOf(ret['pd']),
      'top': top.isEmpty ? null : '${top.first['product_name']}',
      'top_qty': top.isEmpty ? 0.0 : numOf(top.first['q']),
    };
  }

  Future<List<Map<String, Object?>>> dirtyRows(String table, {int limit = 50}) {
    // products مفتاحه code وملهاش عمود id خالص — الترتيب لازم يبقى على المفتاح الحقيقي
    final key = kSyncKeyColumn[table] ?? 'id';
    // الصفوف المحجوزة في sync_rejects مش بتترفع تاني لحد ما تتعاد يدوي،
    // لكنها بتفضل dirty = 1 (مش متزامنة) وبتفضل ظاهرة في الجدول
    return db.query(table, where: 'dirty = 1 AND sync_id NOT IN (SELECT sync_id FROM sync_rejects)', orderBy: '$key ASC', limit: limit);
  }

  Future<void> markSynced(String table, List<String> ids) async {
    if (ids.isEmpty) return;
    final marks = List.filled(ids.length, '?').join(',');
    await db.rawUpdate('UPDATE $table SET dirty = 0 WHERE sync_id IN ($marks)', ids);
  }

  Future<void> applyRemoteProduct(Map<String, dynamic> r) async {
    final code = '${r['code']}';
    final remoteUpdated = '${r['updated_at']}';
    final rows = await db.query('products', where: 'code = ?', whereArgs: [code], limit: 1);
    final serverStock = AccountStore.instance.stockServer;
    var quantity = numOf(r['quantity']);
    if (serverStock) {
      // الكمية مصدرها السيرفر: نطبق فوقها البيعات والمرتجعات المحلية اللي لسه ما اترفعتش
      final qs = await db.rawQuery("SELECT COALESCE(SUM(qty),0) AS q FROM sales WHERE deleted = 0 AND dirty = 1 AND code = ?", [code]);
      final qr = await db.rawQuery("SELECT COALESCE(SUM(qty),0) AS q FROM returns WHERE deleted = 0 AND dirty = 1 AND kind = 'sale' AND code = ?", [code]);
      quantity = quantity - numOf(qs.first['q']) + numOf(qr.first['q']);
    }
    if (rows.isNotEmpty) {
      final local = rows.first;
      final seen = local['remote_updated_at'] as String?;
      if (!serverStock) {
        if ((local['dirty'] as int? ?? 0) == 1) return;
        if (seen != null && seen.compareTo(remoteUpdated) >= 0) return;
      } else {
        if (seen != null && seen.compareTo(remoteUpdated) >= 0) return;
        if ((local['dirty'] as int? ?? 0) == 1) {
          // في الموديل الجديد بناخد الكمية من السيرفر بس، وبنسيب تعديلات الجهاز في باقي الحقول
          await db.update('products', {'quantity': quantity, 'remote_updated_at': remoteUpdated}, where: 'code = ?', whereArgs: [code]);
          return;
        }
      }
    }
    await db.insert('products', {
      'code': code,
      'name': '${r['name']}',
      'quantity': quantity,
      'avg_cost': numOf(r['avg_cost']),
      'sale_price': numOf(r['sale_price']),
      'created_at': '${r['created_at']}',
      'updated_at': remoteUpdated,
      'sync_id': '${r['id']}',
      'dirty': 0,
      'deleted': (r['deleted'] == true) ? 1 : 0,
      'remote_updated_at': remoteUpdated,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// تعارض معروف ومؤجل (مرحلة حل التعارض — مش 3.3.0):
  /// صف محلي dirty = 1 ووصل من السيرفر deleted = true → الحذف مبيتطبقش، التعديل المحلي
  /// بيكسب، ولما الصف يترفع بيطلع بـdeleted = false فبيرجّع الصف على كل الأجهزة.
  /// ده مقصود دلوقتي (قاعدة: تعديل محلي لسه ما اترفعش ميتلغيش)، والمطلوب بعدين:
  /// يتحفظ كتعارض، يظهر للمستخدم، ويختار: احتفظ بتعديلي (الصف يرجع) ولا اقبل الحذف.
  /// متصلحهاش هنا من غير قرار المستخدم.
  Future<void> applyRemoteRow(String table, Map<String, dynamic> r, List<String> fields, {DatabaseExecutor? exec}) async {
    final d = exec ?? db;
    final sid = '${r['id']}';
    final remoteUpdated = '${r['updated_at']}';
    final rows = await d.query(table, where: 'sync_id = ?', whereArgs: [sid], limit: 1);
    final values = <String, Object?>{};
    for (final f in fields) {
      values[f] = r[f];
    }
    // رقم الأوردر: لو السحابة مش باعتاه، منمسحش الرقم اللي على الجهاز
    if (values.containsKey('order_no') && (values['order_no'] == null || '${values['order_no']}'.trim().isEmpty)) {
      values.remove('order_no');
    }
    values['remote_updated_at'] = remoteUpdated;
    values['deleted'] = (r['deleted'] == true) ? 1 : 0;
    if (values.containsKey('paid')) values['paid'] = (r['paid'] == true || r['paid'] == 1) ? 1 : 0;
    if (rows.isNotEmpty) {
      final local = rows.first;
      if ((local['dirty'] as int? ?? 0) == 1) return;
      final seen = local['remote_updated_at'] as String?;
      if (seen != null && seen.compareTo(remoteUpdated) >= 0) return;
      values['dirty'] = 0;
      await d.update(table, values, where: 'sync_id = ?', whereArgs: [sid]);
    } else {
      values['sync_id'] = sid;
      values['dirty'] = 0;
      await d.insert(table, values);
    }
  }

  /// تطبيق ملاحظة جاية من السيرفر. المحتوى بيوصل Map وبيتخزن نص JSON محليًا.
  Future<void> applyRemoteNote(Map<String, dynamic> r) async {
    final sid = '${r['id']}';
    final remoteUpdated = '${r['updated_at']}';
    final rows = await db.query('notes', where: 'sync_id = ?', whereArgs: [sid], limit: 1);
    final content = r['content'];
    final values = <String, Object?>{
      'note_key': '${r['note_key']}',
      'title': '${r['title'] ?? ''}',
      'content': content is String ? content : jsonEncode(content ?? const {}),
      'plain_text': '${r['plain_text'] ?? ''}',
      'remote_updated_at': remoteUpdated,
      'deleted': (r['deleted'] == true) ? 1 : 0,
    };
    if (rows.isNotEmpty) {
      final local = rows.first;
      if ((local['dirty'] as int? ?? 0) == 1) return;
      final seen = local['remote_updated_at'] as String?;
      if (seen != null && seen.compareTo(remoteUpdated) >= 0) return;
      values['dirty'] = 0;
      await db.update('notes', values, where: 'sync_id = ?', whereArgs: [sid]);
    } else {
      values['sync_id'] = sid;
      values['created_at'] = '${r['created_at'] ?? remoteUpdated}';
      values['dirty'] = 0;
      await db.insert('notes', values);
    }
  }

  /// جداول الأرشيف وأعمدتها — نفس أعمدة السيرفر بالحرف (عقد الأرشيف §٣).
  static const Map<String, List<String>> archiveFields = {
    'sales': ['code', 'product_name', 'qty', 'unit_price', 'unit_cost', 'revenue', 'gross_profit', 'created_at', 'order_no'],
    'stock_moves': ['code', 'qty', 'unit_cost', 'total_cost', 'created_at'],
    'returns': ['code', 'product_name', 'kind', 'qty', 'unit_price', 'unit_cost', 'amount', 'profit_delta', 'reason', 'created_at'],
    'expenses': ['title', 'amount', 'due_date', 'paid', 'created_at'],
  };

  /// استيراد ملف أرشيف شهر واحد (JSON مفكوك) في الداتابيز المحلية.
  /// الترتيب الأقدم للأحدث، والصفوف بتتطبق بـupsert: الأحدث updated_at بيكسب.
  Future<Map<String, int>> importArchive(Map<String, dynamic> data, {void Function(double)? onProgress}) async {
    // الحساب الموقوف ما بيكتبش حتى من ملف أرشيف — نفس منع أي إضافة أو تعديل
    _ensureWritable();
    ensureNotFrozen();
    if (data['app'] != 'MartIQ' || data['schema_version'] != 1) {
      throw Exception('ملف الأرشيف غير صالح أو غير متوافق');
    }
    final tables = data['tables'];
    if (tables is! Map) throw Exception('ملف الأرشيف غير صالح أو غير متوافق');
    final expected = (data['counts'] is Map) ? Map<String, dynamic>.from(data['counts'] as Map) : <String, dynamic>{};
    // فحص القيم قبل أي كتابة: صف واحد فيه رقم أو تاريخ مش منطقي بيرفض الملف كله
    final badValue = backupValueError(Map<String, dynamic>.from(tables));
    if (badValue != null) throw Exception(badValue);
    final added = <String, int>{};
    var done = 0;
    // الملف كله جوه معاملة واحدة: لو اتقطع في النص، مفيش صف بيدخل
    await db.transaction((txn) async {
      for (final entry in archiveFields.entries) {
        final table = entry.key;
        final rows = tables[table];
        var n = 0;
        if (rows is List) {
          for (final raw in rows) {
            if (raw is! Map) continue;
            final row = Map<String, dynamic>.from(raw);
            // الصفوف بتوصل بأعمدة السيرفر؛ applyRemoteRow بيعرف يتعامل معاها
            await applyRemoteRow(table, row, entry.value, exec: txn);
            // applyRemoteRow بيحط dirty = 0 لأنه للصفوف الجاية من السيرفر؛
            // صفوف الأرشيف جاية من ملف، فلازم تترفع.
            if (kSyncTables.contains(table)) {
              await txn.update(table, {'dirty': 1}, where: 'sync_id = ?', whereArgs: ['${row['id']}']);
            }
            n++;
          }
        }
        added[table] = n;
        done++;
        onProgress?.call(done / archiveFields.length);
      }
    });
    // تحقق: عدد الصفوف في الملف لازم يطابق counts لو موجود
    for (final table in archiveFields.keys) {
      final want = expected[table];
      if (want is num) {
        final have = added[table] ?? 0;
        if (have != want.toInt()) {
          logIt('MartIQ archive: count mismatch $table file=$have counts=$want');
        }
      }
    }
    return added;
  }

  Future<Map<String, dynamic>> makeBackup({String shopName = 'MartIQ'}) async => {
    'app': 'MartIQ', 'backupVersion': 1, 'shopName': shopName, 'createdAt': utcIso(DateTime.now()),
    'products': await db.query('products'), 'stock_moves': await db.query('stock_moves'),
    'sales': await db.query('sales'), 'expenses': await db.query('expenses'),
    'returns': await db.query('returns'),
    'customers': await db.query('customers'), 'suppliers': await db.query('suppliers'),
    // كتالوج الأصناف كان ناقص من النسخة الاحتياطية فضاع مع أي استرجاع
    'source_products': await db.query('source_products'),
    // نفس الحكاية للملاحظات: كانت بره النسخة الاحتياطية فكانت بتضيع مع أي استرجاع
    'notes': await db.query('notes'),
    // والباركودات كمان: ربط الباركود الطويل بكود الصنف
    'product_barcodes': await db.query('product_barcodes'),
  };

  /// بيرجع عدد الصفوف اللي اتحطت لكل جدول، عشان شاشة الاستعادة تعرضه.
  Future<Map<String, int>> restoreBackup(Map<String, dynamic> data, {void Function(double)? onProgress}) async {
    // نفس القاعدة: الاستعادة كتابة، والموقوف ممنوع يكتب
    _ensureWritable();
    ensureNotFrozen();
    if (data['app'] != 'MartIQ' || data['backupVersion'] != 1 || data['products'] is! List || data['sales'] is! List || data['stock_moves'] is! List) throw Exception('ملف النسخة الاحتياطية غير صالح أو غير متوافق');
    // فحص القيم قبل أي كتابة: ملف فيه قيمة مش منطقية مايلمسش الداتابيز خالص
    final badValue = backupValueError(data);
    if (badValue != null) throw Exception(badValue);
    final restoreStamp = utcIso(DateTime.now());
    await db.transaction((txn) async {
      await txn.delete('sales'); await txn.delete('stock_moves'); await txn.delete('expenses'); await txn.delete('products');
      // ملفات قديمة ملهاش 'returns' أو حسابات العملاء والموردين — بنسيب اللي على الجهاز زي ما هو في الحالة دي
      if (data['returns'] is List) await txn.delete('returns');
      if (data['customers'] is List) await txn.delete('customers');
      if (data['suppliers'] is List) await txn.delete('suppliers');
      // ملف قديم من غير كتالوج أصناف: منمسحش اللي على الجهاز زي باقي الجداول
      if (data['source_products'] is List) await txn.delete('source_products');
      // ملف قديم من غير ملاحظات: منمسحش اللي على الجهاز زي باقي الجداول
      if (data['notes'] is List) await txn.delete('notes');
      // نفس القاعدة للباركودات
      if (data['product_barcodes'] is List) await txn.delete('product_barcodes');
      onProgress?.call(0.15);
      var tablesDone = 0;
      for (final table in ['products', 'stock_moves', 'sales', 'expenses', 'returns', 'customers', 'suppliers', 'source_products', 'notes', 'product_barcodes']) {
        final values = data[table];
        if (values is List) {
          for (final row in values) {
            if (row is Map) {
              final item = Map<String, Object?>.from(row.map((k, v) => MapEntry(k.toString(), v)));
              // حركات المخزون الجاية من نسخة احتياطية متطبقة أصلاً: منخليش السيرفر يخصمها تاني
              if (table == 'stock_moves') item['restored'] = 1;
              // الصف الجاي من نسخة احتياطية لازم يتزامن: الملف بيتعمل من صفوف
              // متزامنة (dirty = 0)، فلو سبناه زي ما هو الطابور يبقى فاضي والرفع
              // ما يحصلش أبدًا والمزامنة تقول «تمت» والسيرفر فاضي.
              // كل صف في النسخة الاحتياطية لازم يترفع بعد الاستعادة: الثمانية بمسار
              // دلتا (dirty + updated_at)، والكتالوج والباركود بمسارهم اللي بيقرا
              // dirty = 1 بس. قبل كده كان الشرط على جداول دلتا لوحدها، فصفوف
              // الباركود المستعادة كانت بتفضل dirty = 0 وعمرها ما تترفع.
              if (kBackupTables.contains(table)) {
                item['dirty'] = 1;
                // نظام دلتا بيعتمد على updated_at مش على dirty: من غير الختم ده
                // الصفوف المستعادة (بتواريخ قديمة) عمرها ما تترفع
                if (kSyncTables.contains(table)) item['updated_at'] = restoreStamp;
              }
              await txn.insert(table, item, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
        tablesDone++;
        onProgress?.call(0.15 + 0.65 * tablesDone / 10);
      }
      // نسخة احتياطية قديمة ممكن تبقى من غير أرقام أوردر — جوه نفس المعاملة
      // عشان الاستعادة تبقى كاملة أو مفيش، ومحدش يشوف بيانات نص-نص.
      onProgress?.call(0.82);
      await ensureOrderNumbers(txn);
    });
    // العدد الحقيقي على الجهاز بعد الاستعادة — مش طول القائمة اللي في الملف
    final counts = <String, int>{};
    final short = <String>[];
    for (final table in kBackupTables) {
      final v = data[table];
      if (v is! List) continue;
      final got = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM "$table"')) ?? 0;
      counts[table] = got;
      if (got < v.length) short.add('$table ($got/${v.length})');
    }
    if (short.isNotEmpty) throw Exception('الاستعادة غير مكتملة: لم تُحفظ هذه الصفوف كلها ${short.join('، ')}');
    onProgress?.call(0.95);
    // عقد المخزون §10: بعد أي استرجاع لازم سحب كامل قبل أي رفع، وإلا رفعنا بيانات
    // قديمة على السحابة. بنعلم الطلب وبنمسح علامة آخر سحب، والمزامنة بتنفذه.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(accountScopedKey('pending_full_pull'), true);
      await prefs.remove(accountScopedKey('last_pull'));
      await prefs.remove(_prefKey('last_pull'));
      logIt('MartIQ restore: full pull required before next push');
    } catch (e) {
      logIt('MartIQ restore: pending full pull flag $e');
    }
    return counts;
  }
}

// حدود ملف النسخة الاحتياطية: الحجم قبل فك التشفير، وعدد الصفوف الكلي.
const int kBackupMaxBytes = 25 * 1024 * 1024;
const int kBackupMaxRows = 200000;
const List<String> kBackupTables = ['products', 'stock_moves', 'sales', 'expenses', 'returns', 'customers', 'suppliers', 'source_products', 'notes', 'product_barcodes'];

/// سقف صفوف لكل جدول: ملف فيه أكتر من كده بيترفض كله.
const int kTableMaxRows = 20000;

/// أسماء الجداول بالعربي في رسائل الملف.
String tableLabelAr(String table) => const {
  'products': 'الأصناف',
  'stock_moves': 'المخزون',
  'sales': 'المبيعات',
  'expenses': 'المصروفات',
  'returns': 'المرتجعات',
  'customers': 'العملاء',
  'suppliers': 'الموردين',
  'source_products': 'كتالوج الأصناف',
  'notes': 'الملاحظات',
  'product_barcodes': 'الباركودات',
}[table] ?? 'البيانات';

const Set<String> _kRequiredFields = {
  'products.code', 'products.name',
  'sales.code', 'sales.product_name',
  'returns.code', 'returns.product_name', 'returns.kind',
  'stock_moves.code',
  'expenses.title',
  'customers.name', 'suppliers.name',
  'source_products.source_code', 'source_products.product_name',
  'product_barcodes.barcode', 'product_barcodes.product_code',
  'notes.note_key',
};

/// أرقام مينفعش تكون سالبة: أسعار وتكاليف وإجماليات.
const Set<String> _kNonNegativeFields = {
  'products.quantity', 'products.avg_cost', 'products.sale_price',
  'sales.qty', 'sales.unit_price', 'sales.unit_cost', 'sales.revenue',
  // total_cost مش هنا: مردود الشراء بيتخزن بالسالب (الكمية خارجة)
  'stock_moves.unit_cost',
  'returns.qty', 'returns.unit_price', 'returns.unit_cost', 'returns.amount',
  'expenses.amount', 'stock_moves.target_qty',
};

const Set<String> _kDateFields = {'created_at', 'updated_at', 'due_date'};

int _textCapFor(String field) {
  switch (field) {
    case 'code':
    case 'source_code':
    case 'sync_id':
    case 'order_no':
    case 'local_id':
      return 64;
    case 'note':
    case 'reason':
      return 500;
    // الملاحظات: المفتاح قصير، ونص الملاحظة ووثيقة المحرر أطول بكتير من ٢٠٠
    case 'note_key':
      return 64;
    case 'plain_text':
      return 20000;
    case 'content':
      return 200000;
    case 'created_at':
    case 'updated_at':
    case 'due_date':
      return 40;
    default:
      return 200;
  }
}

String? _rowValueError(String table, Map row, int index) {
  final where = '${tableLabelAr(table)} (الصف ${index + 1})';
  final tooLate = DateTime.now().add(const Duration(minutes: 5));
  for (final cell in row.entries) {
    final field = '${cell.key}';
    final v = cell.value;
    if (v == null) {
      if (_kRequiredFields.contains('$table.$field')) return 'الملف فيه بيانات ناقصة في $where.';
      continue;
    }
    if (v is bool) continue;
    if (v is num) {
      final d = v.toDouble();
      // local_id بيتكتب بالميكروثانية (حوالي ١.٨e15) وبيسع في bigint — الحد الأعلى ليه أوسع
      final cap = field == 'local_id' ? 9.2e18 : 1e12;
      if (!d.isFinite || d.abs() > cap) return 'الملف فيه رقم غير منطقي في $where.';
      if (d < 0 && _kNonNegativeFields.contains('$table.$field')) return 'يحتوي الملف على رقم سالب غير منطقي في $where.';
      continue;
    }
    if (v is String) {
      if (v.length > _textCapFor(field)) return 'الملف فيه نص أطول من المسموح في $where.';
      for (final r in v.runes) {
        if (r < 0x20 && r != 0x09 && r != 0x0a && r != 0x0d) return 'الملف فيه نص فيه حروف غير مسموحة في $where.';
      }
      if ((field == 'created_at' || field == 'updated_at') && v.trim().isNotEmpty) {
        // تاريخ الحدث نفسه: مايعديش الخمس دقايق الجاية
        final t = DateTime.tryParse(v.trim());
        if (t == null || t.year < 2000 || t.isAfter(tooLate)) return 'يحتوي الملف على تاريخ غير منطقي في $where.';
      } else if (field == 'due_date' && v.trim().isNotEmpty) {
        // تاريخ الاستحقاق بطبيعته في المستقبل: بنتحقق من شكله بس
        final t = DateTime.tryParse(v.trim());
        if (t == null || t.year < 2000 || t.year > 2100) return 'يحتوي الملف على تاريخ غير منطقي في $where.';
      }
      if (v.trim().isEmpty && _kRequiredFields.contains('$table.$field')) return 'الملف فيه بيانات ناقصة في $where.';
      continue;
    }
    return 'الملف فيه قيمة غير مدعومة في $where.';
  }
  return null;
}

/// فحص قيم كل الصفوف قبل أي كتابة. بيرجع رسالة عربية للعرض، أو null لو الملف سليم.
String? backupValueError(Map<String, dynamic> data) {
  for (final table in kBackupTables) {
    final list = data[table];
    if (list is! List) continue;
    if (list.length > kTableMaxRows) return 'يحتوي الملف على صفوف أكثر من الحد المسموح في ${tableLabelAr(table)}.';
    for (var i = 0; i < list.length; i++) {
      final row = list[i];
      if (row is! Map) continue;
      final problem = _rowValueError(table, row, i);
      if (problem != null) return problem;
    }
  }
  return null;
}

/// بيرجع رسالة عربية لو الملف مرفوض، أو null لو سليم.
/// بيتحقق من الحجم والشكل والقيم قبل أي كتابة على قاعدة البيانات.
String? backupFileError(int bytes, Object? decoded) {
  if (bytes > kBackupMaxBytes) return 'الملف أكبر من الحد المسموح (٢٥ ميجابايت). اختر نسخة أصغر.';
  if (decoded is! Map) return 'الملف ليس نسخة احتياطية صالحة.';
  final data = <String, dynamic>{};
  for (final entry in decoded.entries) {
    if (entry.key is! String) return 'يحتوي الملف على مفاتيح غير صالحة.';
    data[entry.key as String] = entry.value;
  }
  if (data['app'] != 'MartIQ') return 'هذا الملف ليس نسخة احتياطية من MartIQ.';
  if (data['backupVersion'] != 1) return 'إصدار النسخة الاحتياطية غير مدعوم في النسخة الحالية من التطبيق.';
  for (final key in ['products', 'stock_moves', 'sales']) {
    if (data[key] is! List) return 'الملف ناقص أو تالف: لا توجد بيانات $key.';
  }
  var rows = 0;
  for (final table in kBackupTables) {
    final list = data[table];
    if (list == null) continue;
    if (list is! List) return 'الملف تالف: جزء $table ليس قائمة.';
    rows += list.length;
    if (rows > kBackupMaxRows) return 'يحتوي الملف على صفوف أكثر من الحد المسموح.';
    for (final row in list) {
      if (row is! Map) return 'الملف تالف: يوجد صف غير صالح في $table.';
      for (final cell in row.entries) {
        if (cell.key is! String) return 'الملف تالف: يوجد عمود غير صالح في $table.';
        final v = cell.value;
        if (v != null && v is! String && v is! num && v is! bool) {
          return 'الملف تالف: توجد قيمة غير مدعومة في $table.';
        }
      }
    }
  }
  // وبعد الشكل: القيم نفسها. صف واحد فيه رقم أو تاريخ مش منطقي بيرفض الملف كله.
  return backupValueError(data);
}

// ===== طبقة الحساب =====
// محلي قبل ذلك: الحساب وكلمة المرور محفوظين على الجهاز، والتطبيق بيفتح بدون إنترنت.
// التوصيل بسيرفر بعد ذلك بيحصل عن طريق AuthRepository (ServerAuthRepository تحت).

class ShopAccount {
  final String username;
  final String shopName;
  final String passwordHash;
  final String salt;
  final int iterations;
  const ShopAccount({required this.username, required this.shopName, required this.passwordHash, required this.salt, required this.iterations});
  Map<String, Object?> toJson() => {'username': username, 'shopName': shopName, 'hash': passwordHash, 'salt': salt, 'iterations': iterations};
  static ShopAccount? fromJson(Map<String, Object?> m) {
    final u = m['username'], n = m['shopName'], h = m['hash'], sa = m['salt'], it = m['iterations'];
    if (u is! String || n is! String || h is! String || sa is! String || it is! int) return null;
    return ShopAccount(username: u, shopName: n, passwordHash: h, salt: sa, iterations: it);
  }
  ShopAccount copyWith({String? shopName}) => ShopAccount(username: username, shopName: shopName ?? this.shopName, passwordHash: passwordHash, salt: salt, iterations: iterations);
}

String derivePasswordHash(String password, String salt, int iterations) {
  final hmac = Hmac(sha256, utf8.encode(password));
  var bytes = hmac.convert(utf8.encode(salt)).bytes;
  for (var i = 1; i < iterations; i++) {
    bytes = hmac.convert(bytes).bytes;
  }
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

bool sameHash(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

String newSalt() {
  final r = Random.secure();
  return List<int>.generate(16, (_) => r.nextInt(256)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

abstract class AuthRepository {
  Future<ShopAccount?> restore();
  Future<ShopAccount> signUp({required String username, required String shopName, required String password});
  Future<ShopAccount> signIn({required String username, required String password});
  Future<ShopAccount> updateShopName(ShopAccount account, String shopName);
}

class LocalAuthRepository implements AuthRepository {
  static const _key = 'account_v1';
  static const _iterations = 15000;

  @override
  Future<ShopAccount?> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return ShopAccount.fromJson(Map<String, Object?>.from(decoded));
    } catch (_) {}
    return null;
  }

  /// مسح الحساب المحفوظ على الجهاز (بيتنادى وقت الخروج).
  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }

  Future<void> _persist(ShopAccount account) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(account.toJson()));
  }

  @override
  Future<ShopAccount> signUp({required String username, required String shopName, required String password}) async {
    final salt = newSalt();
    final account = ShopAccount(username: username.trim(), shopName: shopName.trim(), passwordHash: derivePasswordHash(password, salt, _iterations), salt: salt, iterations: _iterations);
    await _persist(account);
    return account;
  }

  @override
  Future<ShopAccount> signIn({required String username, required String password}) async {
    final account = await restore();
    if (account == null) throw Exception('لا يوجد حساب محفوظ على الجهاز');
    if (account.username.toLowerCase() != username.trim().toLowerCase()) throw Exception('اسم المستخدم غير صحيح');
    final hash = derivePasswordHash(password, account.salt, account.iterations);
    if (!sameHash(hash, account.passwordHash)) throw Exception('كلمة المرور غير صحيحة');
    return account;
  }

  @override
  Future<ShopAccount> updateShopName(ShopAccount account, String shopName) async {
    final updated = account.copyWith(shopName: shopName.trim());
    await _persist(updated);
    return updated;
  }
}


class SupabaseAuthRepository implements AuthRepository {
  final LocalAuthRepository cache = LocalAuthRepository();

  static String emailFor(String username) {
    final v = username.trim().toLowerCase();
    return v.contains('@') ? v : '$v@martiq.app';
  }

  static String friendly(String message) {
    final m = message.toLowerCase();
    if (m.contains('invalid login credentials')) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
    if (m.contains('invalid format') || m.contains('unable to validate email')) return 'هذا البريد الإلكتروني غير صحيح، راجع كتابته';
    if (m.contains('email not confirmed')) return 'يجب تأكيد بريدك الإلكتروني قبل المتابعة';
    if (m.contains('database error saving new user')) return 'رفض الخادم إنشاء الحساب، حاول بعد قليل';
    if (m.contains('user already registered') || m.contains('already been registered')) return 'اسم المستخدم مستخدم بالفعل';
    if (m.contains('same_password') || m.contains('should be different from the old password') || m.contains('different from the old')) {
      return 'لا يمكن استخدام كلمة مرور قديمة';
    }
    if (m.contains('weak_password') || m.contains('weak password') || m.contains('password should be')) return 'كلمة المرور ضعيفة، اختر واحدة أقوى';
    if (m.contains('rate limit') || m.contains('too many')) return 'محاولات كثيرة، انتظر قليل ثم حاول مرة أخرى';
    return message;
  }

  @override
  Future<ShopAccount?> restore() => cache.restore();

  @override
  Future<ShopAccount> signUp({required String username, required String shopName, required String password}) async {
    // البريد الإلكتروني الحقيقي بيكون اتسجل قبل كده في AccountStore.signUp، فبنعمل الحساب المحلي بس
    if (cloudReady && !username.contains('@')) {
      try {
        await Supabase.instance.client.auth.signUp(
          email: emailFor(username),
          password: password,
          data: {'username': username.trim(), 'shop_name': shopName.trim()},
        );
      } on AuthException catch (e) {
        throw Exception(friendly(e.message));
      } catch (_) {
        // الشبكة وقعت: بنكمل بالحساب المحلي زي ما هو
      }
    }
    return cache.signUp(username: username, shopName: shopName, password: password);
  }

  @override
  Future<ShopAccount> signIn({required String username, required String password}) async {
    final local = await cache.restore();
    if (cloudReady) {
      try {
        await martiqSignIn(email: emailFor(username), password: password);
        final user = Supabase.instance.client.auth.currentUser;
        final meta = user?.userMetadata ?? const <String, dynamic>{};
        final metaUser = (meta['username'] as String?)?.trim();
        final metaShop = (meta['shop_name'] as String?)?.trim();
        final name = (metaUser != null && metaUser.isNotEmpty) ? metaUser : username.trim();
        final shop = (metaShop != null && metaShop.isNotEmpty) ? metaShop : (local?.shopName ?? name);
        if (local == null || local.username.toLowerCase() != name.toLowerCase()) {
          // أول مرة على الجهاز ده: بنعمل نسخة محلية بنفس بيانات الحساب عشان يشتغل أوفلاين
          return await cache.signUp(username: name, shopName: shop, password: password);
        }
        return local;
      } on AuthException catch (e) {
        throw Exception(friendly(e.message));
      } catch (_) {
        // الشبكة وقعت: بنكمل بالتحقق المحلي
      }
    }
    return cache.signIn(username: username, password: password);
  }

  @override
  Future<ShopAccount> updateShopName(ShopAccount account, String shopName) => cache.updateShopName(account, shopName);
}

// مكان التوصيل بالسيرفر لما يتقرر (مزامنة البيانات). دلوقتي بيرجع للمحلي عند أي فشل شبكة،
// فالتطبيق بيفضل شغال أوفلاين زي ما هو.
class ServerAuthRepository implements AuthRepository {
  final LocalAuthRepository fallback = LocalAuthRepository();
  @override
  Future<ShopAccount?> restore() => fallback.restore();
  @override
  Future<ShopAccount> signUp({required String username, required String shopName, required String password}) => fallback.signUp(username: username, shopName: shopName, password: password);
  @override
  Future<ShopAccount> signIn({required String username, required String password}) => fallback.signIn(username: username, password: password);
  @override
  Future<ShopAccount> updateShopName(ShopAccount account, String shopName) => fallback.updateShopName(account, shopName);
}

class AccountStore {
  AccountStore._();
  static final instance = AccountStore._();
  final AuthRepository _repo = SupabaseAuthRepository();
  ShopAccount? account;
  bool signedIn = false;
  bool isAdmin = false;
  /// آخر حالة أدمن معروفة من السيرفر ومحفوظة على الجهاز — بتخلي تاب مدير الحسابات ظاهر أوفلاين
  bool isAdminCached = false;
  bool get adminVisible => isAdmin || isAdminCached;
  bool isFrozen = false;
  bool isDeleted = false;
  /// الموديل الجديد: المخزون بيتحسب على السيرفر (profiles.stock_model = 'server').
  bool stockServer = false;
  /// لحظة التفعيل — أي بيعة/حركة أقدم منها مش بتتحسب على السيرفر.
  String stockEpoch = '';
  bool inviteBlocked = false;
  /// رسالة تظهر في شاشة الدخول لما الجلسة تتقفل من جهاز تاني
  String sessionRevokedNotice = '';
  String inviteReason = '';
  /// اتحققنا من حالة التفعيل خلاص؟ مفيش أي واجهة بيانات قبل ما دي تبقى true.
  bool inviteChecked = false;

  // ===== بوابة كود التفعيل — محفوظة على الجهاز عشان تشتغل أوفلاين =====
  /// كود التفعيل الحالي.
  String inviteCode = '';
  /// تاريخ التفعيل اللي جاي من السيرفر.
  DateTime? inviteBase;
  /// تاريخ انتهاء الصلاحية: اللي السيرفر رجّعه، وإلا التفعيل + ٣٠ يوم.
  DateTime? inviteExpiresAt;
  /// نفس تاريخ الانتهاء للعرض.
  DateTime? inviteValidUntil;
  /// أكبر وقت حائط اتوثقنا بيه على الجهاز — حماية من رجوع الساعة.
  DateTime? inviteTrustedAt;
  /// وقت آخر رد من السيرفر عن حالة التفعيل.
  DateTime? inviteServerAt;

  static const int inviteWindowDays = 30;

  /// الوقت الموثوق اللي بنحكم بيه: أكبر (ساعة الجهاز، آخر وقت مخزّن، آخر رد سيرفر).
  DateTime get inviteTrustedNow => trustedNowOf(stored: inviteTrustedAt, lastServer: inviteServerAt);

  /// الأيام الفاضلة (٠ = خلص) — بساعة الحائط، مش بعداد استخدام.
  int get inviteDaysLeft {
    final exp = inviteExpiresAt;
    if (exp == null) return 0;
    final left = exp.difference(inviteTrustedNow);
    if (left.inMilliseconds <= 0) return 0;
    return (left.inMilliseconds / Duration.millisecondsPerDay).ceil();
  }

  bool get inviteExpired => inviteExpiredAt(inviteExpiresAt, inviteTrustedNow);

  /// بنخزّن أكبر وقت شفناه (بيتنادى كل ٣٠ ثانية وعند أي رد سيرفر وعند الخروج من المقدمة).
  Future<void> _touchInviteTrusted() async {
    final now = inviteTrustedNow;
    final prev = inviteTrustedAt;
    if (prev != null && !now.isAfter(prev)) return;
    inviteTrustedAt = now;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('invite_trusted_at'), now.toIso8601String());
    } catch (_) {}
  }
  Timer? _inviteTimer;

  /// حفظ الوقت الموثوق (بتتنادى لما التطبيق يروح للخلفية).
  Future<void> persistInviteClock() => _touchInviteTrusted();

  /// الحالة المحفوظة على الجهاز — هي الحكم لما يكون مفيش نت.
  Future<void> loadInviteState() async {
    // مفيش حساب داخل: مفيش بوابة كود تفعيل خالص (بعد الخروج التطبيق يفتح على شاشة الدخول)
    if (!signedIn) {
      inviteBlocked = false;
      inviteReason = '';
      inviteChecked = true;
      _inviteTimer?.cancel();
      return;
    }
    // حساب الأدمن مستثنى نهائيًا من بوابة الكود (بأمر المالك) — حتى من غير نت
    if (adminVisible) {
      inviteBlocked = false;
      inviteReason = 'exempt';
      inviteChecked = true;
      _inviteTimer?.cancel();
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      inviteCode = prefs.getString(accountScopedKey('invite_code')) ?? inviteCode;
      final base = prefs.getString(accountScopedKey('invite_base'));
      if (base != null) inviteBase = DateTime.tryParse(base) ?? inviteBase;
      final exp = prefs.getString(accountScopedKey('invite_expires_at'));
      if (exp != null) inviteExpiresAt = DateTime.tryParse(exp) ?? inviteExpiresAt;
      final trusted = prefs.getString(accountScopedKey('invite_trusted_at'));
      if (trusted != null) inviteTrustedAt = DateTime.tryParse(trusted) ?? inviteTrustedAt;
      final srvAt = prefs.getString(accountScopedKey('invite_server_at'));
      if (srvAt != null) inviteServerAt = DateTime.tryParse(srvAt) ?? inviteServerAt;
      final until = prefs.getString(accountScopedKey('invite_valid_until'));
      if (until != null) inviteValidUntil = DateTime.tryParse(until) ?? inviteValidUntil;
      // ترحيل الموديل القديم (عداد وقت الاستخدام): الانتهاء = التفعيل + ٣٠ يوم، ومش أبعد من كده
      if (inviteExpiresAt == null && inviteBase != null) {
        inviteExpiresAt = inviteBase!.add(const Duration(days: inviteWindowDays));
      }
      if (inviteExpiresAt != null) inviteValidUntil = inviteExpiresAt;
      // fail-closed: حساب داخل ومفيش أي تاريخ انتهاء معروف على الجهاز (تثبيت جديد،
      // بيانات التطبيق اتمسحت، أو ملف التخزين المشفّر اتمسح) = مقفول لحد ما السيرفر يرد.
      if (inviteExpiresAt == null) {
        inviteBlocked = true;
        inviteReason = 'unknown';
      }
      await _touchInviteTrusted();
      final blocked = prefs.getBool(accountScopedKey('invite_blocked')) ?? false;
      final reason = prefs.getString(accountScopedKey('invite_reason')) ?? '';
      if (blocked) {
        inviteBlocked = true;
        if (reason.isNotEmpty) inviteReason = reason;
      } else if (inviteExpiresAt != null && inviteExpired) {
        // العداد وصل صفر → التطبيق ما بيفتحش، حتى من غير نت
        inviteBlocked = true;
        inviteReason = 'expired';
      }
      inviteChecked = true;
      await _touchInviteTrusted();
      _startInviteWatch();
    } catch (e) {
      logIt('MartIQ invite local state: $e');
    }
  }

  Future<void> _persistInviteState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('invite_code'), inviteCode);
      final base = inviteBase;
      if (base == null) { await prefs.remove(accountScopedKey('invite_base')); }
      else { await prefs.setString(accountScopedKey('invite_base'), base.toIso8601String()); }
      await prefs.remove(accountScopedKey('invite_elapsed_sec'));
      final exp = inviteExpiresAt;
      if (exp == null) { await prefs.remove(accountScopedKey('invite_expires_at')); }
      else { await prefs.setString(accountScopedKey('invite_expires_at'), exp.toIso8601String()); }
      final trusted = inviteTrustedAt;
      if (trusted == null) { await prefs.remove(accountScopedKey('invite_trusted_at')); }
      else { await prefs.setString(accountScopedKey('invite_trusted_at'), trusted.toIso8601String()); }
      final srvAt = inviteServerAt;
      if (srvAt == null) { await prefs.remove(accountScopedKey('invite_server_at')); }
      else { await prefs.setString(accountScopedKey('invite_server_at'), srvAt.toIso8601String()); }
      final until = inviteValidUntil;
      if (until == null) { await prefs.remove(accountScopedKey('invite_valid_until')); }
      else { await prefs.setString(accountScopedKey('invite_valid_until'), until.toIso8601String()); }
      await prefs.setBool(accountScopedKey('invite_blocked'), inviteBlocked);
      await prefs.setString(accountScopedKey('invite_reason'), inviteReason);
    } catch (e) {
      logIt('MartIQ invite persist: $e');
    }
  }

  /// مراقبة الصلاحية بالساعة: أول ما وقت الانتهاء يعدّي بنقفل التطبيق في الحال.
  /// إيقاف مؤقت مراقبة التفعيل (بيستخدموه التستات عشان ما يفضلش مؤقت شغال).
  void stopInviteWatch() { _inviteTimer?.cancel(); _inviteTimer = null; }

  void _startInviteWatch() {
    _inviteTimer?.cancel();
    if (adminVisible) return;
    if (inviteExpiresAt == null) return;
    _inviteTimer = Timer.periodic(const Duration(seconds: 30), (t) async {
      await _touchInviteTrusted();
      if (!inviteExpired) return;
      t.cancel();
      if (!inviteBlocked) {
        inviteBlocked = true;
        inviteReason = 'expired';
        await _persistInviteState();
        _bump();
      }
    });
  }
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  void _bump() { revision.value++; }
  void bumpRevision() => _bump();

  // حالة تأكيد البريد الإلكتروني: لما التسجيل يحتاج كود ٦ أرقام
  bool pendingEmail = false;
  String pendingEmailAddress = '';
  /// رسالة السيرفر بعد التسجيل (نص واحد ما بيفصحش إن الإيميل مسجل ولا لأ).
  String pendingSignupMessage = '';
  String _pendingPassword = '';
  String _pendingShop = '';

  String _sessionEmail = '';
  String sessionNotice = '';
  String get sessionKey => _sessionEmail;

  /// قراءة محلية بس — صفر شبكة، عشان التطبيق يفتح على طول.
  Future<void> loadLocal() async {
    account = await _repo.restore();
    final prefs = await SharedPreferences.getInstance();
    _sessionEmail = prefs.getString('session_email') ?? '';
    signedIn = _sessionEmail.isNotEmpty;
    // آخر حالة أدمن معروفة على الجهاز: التاب يفضل ظاهر حتى من غير نت
    isAdminCached = prefs.getBool(accountScopedKey('is_admin')) ?? false;
    stockServer = prefs.getBool(accountScopedKey('stock_server')) ?? false;
    codes4Only.value = prefs.getBool(accountScopedKey('codes4_only')) ?? false;
    try { currencySymbol.value = prefs.getString(accountScopedKey('currency')) ?? 'ج.م'; } catch (_) {}
    if (!signedIn) return;
    if (account == null) {
      account = ShopAccount(username: _sessionEmail, shopName: _sessionEmail, passwordHash: '', salt: '', iterations: 1);
    }
    // بوابة التفعيل: الحالة المحفوظة بتتحمل قبل أي حاجة، عشان القفل يشتغل من غير نت
    await loadInviteState();
  }

  Future<void> _rememberSession() async {
    final live = cloudReady ? (Supabase.instance.client.auth.currentUser?.email ?? '') : '';
    final email = live.isNotEmpty ? live.trim() : (account?.username ?? '');
    if (email.isEmpty) return;
    _sessionEmail = email;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('session_email', email);
  }

  /// بعد ما السحابة تبقى جاهزة: تأكيد الجلسة وقراءة is_admin — كله في الخلفية.
  Future<void> afterCloudReady() async {
    if (!cloudReady) return;
    // فحص الجلسة قبل أي شغل بيانات
    if (!await verifySessionAlive()) return;
    try {
      final auth = Supabase.instance.client.auth;
      final user = auth.currentUser;
      if (user == null) {
        signedIn = false;
        isAdmin = false;
        isFrozen = false;
        isDeleted = false;
        sessionNotice = 'انتهت الجلسة. يُرجى تسجيل الدخول مرة أخرى.';
        _sessionEmail = '';
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('session_email');
        return;
      }
      final meta = user.userMetadata ?? const <String, dynamic>{};
      final metaShop = (meta['shop_name'] as String?)?.trim();
      final email = (user.email ?? '').trim();
      final local = account;
      if (local == null || local.username.toLowerCase() != email.toLowerCase()) {
        account = ShopAccount(username: email, shopName: (metaShop != null && metaShop.isNotEmpty) ? metaShop : email, passwordHash: '', salt: '', iterations: 1);
      } else if (metaShop != null && metaShop.isNotEmpty) {
        account = ShopAccount(username: local.username, shopName: metaShop, passwordHash: local.passwordHash, salt: local.salt, iterations: local.iterations);
      }
      SyncService.paused = false;
    signedIn = true;
    await _rememberSession();
      sessionNotice = '';
      _sessionEmail = email;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('session_email', email);
      logIt('MartIQ session restored');
      await refreshProfile();
    } catch (e) {
      logIt('MartIQ session restore failed: $e');
    }
  }

  /// المسار القديم: محلي بعدين سحابة.
  Future<void> load() async {
    await loadLocal();
    await afterCloudReady();
  }

  /// نداء دالة التسجيل على السيرفر. بترجع الحالة والرد كامل.
  Future<Map<String, Object?>> _signupRequest({required String email, required String password, required String shopName, String? inviteCode}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client
          .postUrl(Uri.parse('$supabaseUrl/functions/v1/auth-signup'))
          .timeout(const Duration(seconds: 15));
      req.headers.set('apikey', supabaseAnonKey);
      req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
      final body = <String, Object?>{
        'email': email,
        'password': password,
        'shop_name': shopName,
        'username': email.split('@').first,
      };
      final code = (inviteCode ?? '').trim();
      if (code.isNotEmpty) body['invite_code'] = code;
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(seconds: 25));
      final text = await utf8.decoder.bind(res).join();
      final out = <String, Object?>{'status': res.statusCode};
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) decoded.forEach((k, v) => out['$k'] = v);
      } catch (_) {/* رد غير JSON: بنكتفي بالحالة */}
      return out;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> signUp({required String email, required String shopName, required String password, String? inviteCode}) async {
    pendingEmail = false;
    if (cloudReady) {
      // التسجيل بقى عن طريق دالة السيرفر: ردها واحد مهما كان الإيميل مسجل ولا لأ،
      // فمفيش أي طريقة نعرف بيها من التطبيق إن الإيميل موجود.
      final res = await _signupRequest(
        email: email.trim(),
        password: password,
        shopName: shopName.trim(),
        inviteCode: inviteCode,
      );
      final status = res['status'] is int ? res['status'] as int : 0;
      final message = '${res['message'] ?? ''}'.trim();
      if (status == 200 && res['ok'] == true) {
        // لازم تأكيد الإيميل بالكود اللي وصله
        pendingSignupMessage = message;
        pendingEmail = true;
        pendingEmailAddress = email.trim();
        _pendingPassword = password;
        _pendingShop = shopName.trim();
        return;
      }
      if (status == 400) throw Exception(message.isEmpty ? kGenericError : message);
      if (status == 429 || status == 503) throw Exception(message.isEmpty ? 'أعد المحاولة بعد قليل' : message);
      throw Exception(kGenericError);
    }
    account = await _repo.signUp(username: email.trim(), shopName: shopName.trim(), password: password);
    SyncService.paused = false;
    signedIn = true;
    await _rememberSession();
  }

  Future<void> confirmCode(String code) async {
    await Supabase.instance.client.auth.verifyOTP(
      email: pendingEmailAddress,
      token: code.trim(),
      type: OtpType.signup,
    );
    account = await _repo.signUp(username: pendingEmailAddress, shopName: _pendingShop.isEmpty ? pendingEmailAddress : _pendingShop, password: _pendingPassword);
    SyncService.paused = false;
    signedIn = true;
    await _rememberSession();
    pendingEmail = false;
    _pendingPassword = '';
    await refreshProfile();
  }

  Future<void> resendCode() async {
    final refusal = await _authSend(pendingEmailAddress, 'signup_resend');
    if (refusal != null) throw refusal;
  }

  Future<void> signIn({required String email, required String password}) async {
    pendingEmail = false;
    if (cloudReady) {
      try {
        await martiqSignIn(email: email.trim(), password: password);
        final user = Supabase.instance.client.auth.currentUser;
        final meta = user?.userMetadata ?? const <String, dynamic>{};
        final metaShop = (meta['shop_name'] as String?)?.trim();
        final shop = (metaShop != null && metaShop.isNotEmpty) ? metaShop : (account?.shopName ?? email.trim());
        final local = await _repo.restore();
        if (local == null || local.username.toLowerCase() != email.trim().toLowerCase()) {
          account = await _repo.signUp(username: email.trim(), shopName: shop, password: password);
        } else {
          account = local;
        }
        SyncService.paused = false;
    signedIn = true;
    await _rememberSession();
        await refreshProfile();
        return;
      } on AuthException catch (e) {
        final m = e.message.toLowerCase();
        if (m.contains('invalid refresh token') || m.contains('refresh token not found') || m.contains('session_not_found') || m.contains('jwt expired')) {
          pendingEmail = false;
          signedIn = false;
          throw Exception('انتهت الجلسة. يُرجى تسجيل الدخول مرة أخرى');
        }
        if (m.contains('email not confirmed')) {
          pendingEmail = true;
          pendingEmailAddress = email.trim();
          _pendingPassword = password;
          _pendingShop = '';
          try {
            await _authSend(email.trim(), 'signup_resend');
          } catch (_) {
            // لو الإرسال فشل (حد البريد الإلكترونيات) الزرار «إعادة إرسال الكود» موجود في الشاشة
          }
          return;
        }
        throw Exception(SupabaseAuthRepository.friendly(e.message));
      } catch (e) {
        // الدخول أول مرة محتاج نت: مفيش دخول محلي بدل السحابة
        throw Exception(friendlyError(e));
      }
    }
    // مفيش سحابة دلوقتي: بنحاول نرفعها قبل أي تحقق محلي.
    // التحقق المحلي بيتقارن بحساب قديم محفوظ، وده اللي كان بيطلع «اسم المستخدم غير صحيح»
    // بعد الخروج من حساب تاني — فمابنستخدمهوش إلا لو النت نفسه مش موجود.
    final up = await ensureCloud(sync: false);
    if (up) {
      try {
        await martiqSignIn(email: email.trim(), password: password);
        final user = Supabase.instance.client.auth.currentUser;
        final meta = user?.userMetadata ?? const <String, dynamic>{};
        final metaShop = (meta['shop_name'] as String?)?.trim();
        final shop = (metaShop != null && metaShop.isNotEmpty) ? metaShop : email.trim();
        account = await _repo.signUp(username: email.trim(), shopName: shop, password: password);
        SyncService.paused = false;
    signedIn = true;
        await _rememberSession();
        await refreshProfile();
        return;
      } on AuthException catch (e) {
        // كود السيرفر هو الحكم: بيانات غلط ≠ جلسة منتهية ≠ مشكلة شبكة
        logIt('MartIQ login rejected: status=${e.statusCode} code=${e.code} msg=${e.message}');
        throw Exception(SupabaseAuthRepository.friendly(e.message));
      } catch (e) {
        logIt('MartIQ login call failed: $e');
        throw Exception(friendlyError(e));
      }
    }
    // أوفلاين حقيقي: تحقق محلي، وبرسالة تخص الاتصال مش اسم المستخدم
    final localAccount = await _repo.restore();
    if (localAccount == null) throw Exception('تحتاج اتصال بالإنترنت لتسجيل الدخول على هذا الجهاز لأول مرة');
    account = await _repo.signIn(username: email.trim(), password: password);
    SyncService.paused = false;
    signedIn = true;
    await _rememberSession();
  }

  /// بيرسل إيميل من دالة auth-send بدل مسارات GoTrue المباشرة.
  /// بيرجع null لو السيرفر قبل، أو سبب الرفض بالعربي لو اترفض.
  Future<AuthSendRefused?> _authSend(String email, String kind) async {
    if (!cloudReady) return const AuthSendRefused('تحتاج اتصال بالإنترنت');
    try {
      final res = await Supabase.instance.client.functions
          .invoke('auth-send', body: {'email': email.trim(), 'kind': kind})
          .timeout(const Duration(seconds: 15));
      final data = res.data;
      if (data is Map && data['ok'] == false) {
        final m = '${data['message'] ?? ''}'.trim();
        return AuthSendRefused(m.isEmpty ? kGenericError : m);
      }
      return null;
    } on FunctionException catch (e) {
      logIt('MartIQ auth-send $kind: status=${e.status} details=${e.details}');
      final d = e.details;
      final m = (d is Map) ? '${d['message'] ?? ''}'.trim() : '';
      // 429: نبعد الزرار شوية. مدة الانتظار اللي السيرفر بيبعتها في هيدر مش بتوصل من SDK،
      // فبنستخدم دقيقة، والرسالة نفسها بتقول للمستخدم يستنى.
      if (e.status == 429) return AuthSendRefused(m.isEmpty ? 'محاولات كثيرة، انتظر قليل ثم حاول مرة أخرى' : m, 60);
      if (e.status == 503) return AuthSendRefused(m.isEmpty ? 'الخادم مشغول الآن، أعد المحاولة بعد دقيقة' : m);
      if (e.status == 400 || e.status == 405) {
        // مشكلة في التطبيق نفسه: مفيش شاشة كود، بنعرض السبب وبس
        return AuthSendRefused(m.isEmpty ? kGenericError : m);
      }
      return AuthSendRefused(m.isEmpty ? kGenericError : m);
    } catch (e) {
      return AuthSendRefused(friendlyError(e));
    }
  }

  Future<void> resetPassword(String email) async {
    final refusal = await _authSend(email, 'recovery');
    if (refusal != null) throw refusal;
  }

  /// كود استعادة كلمة المرور (نفس نمط كود التسجيل).
  Future<void> verifyRecoveryCode(String email, String code) async {
    if (!cloudReady) throw Exception('استعادة كلمة المرور تحتاج اتصال بالإنترنت');
    try {
      await Supabase.instance.client.auth.verifyOTP(type: OtpType.recovery, email: email.trim(), token: code.trim());
    } on AuthException catch (e) {
      throw Exception(SupabaseAuthRepository.friendly(e.message));
    } catch (e) {
      throw Exception(friendlyError(e));
    }
  }

  /// إشعار بيتعرض في شاشة الكود بعد ما جلسة الاستعادة تبقى مش صالحة.
  static String recoveryNotice = '';

  /// تغيير كلمة المرور بيمر على دالة auth-password بجلسة الاستعادة،
  /// عشان كلمة مرور ظهرت في تسريبات ماتعديش من هنا كمان.
  Future<void> setNewPassword(String password) async {
    if (!cloudReady) throw const AuthSendRefused('تحتاج اتصال بالإنترنت لتغيير كلمة المرور');
    try {
      final res = await Supabase.instance.client.functions
          .invoke('auth-password', body: {'password': password})
          .timeout(const Duration(seconds: 15));
      final data = res.data;
      if (data is Map && data['ok'] == false) {
        final m = '${data['message'] ?? ''}'.trim();
        throw AuthSendRefused(m.isEmpty ? kGenericError : m, 0, '${data['code'] ?? ''}');
      }
    } on AuthSendRefused {
      rethrow;
    } on FunctionException catch (e) {
      logIt('MartIQ auth-password: status=${e.status} details=${e.details}');
      final d = e.details;
      final m = (d is Map) ? '${d['message'] ?? ''}'.trim() : '';
      final code = (d is Map) ? '${d['code'] ?? ''}'.trim() : '';
      if (e.status == 401) throw AuthSendRefused(m.isEmpty ? 'انتهت الجلسة. اطلب كود استعادة جديدًا وأعد المحاولة.' : m, 0, 'invalid_session');
      if (e.status == 429) throw AuthSendRefused(m.isEmpty ? 'الخادم مشغول الآن. أعد المحاولة بعد دقيقة.' : m, 60, code);
      if (e.status == 503) throw AuthSendRefused(m.isEmpty ? 'الخادم مشغول الآن. أعد المحاولة بعد دقيقة.' : m, 0, code);
      throw AuthSendRefused(m.isEmpty ? kGenericError : m, 0, code);
    } catch (e) {
      throw AuthSendRefused(friendlyError(e));
    }
  }

  /// حالة كود التفعيل بتتسأل السيرفر في كل فتحة — مش بنحفظ نتيجة «سليم» على الجهاز.
  Future<void>? _inviteRun;

  /// نداء واحد بس في الهوا — أي طالب تاني بيستنى نفس النتيجة.
  Future<void> checkInvite() {
    final run = _inviteRun;
    if (run != null) return run;
    final f = _checkInviteOnce().whenComplete(() { _inviteRun = null; });
    _inviteRun = f;
    return f;
  }

  Future<void> _checkInviteOnce() async {
    // مفيش حساب داخل: مفيش فحص تفعيل خالص
    if (!signedIn) { inviteBlocked = false; inviteReason = ''; inviteChecked = true; return; }
    // الأدمن مستثنى نهائيًا: مفيش سؤال للسيرفر ومفيش قفل
    if (adminVisible) { inviteBlocked = false; inviteReason = 'exempt'; inviteChecked = true; return; }
    if (!cloudReady) { await loadInviteState(); return; }
    try {
      if (Supabase.instance.client.auth.currentUser == null) { inviteChecked = true; return; }
      // دالة واحدة بس (v2). مفيش رجوع للنسخة القديمة: لو فشلت أو رجعت رد ناقص،
      // الحكم يبقى للمحفوظ على الجهاز (fail-closed) ومش بنخترع تاريخ انتهاء.
      final Object? res = await Supabase.instance.client.rpc('my_invite_status_v2').timeout(const Duration(seconds: 12));
      final d = decideInviteFromServer(res, fallbackCode: inviteCode);
      if (d.incomplete) {
        // رد ناقص، أو «سليم» من غير تاريخ انتهاء: نقفل بدل ما نخترع تاريخ
        logIt('MartIQ invite status: incomplete answer, failing closed');
        inviteBlocked = true;
        inviteReason = 'unknown';
        inviteChecked = true;
        await _persistInviteState();
        return;
      }
      // ساعة السيرفر هي المرجع بدل ساعة الجهاز: تصحيح تلقائي لو ساعة الجهاز اتقدّمت
      if (d.serverNow != null) inviteServerAt = d.serverNow;
      inviteExpiresAt = d.expiresAt;
      inviteValidUntil = d.expiresAt;
      if (!d.blocked && d.expiresAt != null) inviteBase = d.expiresAt!.subtract(const Duration(days: inviteWindowDays));
      inviteBlocked = d.blocked;
      inviteReason = d.reason;
      if (d.code.isNotEmpty) inviteCode = d.code;
      inviteChecked = true;
      await _touchInviteTrusted();
      await _persistInviteState();
      _startInviteWatch();
    } catch (e) {
      // مفيش نت: الحكم بالحالة المحفوظة — الموقوف أو اللي عداده خلص ما بيدخلش
      logIt('MartIQ invite status: $e');
      await loadInviteState();
    } finally {
      inviteChecked = true;
    }
  }

  /// بيتأكد من حالة التفعيل مرة واحدة قبل أي واجهة أو مزامنة.
  Future<void> ensureInviteChecked() async {
    if (inviteChecked || !signedIn) return;
    await checkInvite();
  }

  /// إعادة فحص كود التفعيل: بعد الرجوع للتطبيق أو بعد أي مزامنة.
  Future<void> recheckInvite() async {
    if (!signedIn || !cloudReady) return;
    try {
      if (Supabase.instance.client.auth.currentSession == null) return;
    } catch (_) {
      return;
    }
    final before = inviteBlocked;
    await checkInvite();
    if (inviteBlocked != before) _bump();
  }

  /// الجلسة لسه موجودة؟ لو اتمسحت من تحتنا، بنرجع لشاشة الدخول.
  Future<void> ensureSessionAlive() async {
    if (!cloudReady || !signedIn) return;
    try {
      if (Supabase.instance.client.auth.currentSession == null) await signOut();
    } catch (_) {}
  }

  /// بيراقب الجلسة: لو السيرفر قال إنها انتهت، بنخرج ونرجع لشاشة الدخول
  /// بدل ما أي شاشة تفضل تعرض «تعذر التحميل».
  void watchAuthState() {
    if (_authWatching || !cloudReady) return;
    _authWatching = true;
    try {
      Supabase.instance.client.auth.onAuthStateChange.listen((state) {
        if (!signedIn) return;
        if (state.event == AuthChangeEvent.signedOut) {
          signOut();
        }
      });
    } catch (e) {
      logIt('MartIQ auth watch: $e');
    }
  }

  bool _authWatching = false;

  /// الجلسة انتهت (401 / JWT): خروج نضيف وترجيع المستخدم لشاشة الدخول.
  /// تجديد التوكن بالـrefresh token الحالي. بيرمي لو التجديد نفسه فشل.
  static Future<void> _refreshSession() async {
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession == null) throw Exception('no session');
    await auth.refreshSession().timeout(const Duration(seconds: 20));
    if (auth.currentSession == null) throw Exception('refresh returned no session');
  }

  /// الرجوع من الخلفية: التوكن غالبًا منتهي لأن التجديد التلقائي بيقف في
  /// الخلفية. بنجدد الأول قبل أي فحص، والفشل هنا مالوش أي أثر على الجلسة.
  Future<void> refreshOnResume() async {
    if (!cloudReady || !signedIn) return;
    try {
      final s = Supabase.instance.client.auth.currentSession;
      if (s == null) return;
      final exp = s.expiresAt;
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (exp == null || exp - nowSec < 60) await _refreshSession();
    } catch (e) {
      logIt('MartIQ resume refresh: $e');
    }
  }

  Future<bool> handleExpiredSession(Object e) async {
    if (!_looksExpired(e)) return false;
    if (!signedIn) return true;
    // قبل ما نطرد المستخدم: نجرب نجدد التوكن. فشل الشبكة مش جلسة منتهية،
    // والخروج بيحصل بس لما الـrefresh token نفسه يترفض.
    final outcome = await decideSessionOutcome(
      error: e,
      refresh: _refreshSession,
      isNetworkError: SyncService.isNetworkError,
    );
    if (outcome == SessionOutcome.keep) return false;
    logIt('MartIQ session expired: $e');
    try { await signOut(); } catch (_) {}
    return true;
  }

  /// فحص صريح للجلسة: نداء خفيف ما بينجحش غير لو الجلسة حية.
  /// السيرفر بيرجع قوايم فاضية للجلسة الميتة (RLS بتخفي الصفوف بدل ما ترمي خطأ)،
  /// فمش بنعتمد على شكل البيانات — بنسأل على المستخدم نفسه.
  Future<bool> verifySessionAlive() async {
    if (!cloudReady || !signedIn) return true;
    try {
      final auth = Supabase.instance.client.auth;
      final user = auth.currentUser;
      if (user == null) { await _endDeadSession(); return false; }
      // (٠) فحص مباشر: الجلسة دي لسه هي الجلسة الحالية على السيرفر؟
      // مش بنعمله وحساب كود تفعيله متوقف: الردود بتبقى ناقصة ومش دليل على جلسة ميتة.
      if (!inviteBlocked && !await sessionAliveOnServer()) { await _endDeadSession(); return false; }
      // (أ) getUser مابيجددش التوكن، فلو التوكن منتهي أو قرب يخلص بنجدده الأول.
      final sess = auth.currentSession;
      final exp = sess?.expiresAt;
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if (sess != null && (exp == null || exp - nowSec < 60)) {
        try {
          await _refreshSession();
        } catch (e) {
          if (!SyncService.isNetworkError(e)) { await _endDeadSession(); return false; }
          return true; // شبكة: مفيش حكم على الجلسة
        }
      }
      final got = await auth.getUser().timeout(const Duration(seconds: 12));
      if (got.user == null) { await _endDeadSession(); return false; }
      // علامة إضافية: صف الحساب نفسه — بيتحسب بس لو كان موجود قبل كده
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool(accountScopedKey('profile_seen')) ?? false;
      if (seen) {
        final row = await Supabase.instance.client.from('profiles').select('user_id').eq('user_id', user.id).maybeSingle().timeout(const Duration(seconds: 12));
        if (row == null) { await _endDeadSession(); return false; }
      }
      return true;
    } catch (e) {
      if (await handleExpiredSession(e)) return false;
      // مشكلة نت مش جلسة: مش بنطرد حد
      return true;
    }
  }

  Future<void> _endDeadSession() async {
    if (!signedIn) return;
    // الحساب المتوقف تفعيله مش جلسة ميتة: شاشة كود التفعيل تفضل زي ما هي.
    if (inviteBlocked) {
      logIt('MartIQ session: dead-session check ignored while invite gate is up');
      return;
    }
    logIt('MartIQ session: server says the session is gone');
    // خروج برسالة واضحة بدل الخروج الصامت
    sessionRevokedNotice = 'انتهت جلستك على الخادم. يُرجى تسجيل الدخول مرة أخرى.';
    try { await signOut(); } catch (_) {}
  }

  /// قفل التطبيق على بوابة كود التفعيل، والصفوف بتفضل dirty لحد ما الوصول يرجع.
  Future<void> blockForInviteAccess() async {
    if (inviteBlocked && inviteReason == 'access') return;
    inviteBlocked = true;
    inviteReason = 'access';
    inviteChecked = true;
    await _persistInviteState();
    // القفل بيبان كشاشة كود التفعيل الكاملة، مش كرسالة فوق التطبيق
    _bump();
  }

  static bool _looksExpired(Object e) {
    final m = '$e'.toLowerCase();
    return m.contains('pgrst301') || m.contains('jwt expired') || m.contains('invalid jwt') ||
        m.contains('not authenticated') || m.contains('invalid claim') || m.contains('jwtexception') ||
        m.contains('401') || m.contains('token is expired') ||
        // بوابة الجلسات على السيرفر: التوكن بتاع جلسة اتقفلت
        m.contains('session_revoked') || m.contains('session revoked') || m.contains('session not found') ||
        m.contains('session has been') || m.contains('session_gate') || m.contains('انتهت الجلسة');
  }

  /// أي طلب بيانات اترفض بسبب الصلاحيات: نعيد الفحص على طول.
  void notePermissionError(Object? e) {
    if (e != null && _looksExpired(e)) { handleExpiredSession(e); return; }
    final raw = '${e ?? ''}'.toLowerCase();
    if (raw.contains('403') || raw.contains('42501') || raw.contains('row-level security')) {
      // ممكن تكون بوابة الجلسات: بنسأل السيرفر بدل ما نخمن من الرسالة
      verifySessionAlive();
    }
    final m = '$e'.toLowerCase();
    if (m.contains('permission denied') || m.contains('42501') || m.contains('row-level security') || m.contains('jwt expired')) {
      recheckInvite();
    }
  }

  /// سبب الرفض زي ما السيرفر قاله. كلام الاتصال بيتقال بس لو الشبكة واقعة فعلاً.
  static String inviteErrorText(Object e) {
    final low = '$e'.toLowerCase();
    final net = e is TimeoutException ||
        e is SocketException ||
        e is HandshakeException ||
        e is TlsException ||
        e is HttpException ||
        e is FunctionsFetchException ||
        low.contains('socketexception') ||
        low.contains('clientexception') ||
        low.contains('handshakeexception') ||
        low.contains('failed host lookup') ||
        low.contains('connection refused') ||
        low.contains('connection reset') ||
        low.contains('connection closed') ||
        low.contains('network is unreachable') ||
        low.contains('no address associated') ||
        low.contains('xmlhttprequest error') ||
        low.contains('timed out') ||
        low.contains('timeout');
    if (low.contains('not initialized') || low.contains('supabase') || low.contains('assertion')) {
      return 'تحتاج اتصالًا بالإنترنت للتحقق من الكود';
    }
    if (net) return 'تحتاج اتصالًا بالإنترنت للتحقق من الكود';
    var reason = '';
    var code = '';
    if (e is PostgrestException) {
      reason = '${e.message}'.trim();
      code = '${e.code ?? ''}'.trim();
    } else if (e is FunctionException) {
      final d = e.details;
      if (d is Map) {
        reason = '${d['reason'] ?? d['message'] ?? d['message_ar'] ?? ''}'.trim();
      } else if (d != null) {
        reason = '$d'.trim();
      }
      if (reason.isEmpty) reason = '${e.reasonPhrase ?? ''}'.trim();
      code = e.status > 0 ? '${e.status}' : '';
    } else if (e is AuthException) {
      reason = '${e.message}'.trim();
      code = '${e.statusCode ?? e.code ?? ''}'.trim();
    }
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(reason)) return reason;
    if (code.isNotEmpty) return 'تعذر قبول الكود [$code]';
    return 'تعذر قبول الكود الآن';
  }

  Future<String?> claimNewInvite(String code) async {
    try {
      // أي محاولة تفعيل لازم توصل للسيرفر فعلًا: نهيّئ الاتصال الأول،
      // ولو مفيش اتصال نقول السبب الحقيقي بدل رفض عام فوري.
      final ready = await ensureCloud(sync: false);
      if (!ready || !cloudReady) return 'تحتاج اتصالًا بالإنترنت للتحقق من الكود';
      final res = await Supabase.instance.client.rpc('claim_new_invite', params: {'p_code': code.trim()}).timeout(const Duration(seconds: 20));
      if (res is! Map) {
        // رد مش متوقع من السيرفر: مايتحسبش قبول
        logIt('MartIQ claim invite: unexpected body ${res.runtimeType}');
        return 'تعذر قبول الكود الآن';
      }
      var ok = true;
      var reason = '';
      final v = res['ok'] ?? res['valid'] ?? res['success'];
      if (v is bool) ok = v;
      reason = '${res['reason'] ?? res['message'] ?? ''}'.trim();
      if (!ok) {
        final ar = RegExp(r'[\u0600-\u06FF]').hasMatch(reason);
        return ar ? reason : 'هذا الكود غير صالح';
      }
      inviteBlocked = false;
      inviteReason = '';
      final c = code.trim();
      if (c.isNotEmpty) inviteCode = c;
      // التفعيل من السيرفر لو رجّعه، وإلا دلوقتي. والانتهاء من السيرفر لو رجّعه.
      var activated = DateTime.now();
      final rawAct = res['activated_at'] ?? res['granted_at'] ?? res['starts_at'];
      final parsedAct = rawAct == null ? null : DateTime.tryParse('$rawAct');
      if (parsedAct != null) activated = parsedAct.toLocal();
      DateTime? serverExp;
      final rawExp = res['valid_until'] ?? res['expires_at'] ?? res['expires'];
      final parsedExp = rawExp == null ? null : DateTime.tryParse('$rawExp');
      if (parsedExp != null) serverExp = parsedExp.toLocal();
      inviteBase = activated;
      inviteExpiresAt = serverExp ?? activated.add(const Duration(days: inviteWindowDays));
      inviteValidUntil = inviteExpiresAt;
      inviteServerAt = DateTime.now();
      inviteTrustedAt = DateTime.now();
      await _persistInviteState();
      _startInviteWatch();
      _bump();
      return null;
    } catch (e) {
      logIt('MartIQ claim invite: $e');
      return inviteErrorText(e);
    }
  }

  /// بيتأكد من كود التفعيل قبل التسجيل، ويرجع رسالة السيرفر بالعربي.
  Future<Map<String, dynamic>> validateInvite(String code) async {
    if (code.trim().isEmpty) return {'valid': false, 'message_ar': 'اكتب كود التفعيل'};
    if (!cloudReady) return {'valid': false, 'message_ar': 'تحتاج اتصال بالإنترنت للتأكد من الكود'};
    try {
      final res = await Supabase.instance.client.rpc('validate_invite', params: {'p_code': code.trim()}).timeout(const Duration(seconds: 15));
      if (res is! Map) {
        // رد مش متوقع من السيرفر: مايتحسبش كود سليم
        logIt('MartIQ validate invite: unexpected body ${res.runtimeType}');
        return {'valid': false, 'message_ar': 'تعذر التحقق من الكود الآن'};
      }
      final map = Map<String, dynamic>.from(res);
      final msg = '${map['message_ar'] ?? ''}'.trim();
      return {'valid': map['valid'] == true, 'message_ar': msg, 'remaining': map['remaining']};
    } catch (e) {
      logIt('MartIQ validate invite: $e');
      return {'valid': false, 'message_ar': inviteErrorText(e)};
    }
  }

  /// بيحجز الكود للإيميل ده قبل إنشاء الحساب، وبيرجع التوكن اللي بيمشي مع التسجيل.
  Future<Map<String, dynamic>> redeemInvite(String code, String email) async {
    try {
      final res = await Supabase.instance.client.rpc('redeem_invite', params: {'p_code': code.trim(), 'p_email': email.trim()}).timeout(const Duration(seconds: 20));
      final map = (res is Map) ? Map<String, dynamic>.from(res) : <String, dynamic>{};
      final reason = '${map['reason'] ?? ''}'.trim();
      final arabic = RegExp(r'[\u0600-\u06FF]').hasMatch(reason) ? reason : '';
      return {'ok': map['ok'] == true, 'reason': arabic, 'claim_token': map['claim_token']};
    } catch (e) {
      logIt('MartIQ redeem invite: $e');
      return {'ok': false, 'reason': 'لا يمكن استخدام الكود الآن، حاول مرة أخرى'};
    }
  }

  Future<void> refreshProfile() async {
    // آخر حالة معروفة للحساب من الجهاز — عشان الأدمن يفضل أدمن وهو أوفلاين
    try {
      final prefs = await SharedPreferences.getInstance();
      isAdmin = false; // مفيش اعتماد على فلاج محفوظ: الأدمن بيتأكد من الخادم كل مرة
      // لكن آخر حالة معروفة بتفضل على الجهاز عشان التاب ما يختفيش أوفلاين
      isAdminCached = prefs.getBool(accountScopedKey('is_admin')) ?? isAdminCached;
      isFrozen = prefs.getBool(accountScopedKey('is_frozen')) ?? false;
      isDeleted = prefs.getBool(accountScopedKey('is_deleted')) ?? false;
    } catch (_) {
      isAdmin = false;
      isFrozen = false;
      isDeleted = false;
    }
    if (!cloudReady) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final client = Supabase.instance.client;
      var row = await client.from('profiles').select().eq('user_id', user.id).maybeSingle();
      if (row == null) {
        // مفيش صف للحساب في profiles — بنعمله بدل ما نفضل مش أدمن للأبد
        try {
          final meta = user.userMetadata ?? const <String, dynamic>{};
          final shop = ((meta['shop_name'] as String?) ?? '').trim();
          // من غير is_admin: العمود ده مقفول على المستخدم المسجل بعد تأمين الجدول،
          // والسيرفر بيحطه لوحده. الافتراضي في الجدول هو false أصلًا.
          await client.from('profiles').insert({'user_id': user.id, 'username': (user.email ?? 'user'), 'shop_name': shop});
          row = await client.from('profiles').select().eq('user_id', user.id).maybeSingle();
        } catch (e) {
          logIt('MartIQ profile create failed: $e');
        }
      }
      if (row != null) {
        try {
          final p0 = await SharedPreferences.getInstance();
          await p0.setBool(accountScopedKey('profile_seen'), true);
        } catch (_) {}
      }
      isAdmin = (row?['is_admin'] as bool?) ?? false;
      isAdminCached = isAdmin;
      try {
        final prefs = await SharedPreferences.getInstance();
        if (isAdmin) { await prefs.setBool(accountScopedKey('is_admin'), true); }
        else { await prefs.remove(accountScopedKey('is_admin')); }
      } catch (_) {}
      isFrozen = (row?['is_frozen'] as bool?) ?? false;
      isDeleted = (row?['is_deleted'] as bool?) ?? false;
      stockServer = '${row?['stock_model'] ?? 'client'}'.trim() == 'server';
      stockEpoch = '${row?['stock_epoch'] ?? ''}'.trim();
      // اسم المحل ومفتاح الشريط بيتبعوا الحساب نفسه، مش الجهاز
      final remoteShop = ((row?['shop_name'] as String?) ?? '').trim();
      if (remoteShop.isNotEmpty) {
        final cur = account;
        if (cur != null && cur.shopName != remoteShop) {
          account = ShopAccount(username: cur.username, shopName: remoteShop, passwordHash: cur.passwordHash, salt: cur.salt, iterations: cur.iterations);
        }
        await _rememberShopName(remoteShop);
      }
      if (row != null && row.containsKey('show_shop_name')) {
        final bar = (row['show_shop_name'] as bool?) ?? false;
        shopNameInBar.value = bar;
        try {
          final p2 = await SharedPreferences.getInstance();
          await p2.setBool(accountScopedKey('show_shop_name'), bar);
        } catch (_) {}
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(accountScopedKey('is_admin'), isAdmin);
        await prefs.setBool(accountScopedKey('is_frozen'), isFrozen);
        await prefs.setBool(accountScopedKey('is_deleted'), isDeleted);
        await prefs.setBool(accountScopedKey('stock_server'), stockServer);
      } catch (e) {
        logIt('MartIQ profile cache: $e');
      }
    } catch (_) {
      // أوفلاين: بنسيب آخر حالة معروفة زي ما هي بدل ما نصفرها
    }
  }

  bool _signingOut = false;

  Future<void> signOut() async {
    if (_signingOut) return;
    // مفيش أي رسالة تفضل معلقة على شاشة الدخول بعد الخروج
    try { appMessengerKey.currentState?.clearSnackBars(); } catch (_) {}
    _signingOut = true;
    try {
      await _signOutNow();
    } finally {
      _signingOut = false;
    }
  }

  Future<void> _signOutNow() async {
    // مفاتيح الحساب الحالي — بنمسكها قبل أي تصفير عشان المسح يصيب المفاتيح الصح
    final inviteKeys = [
      accountScopedKey('invite_code'),
      accountScopedKey('invite_valid_until'),
      accountScopedKey('invite_blocked'),
      accountScopedKey('invite_reason'),
      accountScopedKey('invite_base'),
      accountScopedKey('invite_elapsed_sec'),
      accountScopedKey('invite_expires_at'),
      accountScopedKey('invite_trusted_at'),
      accountScopedKey('invite_server_at'),
    ];
    // الخروج فوري: الشاشة تروح للدخول في نفس اللحظة، والمزامنة تقف،
    // وبعد كده السيرفر يتنضف في الخلفية من غير ما يعطل الواجهة.
    signedIn = false;
    SyncService.paused = true;
    _bump();
    // التوكن بنمسكه قبل المسح عشان نلغي الجلسة على السيرفر بعدين في الخلفية
    String? accessToken;
    try { accessToken = Supabase.instance.client.auth.currentSession?.accessToken; } catch (_) {}
    // مسح الجلسة والتوكن محليًا فورًا — مفيش شبكة هنا
    if (cloudReady) {
      try { await Supabase.instance.client.auth.signOut(scope: SignOutScope.local).timeout(const Duration(seconds: 5)); } catch (_) {}
    }
    // قفل الحساب بيفضل محفوظ، بس الذاكرة بتتنسى — الدخول الجاي بيتسأل عنه
    PinLock.instance.forgetInMemory();
    _adminLastRows = []; // ما يفضلش محفوظ في الذاكرة قائمة حساب قديم بعد الخروج
    _adminLastCachedAt = null;
    isAdmin = false;
    isAdminCached = false;
    isFrozen = false;
    isDeleted = false;
    stockServer = false;
    stockEpoch = '';
    pendingEmail = false;
    inviteChecked = false;
    inviteBlocked = false;
    inviteReason = '';
    inviteCode = '';
    inviteValidUntil = null;
    inviteBase = null;
    inviteExpiresAt = null;
    inviteTrustedAt = null;
    inviteServerAt = null;
    _inviteTimer?.cancel();
    // مسح الحالة المحفوظة كمان: قفل قديم ما يعلقش محاولة الدخول اللي بعدها
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in inviteKeys) { await prefs.remove(k); }
    } catch (e) {
      logIt('MartIQ invite clear on signOut: $e');
    }
    // الحساب المحلي القديم بيتشال: مايفضلش يحكم على محاولة دخول حساب تاني
    try { await (_repo is SupabaseAuthRepository ? _repo.cache : (_repo is LocalAuthRepository ? _repo : null))?.clear(); } catch (_) {}
    account = null;
    _sessionEmail = '';
    _bump();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('session_email');
    } catch (_) {}
    try {
      await ShopDb.instance.ensureFor('');
    } catch (e) {
      logIt('MartIQ db guest: $e');
    }
    // في الخلفية بس: إلغاء التوكن على السيرفر (global = يلغي الـrefresh token نفسه)
    if (accessToken != null && accessToken.isNotEmpty) {
      unawaited(_revokeSessionOnServer(accessToken));
    }
  }

  /// إلغاء الجلسة على السيرفر بعد الخروج المحلي — من غير ما يعطّل الواجهة.
  Future<void> _revokeSessionOnServer(String accessToken) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final req = await client.postUrl(Uri.parse('$supabaseUrl/auth/v1/logout?scope=global'));
      req.headers.set('apikey', supabaseAnonKey);
      req.headers.set('Authorization', 'Bearer $accessToken');
      req.headers.set('Content-Type', 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 12));
      await res.drain<void>();
      logIt('MartIQ server signOut: ${res.statusCode}');
    } catch (e) {
      logIt('MartIQ server signOut (background): $e');
    } finally {
      client?.close(force: true);
    }
  }

  /// حذف الحساب بشكل نهائي: نتأكد من كلمة المرور بالسيرفر الأول، وبعدين الحذف.
  Future<void> deleteMyAccount(String password) async {
    if (!cloudReady) throw Exception('تحتاج اتصال بالإنترنت لحذف الحساب');
    final client = Supabase.instance.client;
    final email = (client.auth.currentUser?.email ?? _sessionEmail).trim();
    if (email.isEmpty) throw Exception('لا يمكن التأكد من الحساب، حاول مرة أخرى');
    if (password.isEmpty) throw const WrongPasswordException();
    try {
      await client.auth.signInWithPassword(email: email, password: password);
    } catch (e) {
      logIt('MartIQ delete reauth: $e');
      throw const WrongPasswordException();
    }
    try {
      await client.rpc('delete_my_account');
    } catch (e) {
      logIt('MartIQ delete account: $e');
      throw Exception('لا يمكن حذف الحساب الآن، حاول مرة أخرى');
    }
    await ShopDb.instance.destroyLocal();
    await signOut();
  }

  /// بترفع اسم المحل ومفتاح الشريط للسيرفر عشان يتبعوا الحساب على أي جهاز.
  Future<void> pushPrefs({String? shopName, bool? showInBar}) async {
    if (!cloudReady) return;
    try {
      await Supabase.instance.client.rpc('set_my_prefs', params: {'p_shop_name': shopName, 'p_show': showInBar});
    } catch (e) {
      logIt('MartIQ prefs push: $e');
    }
  }

  Future<void> updateShopName(String shopName) async {
    final current = account;
    if (current == null) return;
    account = await _repo.updateShopName(current, shopName);
    await _rememberShopName(account!.shopName);
  }

  Future<void> _rememberShopName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(accountScopedKey('shop_name'), name);
  }
}

/// شاشة إجبارية لما كود التفعيل يتعطل: مفيش وصول للتطبيق غير بكود جديد.
/// تأكيد الخروج — «نعم» بس، مفيش خانة كلمة مرور. الإلغاء أو الضغط برة = مفيش خروج.
Future<bool> confirmSignOutDialog(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.7),
      title: const Text('تسجيل الخروج'),
      content: const Text('هل أنت متأكد من أنك تريد تسجيل الخروج؟', style: TextStyle(fontSize: 13.5, height: 1.7)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('نعم')),
      ],
    ),
  );
  return ok == true;
}

class InviteGatePage extends StatefulWidget {
  const InviteGatePage({super.key});
  @override State<InviteGatePage> createState() => _InviteGatePageState();
}

class _InviteGatePageState extends State<InviteGatePage> {
  final code = TextEditingController();
  bool busy = false;
  String? error;

  @override void dispose() { code.dispose(); super.dispose(); }

  Future<void> _submit() async {
    final v = code.text.trim();
    if (v.isEmpty) { setState(() => error = 'اكتب كود التفعيل'); return; }
    setState(() { busy = true; error = null; });
    final err = await AccountStore.instance.claimNewInvite(v);
    if (err == null) {
      // الكود بقى سليم: نجيب بيانات الحساب من السيرفر على طول
      try { await SyncService.syncNow(); } catch (_) {}
    }
    if (!mounted) return;
    setState(() { busy = false; error = err; });
  }

  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: SafeArea(child: AuthScroll(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/app_logo.png', width: 84, height: 84),
        const SizedBox(height: 12),
        brandWordmark(size: 24, weight: FontWeight.w800),
        const SizedBox(height: 16),
        Text('انتهت صلاحية الكود', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy)),
        const SizedBox(height: 8),
        Text(
          AccountStore.instance.inviteReason == 'unknown'
              ? 'تعذّر التحقق من حالة حسابك. اتصل بالإنترنت ثم أعد فتح التطبيق.'
              : 'اكتب كود تفعيل جديد للمتابعة. بياناتك محفوظة كما هي.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.7, color: muted)),
        if (AccountStore.instance.inviteReason == 'expired' && AccountStore.instance.inviteExpiresAt != null) ...[
          const SizedBox(height: 4),
          Text('انتهت الصلاحية في ${arabicDateOf(AccountStore.instance.inviteExpiresAt!.toLocal())}', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: muted)),
        ],
        const SizedBox(height: 18),
        TextField(controller: code, textInputAction: TextInputAction.done, onSubmitted: (_) => _submit(), decoration: const InputDecoration(labelText: 'كود التفعيل')),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(inviteReasonArabic(error!), style: TextStyle(color: danger, fontSize: 12.5))),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: busy ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 50)),
          child: busy ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : const Text('تأكيد الكود', style: TextStyle(fontWeight: FontWeight.w800)),
        )),
        const SizedBox(height: 10),
        const RequestCodeBar(),
        const SizedBox(height: 12),
        Text('بياناتك محفوظة على جهازك ولن تُحذف.', style: TextStyle(fontSize: 11.5, color: muted)),
        const SizedBox(height: 18),
        // خروج من الجلسة بس — بيانات الجهاز تفضل زي ما هي
        TextButton(
          onPressed: busy ? null : () async { if (await confirmSignOutDialog(context)) { await AccountStore.instance.signOut(); } },
          child: const Text('تسجيل الخروج'),
        ),
      ]))),
    ),
  );
}

class AccountGate extends StatefulWidget {
  const AccountGate({super.key});
  @override State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> with WidgetsBindingObserver {
  bool checking = false;
  int _dbTries = 0;
  Timer? _pinSync;

  // جلسة مسترجعة: بنرسم على طول من الداتا المحلية، والسحابة بتتقرا في الخلفية
  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // قفل الحساب: النسخة المحلية الأول (عشان يفتح أوفلاين)، وبعدين مقارنة مع السيرفر
    PinLock.instance.loadLocal().then((_) {
      if (!mounted) return;
      AccountStore.instance.bumpRevision();
      PinLock.instance.refreshFromServer().then((changed) {
        if (changed && mounted) AccountStore.instance.bumpRevision();
      });
      _pinSync?.cancel();
      // كل دقيقة: جهاز كان أوفلاين وقت التغيير بيقفل ويطلب الرمز الجديد أول ما يرجع أونلاين.
      _pinSync = Timer.periodic(const Duration(seconds: 60), (_) {
        if (!mounted || !AccountStore.instance.signedIn || !PinLock.instance.hasPin) return;
        PinLock.instance.refreshFromServer().then((changed) {
          if (changed && mounted) AccountStore.instance.bumpRevision();
        });
      });
    });
    // مفيش جلسة؟ أي قفل قديم محفوظ بيتصفر قبل ما الشاشة تتبني
    if (!AccountStore.instance.signedIn) {
      AccountStore.instance.inviteBlocked = false;
      AccountStore.instance.inviteReason = '';
      AccountStore.instance.inviteChecked = true;
    }
  }

  @override void dispose() { _pinSync?.cancel(); WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  /// رجوع التطبيق للمقدمة: بنعيد فحص كود التفعيل، عشان لو اتوقف الحساب يقفل على طول.
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    // أي خروج من المقدمة (حتى لحظي) بيحفظ العداد، عشان اللي بيقفل التطبيق بسرعة ميكسبش وقت
    if (state != AppLifecycleState.resumed) {
      AccountStore.instance.persistInviteClock();
      PinLock.instance.noteBackground();
    }
    if (state == AppLifecycleState.resumed) {
      // رجع بعد ٥ دقايق؟ القفل بيتقفل تاني قبل أي محتوى
      if (PinLock.instance.resumeShouldLock()) {
        PinLock.instance.lockNow();
        AccountStore.instance.bumpRevision();
      }
      AccountStore.instance.ensureSessionAlive();
      // رجع أونلاين بعد تغيير الرمز من جهاز تاني؟ القفل بيتقفل ويطلب الجديد.
      PinLock.instance.refreshFromServer().then((changed) {
        if (changed && mounted) AccountStore.instance.bumpRevision();
      });
      // (ج) تجديد الأول، وبعدين فحص الجلسة
      AccountStore.instance.refreshOnResume().then((_) => AccountStore.instance.verifySessionAlive());
      AccountStore.instance.recheckInvite();
    }
  }

  bool _inviteFirstRunning = false;

  /// أول قرار في التطبيق: حالة التفعيل — قبل أي شاشة بيانات وقبل أي مزامنة.
  Future<void> _checkInviteFirst() async {
    if (_inviteFirstRunning) return;
    _inviteFirstRunning = true;
    if (!AccountStore.instance.signedIn) {
      AccountStore.instance.inviteChecked = true;
      AccountStore.instance.inviteBlocked = false;
      AccountStore.instance.inviteReason = '';
      _inviteFirstRunning = false;
      return;
    }
    try {
      await AccountStore.instance.checkInvite();
    } finally {
      _inviteFirstRunning = false;
      AccountStore.instance.bumpRevision();
    }
  }

  Future<void> _afterAuth({bool fromLogin = false}) async {
    setState(() => checking = true);
    try {
      await ShopDb.instance.ensureFor(AccountStore.instance.sessionKey);
    } catch (e) {
      logIt('MartIQ account db switch: $e');
    }
    await AccountStore.instance.refreshProfile();
    await AccountStore.instance.checkInvite();
    // الدخول زي القفل: الحساب اللي معاه رمز بيتسأل عنه قبل أي محتوى.
    // بس على دخول جديد، مش على تبديل قاعدة البيانات في نص الجلسة.
    if (fromLogin) {
      await PinLock.instance.loadLocal();
      if (PinLock.instance.hasPin) PinLock.instance.lockNow();
      PinLock.instance.refreshFromServer().then((changed) {
        if (changed) AccountStore.instance.bumpRevision();
      });
    }
    AccountStore.instance.bumpRevision();
    if (mounted) setState(() => checking = false);
  }

  @override Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: AccountStore.instance.revision,
    builder: (context, _, __) {
      final store = AccountStore.instance;
      if (!store.signedIn) {
        return AccountFormPage(isSetup: false, onDone: () => _afterAuth(fromLogin: true));
      }
      // مفيش أي واجهة بيانات قبل ما حالة التفعيل تبان
      if (!store.inviteChecked) {
        WidgetsBinding.instance.addPostFrameCallback((_) { _checkInviteFirst(); });
        return const BrandSplash();
      }
      // بوابة الكود مالهاش وجود من غير جلسة: بعد الخروج لازم تظهر شاشة الدخول
      if (store.signedIn && store.inviteBlocked && !store.adminVisible) {
        return const InviteGatePage(); // مفيش وصول لأي شاشة غير بكود جديد
      }
      final needsDb = ShopDb.instance.ownerKey != store.sessionKey.trim().toLowerCase();
      if (needsDb && !checking && _dbTries < 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !checking) { _dbTries++; _afterAuth(); }
        });
      }
      if (checking || needsDb) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      // قفل الحساب بيتسأل بعد شاشة البداية وقبل أي محتوى
      // القفل اختياري: شاشة القفل بترسم فوق الـNavigator نفسها (شوف MaterialApp.builder)،
      // ومفيش رمز معناها إن التطبيق بيفتح عادي — مفيش إجبار على إنشاء رمز.
      final pin = PinLock.instance;
      if (!pin.ready) return const BrandSplash();
      // التطبيق بيفتح على شاشة البيع على الدوام، و«إدارة الحسابات» من القائمة الجانبية
      return HomePage(onSignOut: () async { await store.signOut(); });
    },
  );
}

/// غلاف شاشات المصادقة: الكارت في نص الشاشة، والصفحة بتتسكرول لما الكيبورد يفتح
/// أو لما الشاشة تبقى قصيرة، من غير ما الكارت يتقص أو يتزح لفوق.
class AuthScroll extends StatelessWidget {
  final Widget child;
  const AuthScroll({super.key, required this.child});
  @override Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, cons) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(22, 22, 22, 34),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: cons.maxHeight - 56),
      child: Center(child: child),
    ),
  ));
}

class AccountFormPage extends StatefulWidget {
  final bool isSetup;
  final VoidCallback onDone;
  const AccountFormPage({super.key, required this.isSetup, required this.onDone});
  @override State<AccountFormPage> createState() => _AccountFormPageState();
}

class _AccountFormPageState extends State<AccountFormPage> {
  final email = TextEditingController(), shop = TextEditingController(), pass = TextEditingController(), confirm = TextEditingController(), code = TextEditingController();
  bool busy = false, hide = true, otpStage = false;
  int resendLeft = 0;
  bool recoveryMode = false;
  Timer? _resendTimer;

  void _startCooldown() {
    _resendTimer?.cancel();
    if (mounted) setState(() => resendLeft = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => resendLeft = resendLeft > 0 ? resendLeft - 1 : 0);
      if (resendLeft <= 0) t.cancel();
    });
  }
  late bool isSetup = widget.isSetup;
  String? error;
  String? info;

  @override void initState() {
    super.initState();
    if (AccountStore.instance.sessionNotice.isNotEmpty) info = AccountStore.instance.sessionNotice;
  }

  @override void dispose() { _resendTimer?.cancel(); email.dispose(); shop.dispose(); pass.dispose(); confirm.dispose(); code.dispose(); super.dispose(); }

  /// طلب كود تفعيل على واتساب برسالة جاهزة.
  Future<void> _requestCode() async {
    const number = '201116559534';
    final text = Uri.encodeComponent('أريد كود تفعيل MartIQ');
    try {
      if (await launchUrl(Uri.parse('https://wa.me/$number?text=$text'), mode: LaunchMode.externalApplication)) return;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('لا يمكن فتح واتساب. تأكد من تثبيته على الهاتف')));
    } catch (e) {
      logIt('MartIQ request invite code: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('لا يمكن فتح واتساب. تأكد من تثبيته على الهاتف')));
    }
  }

  Future<void> _submit() async {
    if (busy) return;
    setState(() { error = null; info = null; busy = true; });
    try {
      if (!isValidEmail(email.text)) throw Exception('اكتب بريد صحيح مثل name@example.com');
      if (isSetup) {
        if (shop.text.trim().isEmpty) throw Exception('اكتب اسم المحل');
        final pw = pass.text;
        if (passwordHasControlChars(pw)) throw Exception('كلمة المرور تحتوي على حرف غير مسموح');
        if (passwordHasControlChars(confirm.text)) throw Exception('كلمة المرور تحتوي على حرف غير مسموح');
        final policy = passwordPolicyError(pw);
        if (policy != null) throw Exception(policy);
        if (commonPasswords.contains(pw.toLowerCase())) throw Exception('كلمة المرور هذه شائعة للغاية، اختر واحدة أخرى');
        if (pw != confirm.text) throw Exception('تأكيد كلمة المرور غير مطابق');
        // التسجيل من غير كود تفعيل: الحساب بيدخل تجربة ٥ أيام، وبوابة الكود
        // بتظهر بعد ما التجربة تخلص بس.
        await AccountStore.instance.signUp(email: email.text.trim(), shopName: shop.text, password: pw);
        if (AccountStore.instance.pendingEmail) {
          final serverMsg = AccountStore.instance.pendingSignupMessage;
          setState(() { otpStage = true; info = serverMsg.isNotEmpty ? serverMsg : 'أرسلنا إليك كود من ٦ أرقام على ${email.text.trim()}'; });
          _startCooldown();
          return;
        }
      } else {
        if (pass.text.isEmpty) throw Exception('اكتب كلمة المرور');
        if (passwordHasControlChars(pass.text)) throw Exception('كلمة المرور تحتوي على حرف غير مسموح');
        await AccountStore.instance.signIn(email: email.text.trim(), password: pass.text);
        if (AccountStore.instance.pendingEmail) {
          setState(() { otpStage = true; info = 'يجب تأكيد بريدك قبل المتابعة. أرسلنا كود إلى بريدك الإلكتروني — اكتبه هنا، أو اضغط «إعادة إرسال الكود» إن لم يصل.'; });
          _startCooldown();
          return;
        }
      }
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          if (AccountStore.instance.pendingEmail) otpStage = true;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verify() async {
    if (busy) return;
    setState(() { error = null; busy = true; });
    try {
      if (code.text.trim().length < 6) throw Exception('الكود ٦ أرقام');
      if (recoveryMode) {
        await AccountStore.instance.verifyRecoveryCode(email.text.trim().isEmpty ? AccountStore.instance.pendingEmailAddress : email.text, code.text);
        if (!mounted) return;
        final np = TextEditingController();
        final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
          title: const Text('كلمة المرور الجديدة'),
          content: TextField(controller: np, obscureText: true, decoration: const InputDecoration(labelText: 'اكتب كلمة المرور الجديدة')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('حفظ'))],
        ));
        if (ok == true) {
          final pw = np.text;
          np.dispose();
          if (passwordHasControlChars(pw)) throw Exception('كلمة المرور تحتوي على حرف غير مسموح');
          if (pw.length < 6) throw Exception('يجب أن تكون كلمة المرور ٦ أحرف على الأقل');
          await AccountStore.instance.setNewPassword(pw);
          if (mounted) setState(() { otpStage = false; recoveryMode = false; code.clear(); info = 'تم تغيير كلمة المرور. سجل الدخول بكلمة المرور الجديدة.'; });
          return;
        }
        np.dispose();
        return;
      }
      await AccountStore.instance.confirmCode(code.text);
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RecoveryPage(initialEmail: email.text.trim())));
    if (done == true && mounted) setState(() { error = null; info = 'تم تغيير كلمة المرور. سجل الدخول بكلمة المرور الجديدة.'; });
  }

  Future<void> _resend() async {
    setState(() { error = null; busy = true; });
    try {
      if (recoveryMode) {
        await AccountStore.instance.resetPassword(email.text);
      } else {
        await AccountStore.instance.resendCode();
      }
      if (mounted) setState(() => info = 'أرسلنا كود جديد. إن لم يصل، تحقق من مجلد الرسائل غير المرغوب فيها وانتظر قليل قبل إعادة المحاولة.');
      _startCooldown();
    } catch (e) {
      if (mounted) setState(() => error = e is AuthSendRefused ? e.message : friendlyError(e));
      if (e is AuthSendRefused && e.cooldownSec > 0) _startCooldown();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _errorBox() {
    if (error == null) return SizedBox.shrink();
    return Padding(padding: EdgeInsets.only(top: 10), child: Row(children: [Icon(Icons.error_outline, color: danger, size: 18), SizedBox(width: 6), Expanded(child: Text(error!, style: TextStyle(color: danger, fontSize: 13)))]));
  }

  Widget _infoBox() {
    if (info == null) return SizedBox.shrink();
    return Padding(padding: EdgeInsets.only(top: 10), child: Row(children: [Icon(Icons.info_outline, color: sage, size: 18), SizedBox(width: 6), Expanded(child: Text(info!, style: TextStyle(color: navy, fontSize: 12.5)))]));
  }

  /// الرجوع: من «إنشاء حساب جديد» بيرجع لتسجيل الدخول، ومن خطوة الكود بيرجع للفورم.
  /// الشاشة دي هي home، فمن غير كده الزرار بيقفل التطبيق.
  @override Widget build(BuildContext context) => PopScope(
    canPop: !(otpStage || recoveryMode || isSetup),
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      setState(() {
        if (otpStage) { otpStage = false; recoveryMode = false; code.clear(); error = null; info = null; }
        else if (isSetup) { isSetup = false; error = null; info = null; }
      });
    },
    child: Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    // شاشة تأكيد البريد الإلكتروني: خلفية أفتح وأزرق هادي في الوضع الفاتح
    backgroundColor: (otpStage && Theme.of(context).brightness != Brightness.dark) ? const Color(0xFFE7F0FC) : null,
    body: SafeArea(child: AuthScroll(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Image.asset('assets/app_logo.png', width: 84, height: 84),
      SizedBox(height: 14),
      brandWordmark(size: 26, weight: FontWeight.w800),
      SizedBox(height: 4),
      Text(otpStage ? (recoveryMode ? 'استعادة كلمة المرور' : 'تأكد من بريدك الإلكتروني') : (isSetup ? 'إنشاء حساب جديد' : 'تسجيل الدخول'), style: TextStyle(color: muted)),
      if (AccountStore.instance.sessionRevokedNotice.isNotEmpty) ...[
        SizedBox(height: 10),
        Container(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: danger.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)), child: Text(AccountStore.instance.sessionRevokedNotice, textAlign: TextAlign.center, style: TextStyle(color: navy, fontSize: 12.5, height: 1.5))),
      ],
      SizedBox(height: 18),
      Card(elevation: 0, color: card, child: Padding(padding: EdgeInsets.fromLTRB(18, 22, 18, 14), child: otpStage ? Column(children: [
        Container(width: 66, height: 66, decoration: BoxDecoration(color: sage.withValues(alpha: .14), shape: BoxShape.circle), child: Icon(recoveryMode ? Icons.lock_reset_rounded : Icons.mark_email_read_outlined, color: sage, size: 32)),
        SizedBox(height: 14),
        Text(recoveryMode ? 'استعادة كلمة المرور' : 'تأكد من بريدك الإلكتروني', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: navy)),
        SizedBox(height: 8),
        Text('أرسلنا إليك كود من ٦ أرقام على', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted)),
        SizedBox(height: 4),
        Directionality(textDirection: TextDirection.ltr, child: Text(AccountStore.instance.pendingEmailAddress, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: navy, fontWeight: FontWeight.w700))),
        SizedBox(height: 18),
        TextField(
          controller: code,
          scrollPadding: const EdgeInsets.only(bottom: 170), 
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          enabled: !busy,
          style: TextStyle(fontSize: 26, letterSpacing: 10, fontWeight: FontWeight.bold, color: navy),
          decoration: InputDecoration(labelText: 'الكود', counterText: '', hintText: '______', hintStyle: TextStyle(fontSize: 22, letterSpacing: 8, color: muted)),
        ),
        SizedBox(height: 8),
        Container(
          width: double.infinity,
          margin: EdgeInsets.only(top: 14),
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: softFill, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.mark_email_read_outlined, color: sage, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text(info ?? 'أرسلنا كود التأكيد إلى بريدك الإلكتروني.', style: TextStyle(fontSize: 13, color: navy, fontWeight: FontWeight.w700, height: 1.6))),
            ]),
            SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(color: fieldBg, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, color: muted, size: 18),
                SizedBox(width: 8),
                Expanded(child: Text('إن لم تجد الكود في صندوق الوارد، تحقق من مجلد الرسائل غير المرغوب فيها.', style: TextStyle(fontSize: 12, color: muted, height: 1.6, fontWeight: FontWeight.w600))),
              ]),
            ),
          ]),
        ),
        _errorBox(),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : _verify, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 50)), child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : Text('تأكيد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)))),
        SizedBox(height: 4),
        TextButton(onPressed: (busy || resendLeft > 0) ? null : _resend, child: Text(resendLeft > 0 ? 'إعادة الإرسال بعد $resendLeft ثانية' : 'إعادة إرسال الكود', style: TextStyle(fontSize: 13))),
        TextButton(onPressed: busy ? null : () => setState(() { otpStage = false; recoveryMode = false; error = null; info = null; }), child: Text('رجوع', style: TextStyle(color: muted, fontSize: 13))),
      ]) : Column(children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, textDirection: TextDirection.ltr, textAlign: TextAlign.left, scrollPadding: const EdgeInsets.only(bottom: 170), decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
        const SizedBox(height: 10),
        if (isSetup) ...[
          TextField(controller: shop, scrollPadding: const EdgeInsets.only(bottom: 170), decoration: const InputDecoration(labelText: 'اسم المحل', prefixIcon: Icon(Icons.storefront_outlined))),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: pass,
          obscureText: hide,
          maxLength: isSetup ? 16 : null,
          scrollPadding: const EdgeInsets.only(bottom: 170),
          decoration: InputDecoration(
            labelText: 'كلمة المرور',
            counterText: '',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility_off : Icons.visibility)),
          ),
        ),
        if (isSetup) ...[
          const SizedBox(height: 10),
          TextField(controller: confirm, obscureText: hide, maxLength: 16, scrollPadding: const EdgeInsets.only(bottom: 170), decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور', counterText: '', helperText: passwordPolicyHint, prefixIcon: Icon(Icons.lock_reset))),
        ],
        _infoBox(),
        _errorBox(),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : _submit, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand), child: Padding(padding: EdgeInsets.symmetric(vertical: 6), child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : Text(isSetup ? 'إنشاء الحساب' : 'دخول', style: TextStyle(fontWeight: FontWeight.bold))))),
        TextButton(onPressed: busy ? null : () => setState(() { isSetup = !isSetup; error = null; info = null; }), child: Text(isSetup ? 'لديك حساب؟ سجل الدخول' : 'ليس لديك حساب؟ سجل حساب جديد', style: TextStyle(color: navy, fontWeight: FontWeight.w600))),
        if (!isSetup) TextButton(onPressed: busy ? null : _forgotPassword, child: Text('نسيت كلمة المرور؟', style: TextStyle(color: muted, fontSize: 12.5))),
      ]))),
      SizedBox(height: 12),
      Text('تعمل البيانات المحلية دون إنترنت، ويمكن فتح الحساب من أي هاتف بعد تسجيل الدخول.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: muted, height: 1.5)),

    ])))),
  ));
}

/// صفحة «نسيت كلمة المرور»: لوجو واسم التطبيق، وبعدهم البريد الإلكتروني والكابتشا والكود.
class RecoveryPage extends StatefulWidget {
  final String initialEmail;
  const RecoveryPage({super.key, this.initialEmail = ''});
  @override State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  final email = TextEditingController();
  final code = TextEditingController();
  bool busy = false, codeSent = false;
  int resendLeft = 0;
  Timer? _timer;
  String? error;
  String? info;

  @override void initState() {
    super.initState();
    if (widget.initialEmail.contains('@')) email.text = widget.initialEmail.trim();
  }

  @override void dispose() { _timer?.cancel(); email.dispose(); code.dispose(); super.dispose(); }

  void _startCooldown() {
    _timer?.cancel();
    if (mounted) setState(() => resendLeft = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => resendLeft = resendLeft > 0 ? resendLeft - 1 : 0);
      if (resendLeft <= 0) t.cancel();
    });
  }

  Future<void> _send() async {
    if (busy) return;
    final mail = email.text.trim();
    if (!isValidEmail(mail)) { setState(() => error = 'اكتب بريد صحيح مثل name@example.com'); return; }
    setState(() { busy = true; error = null; info = null; });
    try {
      await AccountStore.instance.resetPassword(mail);
      if (!mounted) return;
      setState(() { codeSent = true; info = 'تم إرسال كود استعادة كلمة المرور إلى بريدك الإلكتروني\nتحقق من مجلد البريد غير المرغوب فيه.'; });
      _startCooldown();
    } catch (e) {
      if (mounted) setState(() => error = e is AuthSendRefused ? e.message : friendlyError(e));
      if (e is AuthSendRefused && e.cooldownSec > 0) _startCooldown();
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> _verify() async {
    if (busy) return;
    if (code.text.trim().length < 6) { setState(() => error = 'الكود ٦ أرقام'); return; }
    setState(() { busy = true; error = null; });
    try {
      await AccountStore.instance.verifyRecoveryCode(email.text.trim(), code.text.trim());
      if (!mounted) return;
      final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => NewPasswordPage(email: email.text.trim())));
      if (done == true && mounted) Navigator.pop(context, true);
      if (done != true && mounted && AccountStore.recoveryNotice.isNotEmpty) {
        setState(() { codeSent = true; info = AccountStore.recoveryNotice; });
        AccountStore.recoveryNotice = '';
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    body: SafeArea(child: AuthScroll(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Image.asset('assets/app_logo.png', width: 84, height: 84),
      const SizedBox(height: 14),
      brandWordmark(size: 26, weight: FontWeight.w800),
      const SizedBox(height: 4),
      Text('استعادة كلمة المرور', style: TextStyle(color: muted)),
      const SizedBox(height: 18),
      Card(elevation: 0, color: card, child: Padding(padding: const EdgeInsets.fromLTRB(18, 22, 18, 14), child: Column(children: [
        TextField(controller: email, enabled: !busy && !codeSent, keyboardType: TextInputType.emailAddress, textDirection: TextDirection.ltr, textAlign: TextAlign.left, scrollPadding: const EdgeInsets.only(bottom: 170), decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
        const SizedBox(height: 12),
        if (codeSent) ...[
          TextField(controller: code, scrollPadding: const EdgeInsets.only(bottom: 170), keyboardType: TextInputType.number, textAlign: TextAlign.center, maxLength: 6, enabled: !busy, style: TextStyle(fontSize: 22, letterSpacing: 8, fontWeight: FontWeight.bold, color: navy), decoration: InputDecoration(labelText: 'الكود', counterText: '', hintText: '______')),
          const SizedBox(height: 8),
        ],
        if (info != null) Padding(padding: const EdgeInsets.only(top: 4), child: Row(children: [Icon(Icons.info_outline, color: sage, size: 18), const SizedBox(width: 6), Expanded(child: Text(info!, style: TextStyle(color: navy, fontSize: 12.5)))]))
        else const SizedBox.shrink(),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [Icon(Icons.error_outline, color: danger, size: 18), const SizedBox(width: 6), Expanded(child: Text(error!, style: TextStyle(color: danger, fontSize: 13)))]))
        else const SizedBox.shrink(),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: busy ? null : (codeSent ? _verify : _send),
          style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 50)),
          child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : Text(codeSent ? 'تأكيد الكود' : 'إرسال الكود', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        )),
        if (codeSent) TextButton(onPressed: (busy || resendLeft > 0) ? null : _send, child: Text(resendLeft > 0 ? 'إعادة الإرسال بعد $resendLeft ثانية' : 'إعادة إرسال الكود', style: const TextStyle(fontSize: 13))),
        TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text('رجوع', style: TextStyle(color: muted, fontSize: 13))),
      ]))),
    ]))),
  ));
}

/// الصفحة اللي بعد التحقق: كلمة المرور الجديدة.
class NewPasswordPage extends StatefulWidget {
  final String email;
  const NewPasswordPage({super.key, required this.email});
  @override State<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends State<NewPasswordPage> {
  final pass = TextEditingController(), confirm = TextEditingController();
  bool busy = false, hide = true;
  String? error;

  @override void dispose() { pass.dispose(); confirm.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (busy) return;
    final pw = pass.text;
    String? problem;
    if (passwordHasControlChars(pw) || passwordHasControlChars(confirm.text)) problem = 'كلمة المرور تحتوي على حرف غير مسموح';
    else if (passwordPolicyError(pw) != null) problem = passwordPolicyError(pw);
    else if (pw != confirm.text) problem = 'تأكيد كلمة المرور غير مطابق';
    if (problem != null) { setState(() => error = problem); return; }
    setState(() { busy = true; error = null; });
    try {
      await AccountStore.instance.setNewPassword(pw);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      // جلسة الاستعادة انتهت: بنرجع لشاشة الكود نطلب كود جديد
      if (e is AuthSendRefused && e.code == 'invalid_session') {
        AccountStore.recoveryNotice = e.message;
        if (mounted) Navigator.pop(context, false);
        return;
      }
      if (mounted) setState(() => error = e is AuthSendRefused ? e.message : friendlyError(e));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    body: SafeArea(child: AuthScroll(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Image.asset('assets/app_logo.png', width: 84, height: 84),
      const SizedBox(height: 14),
      brandWordmark(size: 26, weight: FontWeight.w800),
      const SizedBox(height: 4),
      Text('كلمة المرور الجديدة', style: TextStyle(color: muted)),
      const SizedBox(height: 18),
      Card(elevation: 0, color: card, child: Padding(padding: const EdgeInsets.fromLTRB(18, 22, 18, 14), child: Column(children: [
        TextField(
          controller: pass,
          obscureText: hide,
          enabled: !busy,
          maxLength: 16,
          scrollPadding: const EdgeInsets.only(bottom: 170),
          decoration: InputDecoration(
            labelText: 'كلمة المرور الجديدة',
            counterText: '',
            helperText: passwordPolicyHint,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility_off : Icons.visibility)),
          ),
        ),
        const SizedBox(height: 10),
        TextField(controller: confirm, obscureText: hide, enabled: !busy, maxLength: 16, scrollPadding: const EdgeInsets.only(bottom: 170), decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور', counterText: '', prefixIcon: Icon(Icons.lock_reset))),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [Icon(Icons.error_outline, color: danger, size: 18), const SizedBox(width: 6), Expanded(child: Text(error!, style: TextStyle(color: danger, fontSize: 13)))]))
        else const SizedBox.shrink(),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: busy ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 50)),
          child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : const Text('حفظ كلمة المرور', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        )),
        TextButton(onPressed: busy ? null : () => Navigator.pop(context, false), child: Text('رجوع', style: TextStyle(color: muted, fontSize: 13))),
      ]))),
    ]))),
  ));
}


/// ==================== محرّك المزامنة الجديد (delta) ====================
/// مفيش dirty ومفيش طابور: كل جدول عنده updated_at، والعميل بيسأل السيرفر
/// عن اللي اتغير بعد مؤشره، وبيبعت اللي اتغير عنده بعد مؤشره. طلب لكل ٥٠٠ صف.
class SyncProgress {
  const SyncProgress({
    this.phase = 'idle',
    this.done = 0,
    this.total = 0,
    this.uploaded = 0,
    this.downloaded = 0,
    this.rejected = 0,
    this.error,
  });
  final String phase; // idle | preparing | uploading | downloading | applying | done | failed
  final int done, total, uploaded, downloaded, rejected;
  final String? error;

  bool get running => phase == 'preparing' || phase == 'uploading' || phase == 'downloading' || phase == 'applying';
  double get ratio => total <= 0 ? 0 : (done / total).clamp(0.0, 1.0);
  int get percent => (ratio * 100).round();

  String get label {
    switch (phase) {
      case 'preparing': return 'تجهيز الصفوف…';
      case 'uploading': return 'رفع $done من $total · $percent% · فاضل ${(total - done).clamp(0, total)}';
      case 'downloading': return total > 0 ? 'تنزيل $done من $total · $percent% · فاضل ${(total - done).clamp(0, total)}' : 'تنزيل $done صف';
      case 'applying': return 'تطبيق $done من $total';
      case 'done': return 'تمت — رفع $uploaded · نزّل $downloaded${rejected > 0 ? ' · مرفوض $rejected' : ''}';
      case 'failed': return error ?? 'تعذرت المزامنة';
      default: return '';
    }
  }
}

class DeltaSync {
  DeltaSync._();
  static final DeltaSync instance = DeltaSync._();

  static const int kChunk = 500;          // صفوف في الطلب الواحد
  static const int kPage = 5000;          // أقصى صف لكل جدول في صفحة السحب
  static const String kEpoch = '1970-01-01T00:00:00.000Z';

  final ValueNotifier<SyncProgress> progress = ValueNotifier<SyncProgress>(const SyncProgress());
  final ValueNotifier<String> lastResult = ValueNotifier<String>('');
  bool running = false;

  /// حالة الحساب كما رجعت من آخر مزامنة (تجربة/إيقاف) — بتتخزن عشان تشتغل أوفلاين
  static final ValueNotifier<Map<String, dynamic>> accountStatus = ValueNotifier<Map<String, dynamic>>({});

  String _ck(String k) => 'delta_$k';

  Future<Map<String, String>> _cursors(SharedPreferences prefs) async {
    final raw = prefs.getString(accountScopedKey(_ck('cursors')));
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final m = jsonDecode(raw);
      if (m is Map) return m.map((k, v) => MapEntry('$k', _normCursor('$v')));
    } catch (_) {}
    return <String, String>{};
  }

  Future<void> _saveCursors(SharedPreferences prefs, Map<String, String> c) =>
      prefs.setString(accountScopedKey(_ck('cursors')), jsonEncode(c));

  /// المؤشر بيتخزن دايمًا بشكل {"ts":..,"id":..}. القيم القديمة كانت نص فيه شكل Dart map.
  static String _normCursor(String v) {
    final s = v.trim();
    if (!s.startsWith('{')) return s;
    try {
      final m = jsonDecode(s);
      if (m is Map && m['ts'] != null) {
        return jsonEncode({'ts': '${m['ts']}', 'id': '${m['id'] ?? ''}'});
      }
    } catch (_) {}
    final ts = RegExp(r'ts:\s*([^,}]+)').firstMatch(s)?.group(1)?.trim();
    final id = RegExp(r'id:\s*([^,}]+)').firstMatch(s)?.group(1)?.trim();
    if (ts != null && ts.isNotEmpty) return jsonEncode({'ts': ts, 'id': id ?? ''});
    return s;
  }

  /// اللي بيتبعت للسيرفر: object لو المختزن JSON، وإلا نص زي ما هو.
  static Object _cursorPayload(String v) {
    final s = v.trim();
    if (s.startsWith('{')) {
      try {
        final m = jsonDecode(s);
        if (m is Map) return m;
      } catch (_) {}
    }
    return s;
  }

  /// المؤشر ممكن يكون نص وقت بسيط، أو {"ts":..,"id":..} جاي من السحب.
  /// لازم يتفكّ لوقت ومعرّف قبل أي مقارنة: مقارنة النص الكامل بالوقت المخزّن
  /// ما بتطابقش أي صف، فالرفع بيسيب كل حاجة من غير ما يرفعها.
  static (String, String) _cursorParts(String v) {
    final s = v.trim();
    if (!s.startsWith('{')) return (s, '');
    try {
      final m = jsonDecode(s);
      if (m is Map) {
        final ts = '${m['ts'] ?? ''}'.trim();
        final id = '${m['id'] ?? ''}'.trim();
        if (ts.isNotEmpty) return (ts, id);
      }
    } catch (_) {}
    return (kEpoch, '');
  }

  DateTime _ts(Object? v) => DateTime.tryParse('${v ?? ''}')?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  /// تحويل قيمة السيرفر لشكل التخزين المحلي
  Object? _local(Object? v) {
    if (v == null) return null;
    if (v is bool) return v ? 1 : 0;
    // محتوى الملاحظات جاي من السيرفر jsonb (Map/List): العمود المحلي نص،
    // ولو رجعناه Map قاعدة البيانات بترفض الصف كله وده كان بيوقف تطبيق الملاحظات.
    if (v is Map || v is List) return jsonEncode(v);
    return v;
  }

  /// إدخال/تحديث صف جاي من السيرفر — الأحدث بيفوز
  /// تطبيق صف جاي من السحب.
  /// مهم: عمود id عند السيرفر uuid، وعندنا INTEGER PRIMARY KEY — لو اتنسخ زي ما هو
  /// الإدخال بيرمي «datatype mismatch» والصف بيضيع في صمت. الربط بينهم بالـsync_id بس.
  Future<void> _applyRow(ShopDb db, String table, Map<String, dynamic> r, Set<String> cols) async {
    final id = '${r['id']}';
    if (id.isEmpty || id == 'null') return;
    final values = <String, Object?>{};
    for (final e in r.entries) {
      if (e.key == 'id') continue;
      if (cols.contains(e.key)) values[e.key] = _local(e.value);
    }
    values['sync_id'] = id;
    final existing = await db.db.query(table, where: 'sync_id = ?', whereArgs: [id], limit: 1);
    if (existing.isEmpty) {
      // صف جاي من السيرفر: مش محتاج يترفع تاني
      values['dirty'] = 0;
      await db.db.insert(table, values, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      // تعديل محلي مش مرفوع: بيكسب، والسيرفر مش بيدوس عليه
      if ((existing.first['dirty'] as int? ?? 0) == 1) return;
      final localTs = _ts(existing.first['updated_at']);
      final serverTs = _ts(r['updated_at']);
      if (serverTs.isAfter(localTs)) {
        values['dirty'] = 0;
        await db.db.update(table, values, where: 'sync_id = ?', whereArgs: [id]);
      }
    }
  }

  /// تطبيق صفحة صفوف مرة واحدة: قراءة الموجود في الجدول مرة واحدة،
  /// وبعدها دفعة واحدة جوه ترانزاكشن. نفس قواعد _applyRow بالحرف:
  /// الصف المعدّل محليًا بيكسب، والأحدث من السيرفر بيفوز. بيرجع عدد الصفوف اللي فشلت.
  Future<int> _applyPage(ShopDb db, String table, List<Map<String, dynamic>> rows, Set<String> cols) async {
    if (rows.isEmpty) return 0;
    final existing = <String, Map<String, Object?>>{};
    final probeCols = ['sync_id', 'dirty', 'updated_at', if (table == 'notes') 'content'];
    for (final r in await db.db.query(table, columns: probeCols)) {
      final sid = r['sync_id'];
      if (sid != null) existing['$sid'] = r;
    }
    final inserts = <Map<String, Object?>>[];
    final updates = <String, Map<String, Object?>>{};
    for (final r in rows) {
      final id = '${r['id']}';
      if (id.isEmpty || id == 'null') continue;
      final values = <String, Object?>{};
      for (final e in r.entries) {
        if (e.key == 'id') continue;
        if (cols.contains(e.key)) values[e.key] = _local(e.value);
      }
      values['sync_id'] = id;
      final cur = existing[id];
      if (cur == null) {
        values['dirty'] = 0;
        inserts.add(values);
        continue;
      }
      if ((cur['dirty'] as int? ?? 0) == 1) continue;
      // ملاحظة محلية محتواها فاضي (من نسخة كانت بتفشل في تطبيق jsonb): السيرفر يكسب
      // حتى لو وقته أقدم، عشان المحرر يفتح بالكتابة اللي على السيرفر.
      final emptyNote = table == 'notes' &&
          '${cur['content'] ?? ''}'.trim().replaceAll('{}', '').isEmpty &&
          '${r['content'] ?? ''}'.trim().isNotEmpty &&
          '${r['content'] ?? ''}'.trim() != '{}';
      if (emptyNote || _ts(r['updated_at']).isAfter(_ts(cur['updated_at']))) {
        values['dirty'] = 0;
        updates[id] = values;
      }
    }
    if (inserts.isEmpty && updates.isEmpty) return 0;
    // أي صف نزل من السيرفر معناه إنه موجود هناك: سطر الرفض القديم بتاعه بيتشال،
    // عشان قايمة «السطور المرفوضة» ما تفضلش مليانة برفض رجع صدى قديم.
    final arrived = <String>[
      ...inserts.map((v) => '${v['sync_id']}'),
      ...updates.keys,
    ];
    Future<void> clearRejects() async {
      for (var i = 0; i < arrived.length; i += 400) {
        final part = arrived.sublist(i, (i + 400).clamp(0, arrived.length));
        if (part.isEmpty) continue;
        try {
          final marks = List.filled(part.length, '?').join(',');
          await db.db.delete('sync_rejects', where: 'sync_id IN ($marks)', whereArgs: part);
        } catch (e) {
          logIt('MartIQ delta clear rejects $table: $e');
        }
      }
    }
    try {
      await db.db.transaction((txn) async {
        final b = txn.batch();
        for (final v in inserts) {
          b.insert(table, v, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        updates.forEach((id, v) {
          b.update(table, v, where: 'sync_id = ?', whereArgs: [id]);
        });
        await b.commit(noResult: true);
      });
      await clearRejects();
      return 0;
    } catch (e) {
      // صف واحد ابن حرام بيفشل الدفعة كلها: نرجع لصف صف عشان نعرف مين المشكلة
      logIt('MartIQ delta batch apply $table failed, falling back to row by row: $e');
      var bad = 0;
      for (final v in inserts) {
        try {
          await db.db.insert(table, v, conflictAlgorithm: ConflictAlgorithm.replace);
        } catch (e2) {
          bad++;
          logIt('MartIQ delta apply $table failed: $e2');
        }
      }
      for (final e2 in updates.entries) {
        try {
          await db.db.update(table, e2.value, where: 'sync_id = ?', whereArgs: [e2.key]);
        } catch (e3) {
          bad++;
          logIt('MartIQ delta apply $table failed: $e3');
        }
      }
      await clearRejects();
      return bad;
    }
  }

  /// للتستات بس: نفس استعلام الرفع بالظبط (الصفوف المؤهلة للرفع من مؤشر معيّن).
  @visibleForTesting
  Future<List<Map<String, Object?>>> pushEligibleForTest(ShopDb db, String table, String cursor) {
    final parts = _cursorParts(cursor);
    return db.db.rawQuery(
      'SELECT * FROM $table WHERE dirty = 1 AND ((updated_at > ?) OR (updated_at = ? AND sync_id > ?)) ORDER BY updated_at ASC, sync_id ASC LIMIT ?',
      [parts.$1, parts.$1, parts.$2, kChunk],
    );
  }

  /// للتستات بس: نفس اللي بيحصل بعد السحب — صفحة صفوف جاية من السيرفر.
  @visibleForTesting
  Future<int> applyPageForTest(ShopDb db, String table, List<Map<String, dynamic>> rows) async =>
      _applyPage(db, table, rows, await _columns(db, table));

  /// للتستات بس: تطبيق صف واحد بالطريقة القديمة (صف صف) للمقارنة.
  @visibleForTesting
  Future<void> applyRowForTest(ShopDb db, String table, Map<String, dynamic> row) async =>
      _applyRow(db, table, row, await _columns(db, table));

  Future<Set<String>> _columns(ShopDb db, String table) async {
    final rows = await db.db.rawQuery('PRAGMA table_info($table)');
    return rows.map((r) => '${r['name']}').toSet();
  }

  /// المزامنة الكاملة: رفع بدفعات، تنزيل بمؤشرات، وتقدّم حقيقي
  Future<String?> sync({bool manual = false}) async {
    if (running) return null;
    if (!cloudReady) return 'لا يوجد اتصال بالإنترنت';
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (auth.currentSession == null || user == null) return 'تحتاج إلى تسجيل الدخول مرة أخرى';
    final sessionKey = AccountStore.instance.sessionKey.trim().toLowerCase();
    if (sessionKey.isEmpty) return 'تحتاج إلى تسجيل الدخول مرة أخرى';
    if (ShopDb.instance.ownerKey != sessionKey) await ShopDb.instance.ensureFor(sessionKey);

    running = true;
    final client = Supabase.instance.client;
    final db = ShopDb.instance;
    final prefs = await SharedPreferences.getInstance();
    progress.value = const SyncProgress(phase: 'preparing');
    var uploaded = 0, downloaded = 0, rejectedCount = 0;
    try {
      // (١) عدد الصفوف المطلوب رفعها — للعدّاد الحقيقي
      final cursors = await _cursors(prefs);
      final tables = ShopDb.syncTables;
      // أول مزامنة بالنظام الجديد: كل صف محلي بياخد وقت الآن عشان يترفع مرة واحدة
      final firstRun = !(prefs.getBool(accountScopedKey(_ck('initialized'))) ?? false) && cursors.isEmpty;
      if (firstRun) {
        final stamp = utcIso(DateTime.now());
        for (final t in tables) {
          try {
            await db.db.update(t, {'updated_at': stamp});
          } catch (e) {
            logIt('MartIQ delta init $t: $e');
          }
        }
        await prefs.setBool(accountScopedKey(_ck('initialized')), true);
        logIt('MartIQ delta: first run, all local rows stamped for upload');
      }
      final pushCounts = <String, int>{};
      var toPush = 0;
      for (final t in tables) {
        final cur = _cursorParts(cursors[t] ?? kEpoch).$1;
        // الرفع للصفوف المعدّلة محليًا بس: الصفوف اللي جاية من السحب dirty = 0 وعمرها ما تترفع تاني
        final rows = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t WHERE dirty = 1 AND updated_at >= ?', [cur]);
        final n = ((rows.first['c'] as num?) ?? 0).toInt();
        pushCounts[t] = n;
        toPush += n;
      }
      progress.value = SyncProgress(phase: toPush > 0 ? 'uploading' : 'downloading', total: toPush > 0 ? toPush : 0);

      // (٢) الرفع: دفعات ٥٠٠ صف
      // تنظيف الرفض اللي سببه ترتيب التبعيات (كان قبل كده بيترفض بدل ما يتأجل)
      try {
        await db.db.delete('sync_rejects',
            where: "server_message LIKE ? OR server_message LIKE ? OR server_message LIKE ? OR server_message LIKE ?",
            whereArgs: ['%غير موجود في المخزون%', '%لا توجد بيعة مطابقة%', '%بيعة%', '%device_id%']);
      } catch (_) {}

      // ترتيب الرفع حسب التبعيات: الأصناف الأول، وبعدها اللي بيعتمد عليها
      const order = ['products', 'customers', 'suppliers', 'stock_moves', 'sales', 'returns', 'expenses', 'notes'];
      final ordered = <String>[...order.where(tables.contains), ...tables.where((t) => !order.contains(t))];

      // معرّف الصف → وقت التعديل اللي رفعناه، عشان نمسك الرجع الصدى بدقة
      final pushedIds = <String, Map<String, DateTime>>{};
      final devId = await deviceId();
      final devTag = await deviceTag();
      var pushed = 0;
      var failedChunks = 0;
      var productsPending = false;
      final tableErrors = <String, String>{};
      String chunkErr = '';
      for (final t in ordered) {
        if (SyncService.cancelRequested) {
          logIt('MartIQ delta: cancelled before table $t');
          break;
        }
        var freshCount = 0;
        try {
        // الأصناف لسه فيها صفوف؟ يبقى مانرفعش المرتجعات والمبيعات في اللفة دي
        if (productsPending && (t == 'sales' || t == 'returns' || t == 'stock_moves')) {
          logIt('MartIQ delta: $t deferred until products finish');
          continue;
        }
        // مؤشر مركّب (وقت + معرّف): صفوف كتير ممكن يكون ليها نفس الوقت بالظبط،
        // فالمقارنة بالوقت لوحده كانت بتعيد نفس الدفعة وتوقف الرفع.
        final cursorParts = _cursorParts(cursors[t] ?? kEpoch);
        var cur = cursorParts.$1;
        var curId = cursorParts.$2;
        final seen = <String>{};
        while (true) {
          final rows = await db.db.rawQuery(
            'SELECT * FROM $t WHERE dirty = 1 AND ((updated_at > ?) OR (updated_at = ? AND sync_id > ?)) ORDER BY updated_at ASC, sync_id ASC LIMIT ?',
            [cur, cur, curId, kChunk],
          );
          final fresh = rows.where((r) => !seen.contains('${r['sync_id']}')).toList();
          freshCount = fresh.length;
          if (fresh.isEmpty) break;
          for (final r in fresh) {
            seen.add('${r['sync_id']}');
            final pts = DateTime.tryParse(utcIso(r['updated_at']));
            if (pts != null) {
              (pushedIds[t] ??= <String, DateTime>{})['${r['sync_id']}'] = pts;
            }
          }
          final payload = <Map<String, dynamic>>[];
          for (final r in fresh) {
            payload.add(_pushPayload(t, r, user.id, devId, devTag));
          }
          // الدفعة الواحدة بتتعاد ٣ مرات لو الخطأ مؤقت (شبكة/مهلة) قبل ما نستسلم،
          // وأي فشل ما بيوقفش باقي الدفعات ولا باقي الجداول
          Map<String, dynamic> m = <String, dynamic>{};
          var chunkOk = false;
          for (var attempt = 1; attempt <= 3; attempt++) {
            try {
              final res = await client.rpc('sync_delta', params: {
                'p_push': {t: payload},
                'p_since': '1970-01-01T00:00:00Z',
                'p_max': 1,
              }).timeout(const Duration(seconds: 90));
              m = (res is Map) ? Map<String, dynamic>.from(res) : <String, dynamic>{};
              chunkOk = true;
              break;
            } catch (e) {
              logIt('MartIQ delta push $t chunk attempt $attempt failed: $e');
              if (attempt == 3 || !SyncService.isNetworkError(e)) {
                chunkErr = friendlyError(e);
                break;
              }
              await Future<void>.delayed(Duration(seconds: 2 * attempt));
            }
          }
          if (!chunkOk) {
            // الدفعة دي فشلت بعد المحاولات: نسجلها ونكمل الباقي بدل ما نوقف الجدول
            rejectedCount += fresh.length;
            failedChunks++;
            cur = '${fresh.last['updated_at']}';
            curId = '${fresh.last['sync_id']}';
            cursors[t] = cur;
            await _saveCursors(prefs, cursors);
            continue;
          }
          // صفوف معرّفاتها ملك حساب تاني: نولّد لها معرّف جديد محليًا وترتفع في اللفة الجاية
          final foreign = (m['foreign'] as List?) ?? const [];
          for (final f in foreign) {
            if (f is! Map) continue;
            final ft = '${f['table']}';
            final fid = '${f['id']}';
            try {
              await db.db.update(ft, {'sync_id': newUuid(), 'updated_at': utcIso(DateTime.now())},
                  where: 'sync_id = ?', whereArgs: [fid]);
              logIt('MartIQ delta: regenerated local id for $ft row owned by another account');
            } catch (e) {
              logIt('MartIQ delta foreign id fix $ft: $e');
            }
          }
          final rej = (m['rejected'] as List?) ?? const [];
          for (final e in rej) {
            if (e is! Map) continue;
            final msg = '${e['message']}';
            // مش رفض حقيقي: الصنف أو البيعة لسه ما وصلوش السيرفر — الصف يتأجل للفة الجاية
            final defer = msg.contains('غير موجود في المخزون') || msg.contains('لا توجد بيعة مطابقة') || msg.contains('MQS01');
            if (defer) {
              logIt('MartIQ delta: $t row deferred (dependency): $msg');
              continue;
            }
            rejectedCount++;
            await db.recordReject(table: t, row: {'sync_id': '${e['id']}', 'code': ''}, serverCode: '${e['code']}', message: msg);
          }
          // الصفوف اللي السيرفر استلمها: dirty = 0 عشان ما تترفعش تاني في أي مزامنة جاية.
          // المرفوض والمؤجل واللي اتعمل له معرّف جديد بيفضل dirty = 1 زي ما هو.
          final keepDirty = <String>{};
          for (final e in rej) {
            if (e is Map) keepDirty.add('${e['id']}');
          }
          for (final f in foreign) {
            if (f is Map) keepDirty.add('${f['id']}');
          }
          final pushedClean = fresh
              .map((r) => '${r['sync_id']}')
              .where((id) => id.isNotEmpty && !keepDirty.contains(id))
              .toList();
          if (pushedClean.isNotEmpty) {
            try {
              final marks = List.filled(pushedClean.length, '?').join(',');
              await db.db.rawUpdate('UPDATE $t SET dirty = 0 WHERE sync_id IN ($marks)', pushedClean);
            } catch (e) {
              logIt('MartIQ delta clear dirty $t: $e');
            }
          }
          final appliedN = (m['applied'] as num?)?.toInt() ?? 0;
          uploaded += appliedN;
          pushed += fresh.length;
          cur = '${fresh.last['updated_at']}';
          curId = '${fresh.last['sync_id']}';
          cursors[t] = cur;
          await _saveCursors(prefs, cursors);
          progress.value = SyncProgress(
            phase: 'uploading',
            done: pushed.clamp(0, toPush),
            total: toPush,
            uploaded: uploaded,
            rejected: rejectedCount,
          );
          if (fresh.length < kChunk) break;
        }
        if (chunkErr.isNotEmpty && !tableErrors.containsKey(t)) tableErrors[t] = chunkErr;
        if (t == 'products' && freshCount >= kChunk) productsPending = true;
        } catch (e) {
          // جدول واحد يفشل ما يوقفش باقي الجداول
          logIt('MartIQ delta push $t failed: $e');
          tableErrors[t] = friendlyError(e);
        }
      }

      // (٣) التنزيل: الصفوف اللي رفعها الجهاز ده في نفس الدورة بتتخطى،
      // فاللي بينزل = تغييرات أجهزة تانية بس (مفيش رجع صدى).
      var downTotal = 0;
      var applyFailed = false;
      var applyErrors = 0;
      progress.value = SyncProgress(phase: 'downloading', done: 0, total: 0, uploaded: uploaded, rejected: rejectedCount);
      var pages = 0;
      while (pages < 200) {
        if (SyncService.cancelRequested) {
          logIt('MartIQ delta: cancelled during download');
          break;
        }
        pages++;
        // إعادة محاولة مع تباعد على أخطاء الشبكة: reset/مهلة/انقطاع
        final res = await SyncService.withRetry(() => client.rpc('sync_pull', params: {
          'p_cursors': cursors.map((k, v) => MapEntry(k, _cursorPayload(v))),
          'p_max': kPage,
        }).timeout(const Duration(seconds: 90)));
        final m = (res is Map) ? Map<String, dynamic>.from(res) : <String, dynamic>{};
        final changes = (m['changes'] as Map?) ?? const {};
        final newCursors = (m['cursors'] as Map?) ?? const {};
        final account = (m['account'] as Map?) ?? const {};
        if (account.isNotEmpty) {
          await _saveAccountStatus(prefs, Map<String, dynamic>.from(account));
        }
        var rowsThisPage = 0;
        for (final entry in changes.entries) {
          final table = '${entry.key}';
          final list = (entry.value as List?) ?? const [];
          // جداول مش في نظام delta (زي source_products اللي بيتزامن بمساره القديم)
          // مالهاش أعمدة مزامنة محليًا. تطبيقها هنا كان بيرمي استثناء كل مزامنة،
          // والاستثناء ده كان بيصفّر المؤشرات فيعمل رفع كامل من جديد كل مرة.
          if (!tables.contains(table)) {
            rowsThisPage += list.length;
            continue;
          }
          final cols = await _columns(db, table);
          // صف رفعناه إحنا في نفس الدورة — رجع صدى، يتخطى بالمعرّف.
          // (السيرفر بيحط updated_at = now() في sync_stamp، فمقارنة الوقت مش بتنفع)
          final incoming = <Map<String, dynamic>>[];
          for (final raw in list) {
            if (raw is! Map) continue;
            final rid = '${raw['id']}';
            if (pushedIds[table]?.containsKey(rid) ?? false) continue;
            incoming.add(Map<String, dynamic>.from(raw));
          }
          try {
            // الصفحة كلها بتتطبق بدفعة واحدة جوه ترانزاكشن — بدل صف صف
            final bad = await _applyPage(db, table, incoming, cols);
            downloaded += incoming.length;
            if (bad > 0) {
              // صفوف ما اتطبقتش: لازم السحب يتكرر من الأول، وإلا المؤشر بيعديها وبتضيع خالص
              applyFailed = true;
              applyErrors += bad;
            }
            progress.value = SyncProgress(phase: 'applying', done: downloaded, total: downloaded, uploaded: uploaded, downloaded: downloaded, rejected: rejectedCount);
          } catch (e) {
            if (SyncService.isDatabaseClosed(e)) {
              logIt('MartIQ delta apply $table: local db closed, stopping quietly');
              SyncService.cancelRequested = true;
              break;
            }
            logIt('MartIQ delta apply $table failed: $e');
            applyFailed = true;
            applyErrors += incoming.length;
            downloaded += incoming.length;
          }
          rowsThisPage += list.length;
        }
        for (final e in newCursors.entries) {
          cursors['${e.key}'] =
              e.value is Map ? jsonEncode(e.value) : _normCursor('${e.value}');
        }
        await _saveCursors(prefs, cursors);
        progress.value = SyncProgress(phase: 'downloading', done: downloaded, total: downTotal, uploaded: uploaded, downloaded: downloaded, rejected: rejectedCount);
        final rem = (m['remaining'] as num?)?.toInt() ?? 0;
        downTotal = downloaded + rem;
        final more = m['more'] == true;
        if (!more || rowsThisPage == 0) break;
      }

      if (applyFailed) {
        // صفحة فيها صفوف ما اتطبقش: منسيبش المؤشر يعديها — السحب الجاي من الأول
        logIt('MartIQ delta: $applyErrors rows failed to apply, resetting cursors for a full re-pull');
        try {
          await prefs.remove(accountScopedKey(_ck('cursors')));
          await prefs.remove(accountScopedKey('delta_initialized'));
        } catch (_) {}
      }
      progress.value = SyncProgress(phase: 'done', done: 1, total: 1, uploaded: uploaded, downloaded: downloaded, rejected: rejectedCount);
      // الكتالوج («مصدري») والباركود: مسار منفصل مش في جداول دلتا.
      // من غير السطرين دول مايتزامنوش خالص (كانوا بيتنادوا من جسم قديم ميت).
      try {
        await db.syncSourceProducts(client, user.id);
      } catch (e) {
        logIt('MartIQ delta source_products: $e');
      }
      try {
        await db.syncProductBarcodes(client, user.id);
      } catch (e) {
        logIt('MartIQ delta barcodes: $e');
      }

      // جدول فشل في الرفع: ما نعلنش نجاح زائف، والسبب يظهر للمستخدم
      if (tableErrors.isNotEmpty) {
        final firstKey = tableErrors.keys.first;
        final firstMsg = tableErrors[firstKey]!;
        await SyncService.rememberSyncError('push $firstKey', firstMsg);
        final reason = syncErrorText('فشل رفع «${tableLabelAr(firstKey)}»: $firstMsg');
        progress.value = SyncProgress(
            phase: 'failed',
            done: 0,
            total: 0,
            uploaded: uploaded,
            downloaded: downloaded,
            rejected: rejectedCount,
            error: reason);
        return reason;
      }
      lastResult.value = 'تمت المزامنة: رفع $uploaded · نزّل $downloaded${rejectedCount > 0 ? ' · مرفوض $rejectedCount' : ''}';
      // أول نجاح بيمسح رسالة الفشل القديمة (كانت بتفضل للأبد)
      await SyncService.clearError();
      SyncService.lastSuccessAt = DateTime.now();
      return null;
    } catch (e) {
      logIt('MartIQ delta sync failed: $e');
      await SyncService.rememberSyncError('delta sync', e);
      final reason = syncErrorText(e);
      progress.value = SyncProgress(
          phase: 'failed',
          done: 0,
          total: 0,
          uploaded: uploaded,
          downloaded: downloaded,
          rejected: rejectedCount,
          error: reason);
      return reason;
    } finally {
      running = false;
      SyncService.cancelRequested = false;
    }
  }

  /// رفع كامل: بيختم كل الصفوف المحلية بوقت الآن ويصفّر مؤشرات الرفع،
  /// فأول مزامنة بعدها بترفع كل حاجة على السحابة من جديد.
  Future<int> forceFullUpload() async {
    final prefs = await SharedPreferences.getInstance();
    final db = ShopDb.instance;
    final stamp = utcIso(DateTime.now());
    var n = 0;
    for (final t in ShopDb.syncTables) {
      try {
        n += await db.db.update(t, {'updated_at': stamp, 'dirty': 1});
      } catch (e) {
        logIt('MartIQ force upload $t: $e');
      }
    }
    await prefs.remove(accountScopedKey(_ck('cursors')));
    await prefs.setBool(accountScopedKey(_ck('initialized')), true);
    await prefs.remove(accountScopedKey('last_pull'));
    logIt('MartIQ force upload: stamped $n rows');
    return n;
  }

  /// جسم الصف اللي بيتبعت للسيرفر
  /// نوع حركة المخزون اللي بيتبعت للسيرفر. لازم يبقى واحد من
  /// purchase/return_sale/return_purchase/adjust، وإلا السيرفر يرفض الصف.
  static String _moveKind(Map<String, Object?> r) {
    final t = '${r['type'] ?? ''}'.trim();
    if (t.isNotEmpty) return t;
    final k = '${r['kind'] ?? ''}'.trim();
    if (k.isNotEmpty) return k;
    return numOf(r['qty']) > 0 ? 'purchase' : 'return_purchase';
  }

  Map<String, dynamic> _pushPayload(String table, Map<String, Object?> r, String userId, String devId, String devTag) {
    final p = <String, dynamic>{
      'id': '${r['sync_id']}',
      'updated_at': utcIso(r['updated_at']),
      'created_at': utcIso(r['created_at']),
      'deleted': (r['deleted'] as int? ?? 0) == 1,
    };
    if (table == 'products') {
      p.addAll({
        'code': '${r['code']}',
        'name': '${r['name']}',
        'avg_cost': numOf(r['avg_cost']),
        'sale_price': numOf(r['sale_price']),
        'quantity': numOf(r['quantity']),
      });
    } else if (table == 'stock_moves') {
      p.addAll({
        'local_id': (r['local_id'] is int) ? r['local_id'] : DateTime.now().microsecondsSinceEpoch,
        'code': '${r['code']}',
        'qty': numOf(r['qty']),
        'unit_cost': numOf(r['unit_cost']),
        'total_cost': round2(numOf(r['total_cost'])),
        // الصفوف اللي جاية من السحب مالهاش عمود type محلي (السيرفر بيستخدم kind)،
        // فلو أخدنا من type بس كان الـkind بيطلع فاضي للكميات السالبة والسيرفر
        // بيرفضها بـcheck_violation. الترتيب: type المحلي، وبعده kind اللي نزل من السيرفر.
        'kind': _moveKind(r),
        'restored': (r['restored'] as int? ?? 0) == 1,
      });
      p['device_id'] = devId;
      final tq = r['target_qty'];
      if (tq != null) p['target_qty'] = numOf(tq);
    } else if (table == 'sales') {
      p.addAll({
        'local_id': (r['local_id'] is int) ? r['local_id'] : DateTime.now().microsecondsSinceEpoch,
        'code': '${r['code']}',
        'product_name': '${r['product_name']}',
        'qty': numOf(r['qty']),
        'unit_price': numOf(r['unit_price']),
        'unit_cost': numOf(r['unit_cost']),
        'revenue': round2(numOf(r['qty']) * numOf(r['unit_price'])),
        'gross_profit': round2(numOf(r['qty']) * (numOf(r['unit_price']) - numOf(r['unit_cost']))),
      });
      final ono = '${r['order_no'] ?? ''}'.trim();
      if (ono.isNotEmpty) p['order_no'] = ono;
      // السيرفر بيرفض الصف بدون device_id (NOT NULL)
      p['device_id'] = devId;
      final tag = '${r['device_tag'] ?? ''}'.trim();
      p['device_tag'] = tag.isNotEmpty ? tag : devTag;
    } else if (table == 'returns') {
      p.addAll({
        'code': '${r['code']}',
        'product_name': '${r['product_name']}',
        'kind': '${r['kind']}',
        'qty': numOf(r['qty']),
        'unit_price': numOf(r['unit_price']),
        'unit_cost': numOf(r['unit_cost']),
        // الإجمالي والربح بيتعاد حسابهم من قيم الصف نفسه بنفس معادلة الخادم:
        // الصفوف القديمة اللي الربح فيها محسوب بسعر/تكلفة غير اللي في الصف
        // كانت بتترفض من الخادم للأبد.
        'amount': returnAmountOf(numOf(r['qty']), numOf(r['unit_price'])),
        'profit_delta': returnProfitOf(numOf(r['qty']), numOf(r['unit_price']), numOf(r['unit_cost'])),
      });
      final reason = '${r['reason'] ?? ''}'.trim();
      if (reason.isNotEmpty) p['reason'] = reason;
    } else if (table == 'expenses') {
      p.addAll({
        'local_id': (r['local_id'] is int) ? r['local_id'] : DateTime.now().microsecondsSinceEpoch,
        'title': '${r['title']}',
        'amount': numOf(r['amount']),
        'paid': (r['paid'] as int? ?? 0) == 1,
      });
    } else if (table == 'customers' || table == 'suppliers') {
      p.addAll({'name': '${r['name']}', 'amount': numOf(r['amount']), 'paid': (r['paid'] as int? ?? 0) == 1});
      final note = '${r['note'] ?? ''}'.trim();
      if (note.isNotEmpty) p['note'] = note;
      final due = '${r['due_date'] ?? ''}'.trim();
      if (due.isNotEmpty) p['due_date'] = due;
    } else if (table == 'notes') {
      // المحتوى لازم يكون JSON صالح. لو التخزين المحلي قديم/بايت، بنبعت {} بدل ما
      // الاستثناء يطبع نص الملاحظة في رسالة الخطأ ويمنع رفع الملاحظات كلها.
      Object content = const <String, dynamic>{};
      final rawContent = '${r['content'] ?? ''}'.trim();
      if (rawContent.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawContent);
          if (decoded is Map || decoded is List) content = decoded;
        } catch (_) {
          logIt('MartIQ push notes: content is not valid JSON, sending empty document');
        }
      }
      p.addAll({
        'note_key': '${r['note_key']}',
        'title': '${r['title'] ?? ''}',
        'plain_text': '${r['plain_text'] ?? ''}',
        'content': content,
      });
    }
    return p;
  }

  Future<void> _saveAccountStatus(SharedPreferences prefs, Map<String, dynamic> a) async {
    await prefs.setString(accountScopedKey(_ck('account')), jsonEncode(a));
    accountStatus.value = a;
    await prefs.setInt(accountScopedKey(_ck('account_at')), DateTime.now().millisecondsSinceEpoch);
  }

  /// قراءة حالة الحساب المحفوظة (للعرض أوفلاين)
  Future<Map<String, dynamic>> savedAccount(SharedPreferences prefs) async {
    final raw = prefs.getString(accountScopedKey(_ck('account')));
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw);
      if (m is Map) return Map<String, dynamic>.from(m);
    } catch (_) {}
    return {};
  }
}


/// ==================== بوابة الفترة التجريبية ====================
/// الحالة بتيجي من السيرفر مع كل مزامنة، وبتتخزن محليًا. أوفلاين بنحسب الوقت
/// المنقضي من وقت السيرفر اللي اتخزن، مش من ساعة الجهاز لوحدها.
class TrialState {
  const TrialState({this.blocked = false, this.reason = '', this.daysLeft, this.trialEnds, this.needsConnection = false});
  final bool blocked;
  final String reason;           // expired | blocked | needs_connection
  final int? daysLeft;
  final DateTime? trialEnds;
  final bool needsConnection;

  String get title {
    switch (reason) {
      case 'expired': return 'انتهت الفترة التجريبية';
      case 'blocked': return 'الحساب موقوف';
      case 'needs_connection': return 'يلزم اتصال بالإنترنت';
      default: return '';
    }
  }

  String get message {
    switch (reason) {
      case 'expired':
        return trialEnds == null
            ? 'انتهت فترة الاستخدام. يرجى التواصل معنا لتجديد الاشتراك.'
            : 'انتهت الفترة التجريبية في ${DateFormat('yyyy/MM/dd').format(trialEnds!.toLocal())}. يرجى التواصل معنا لتجديد الاشتراك.';
      case 'blocked': return 'تم إيقاف هذا الحساب. يرجى التواصل معنا.';
      case 'needs_connection': return 'مرت أكثر من ٧ أيام بدون اتصال، ولا يمكن التحقق من حالة الاشتراك. يرجى الاتصال بالإنترنت مرة واحدة.';
      default: return '';
    }
  }
}

/// حساب الحالة من آخر بيانات محفوظة + الوقت المنقضي محليًا
TrialState computeTrialState(Map<String, dynamic> acct, int savedAtMs) {
  if (acct.isEmpty) return const TrialState(); // مفيش بيانات: ما نمنعش
  final status = '${acct['status'] ?? 'active'}';
  final ends = DateTime.tryParse('${acct['trial_ends_at'] ?? ''}')?.toUtc();
  final serverNow = DateTime.tryParse('${acct['server_now'] ?? ''}')?.toUtc();
  final nowLocal = DateTime.now();
  var savedAt = DateTime.fromMillisecondsSinceEpoch(savedAtMs == 0 ? nowLocal.millisecondsSinceEpoch : savedAtMs);
  // ساعة الجهاز رجعت لورا؟ منسمحش بتمديد: بنعتبر الوقت واقف عند لحظة الحفظ
  if (nowLocal.isBefore(savedAt)) savedAt = nowLocal;
  final elapsed = nowLocal.difference(savedAt);
  final effectiveNow = (serverNow ?? savedAt.toUtc()).add(elapsed);
  if (status == 'blocked') return TrialState(blocked: true, reason: 'blocked', trialEnds: ends);
  if (ends != null && effectiveNow.isAfter(ends)) {
    return TrialState(blocked: true, reason: 'expired', trialEnds: ends, daysLeft: 0);
  }
  if (elapsed.inDays >= 7) {
    return TrialState(blocked: true, reason: 'needs_connection', trialEnds: ends);
  }
  // الأيام بتتقرب لفوق: «فاضل ٥ أيام» مش ٤ و٢٣ ساعة
  final days = ends == null ? null : (ends.difference(effectiveNow).inMinutes / 1440).ceil().clamp(0, 100000);
  return TrialState(daysLeft: days, trialEnds: ends);
}

/// شاشة الحجب
class TrialBlockPage extends StatelessWidget {
  const TrialBlockPage({super.key, required this.state, this.onRetry});
  final TrialState state;
  final Future<void> Function()? onRetry;
  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    body: Center(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 64, height: 64, decoration: BoxDecoration(color: warnInk.withValues(alpha: .12), shape: BoxShape.circle),
          child: Icon(Icons.lock_clock_rounded, size: 34, color: warnInk)),
        const SizedBox(height: 16),
        Text(state.title, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy)),
        const SizedBox(height: 8),
        Text(state.message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.7, color: muted)),
        const SizedBox(height: 20),
        if (onRetry != null)
          FilledButton.icon(
            onPressed: () async { await onRetry!(); },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('إعادة المحاولة'),
            style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 46)),
          ),
      ]),
    )),
  ));
}

class SyncService {
  static bool running = false;
  /// بيتفعّل لما نطلب من المزامنة توقف بهدوء (تبديل حساب أو حذف ملف البيانات).
  static bool cancelRequested = false;

  /// قاعدة الجهاز اتقفلت في نص الشغل (sqflite: database_closed) — مش خطأ بيانات
  /// ولا خطأ صلاحيات، ومينفعش يظهر للمستخدم كخطأ مزامنة.
  static bool isDatabaseClosed(Object e) => '$e'.toLowerCase().contains('database_closed');

  /// مزامنة شغالة دلوقتي — أي حاجة بتقفل ملف البيانات لازم تستناها.
  static bool get syncActive => running || DeltaSync.instance.running;

  /// بيطلب من أي مزامنة شغالة توقف بهدوء ويستنى لحد ما تسيب الملف.
  static Future<void> stopForDbSwitch() async {
    if (!syncActive) return;
    cancelRequested = true;
    await waitIdle(timeout: const Duration(seconds: 10));
  }
  /// بيتفعّل أثناء «حذف جميع بيانات الحساب» عشان المزامنة ما ترفعش البيانات تاني
  /// في نص الحذف ولا بعده. أي مزامنة أو سحب بيتجاهل نفسه وهو مفعّل.
  static bool paused = false;
  static String lastSyncLabel = '';
  /// آخر سبب حقيقي للفشل — بنحفظه عشان يبان للمستخدم وينسخه ويبعته.
  static String lastErrorDetail = '';

  /// أخطاء الشبكة بس — اللي بتستاهل إعادة محاولة (مش رفض من السيرفر ولا خطأ بيانات).
  static bool isNetworkError(Object e) {
    if (e is SocketException || e is TimeoutException || e is HttpException) return true;
    final m = '$e'.toLowerCase();
    return m.contains('clientexception') || m.contains('software caused connection abort') ||
        m.contains('connection closed') || m.contains('connection reset') ||
        m.contains('connection abort') || m.contains('failed host lookup') ||
        m.contains('socketexception') || m.contains('network is unreachable') ||
        m.contains('connection refused') || m.contains('timed out') ||
        m.contains('timeout') || m.contains('xmlhttprequest error') || m.contains('connection attempt failed');
  }

  /// إعادة المحاولة مع تباعد: ٢ ثانية، ٥، ١٠ — قبل ما نعتبر الصف مرفوض.
  static Future<T> withRetry<T>(Future<T> Function() run, {int tries = 3}) async {
    const waits = <int>[2, 5, 10];
    var attempt = 0;
    while (true) {
      try {
        return await run();
      } catch (e) {
        if (!isNetworkError(e) || attempt >= tries - 1) rethrow;
        logIt('MartIQ sync: network error, retry ${attempt + 1} in ${waits[attempt]}s — $e');
        await Future<void>.delayed(Duration(seconds: waits[attempt]));
        attempt++;
      }
    }
  }

  /// بنستنى أي مزامنة شغالة تخلص قبل المسح، عشان مايرفعش حاجة في النص.
  static Future<void> waitIdle({Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (syncActive && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  /// مسح رسالة الخطأ: من الذاكرة ومن التخزين، وبيرجّع الواجهة تتحدث فورًا.
  static Future<void> clearError() async {
    lastErrorDetail = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(accountScopedKey('sync_last_error'));
    } catch (_) {}
    refreshTick.value++;
  }

  static Future<void> _rememberError(String where, Object e) async {
    if (isDatabaseClosed(e)) {
      // قاعدة الجهاز اتقفلت في النص: المزامنة توقف بهدوء وتتكرر بعدين
      logIt('MartIQ sync: local db closed during $where — stopping quietly');
      cancelRequested = true;
      return;
    }
    lastErrorDetail = '[$where] $e';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('sync_last_error'), lastErrorDetail);
    } catch (_) {}
  }

  /// تسجيل خطأ صف من برّه SyncService (رفع «مصدري» والباركود).
  static Future<void> rememberSyncError(String where, Object e) => _rememberError(where, e);

  /// وقت «آخر مزامنة»: بيتكتب بعد أي دورة تخلص، حتى لو جدول فشل.
  static Future<void> _stampSyncLabel() async {
    lastSyncLabel = DateFormat('HH:mm').format(DateTime.now());
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('last_sync_label'), lastSyncLabel);
    } catch (e) {
      logIt('MartIQ sync label: $e');
    }
  }

  /// السيرفر بيرفض حذف بيعة لأن المرتجعات عليها أكتر من المبيعات الباقية، وبيرجع رسالة عربية واضحة
  static bool _isSaleHasReturnError(Object e) {
    final m = e is PostgrestException ? '${e.message}' : '$e';
    return m.contains('لا يمكن حذف عملية بيع لها مرتجع');
  }

  /// خطأ نهائي في الصف نفسه (قيد أو تحقق) — مش نت ومش هيصلح بإعادة المحاولة.
  /// السيرفر بيرفض مرتجع البيع لحد ما يلاقي بيعة مطابقة للصنف.
  /// دي مش مشكلة بيانات: مجرد ترتيب، فبتتأجل بدل ما تتحجز أو تظهر كخطأ للمستخدم.
  static bool _isReturnWaitingForSale(Object e) {
    final m = '$e';
    return m.contains('لا توجد بيعة') || m.contains('مينفعش يتسجل مرتجع') || m.contains('الكمية المرتجعة') || m.contains('من غير بيعة');
  }

  /// مهلة من الخادم على الطلب نفسه (statement timeout) — مش رفض للصف ومش قطع نت.
  static bool _isServerTimeout(Object e) {
    if (e is! PostgrestException) return false;
    if ('${e.code ?? ''}'.trim() == '57014') return true;
    final m = '${e.message}'.toLowerCase();
    return m.contains('timeout') || m.contains('canceling statement');
  }

  static bool _isPermanentRowError(Object e) {
    if (e is! PostgrestException) return false;
    final code = '${e.code ?? ''}'.trim();
    if (code.isEmpty) return false;
    // 23xxx قيود وقاعدة البيانات، 22xxx قيمة مش صالحة، 42xxx عمود/دالة مش موجودة
    if (code.startsWith('23') || code.startsWith('22')) return true;
    if (code == 'PGRST204' || code == 'PGRST102') return true;
    return false;
  }

  /// كود الخطأ اللي جاي من السيرفر (MQS01/MQS02/MQS03 أو أي كود Postgres).
  static String _serverCode(Object e) {
    if (e is PostgrestException) return '${e.code ?? ''}'.trim().toUpperCase();
    return '';
  }

  /// رسالة السيرفر العربي لو موجودة، وإلا رسالة عامة.
  /// رسالة الرفض اللي بتظهر للمستخدم: عربية فصحى قصيرة، من غير أي تفاصيل تقنية.
  /// النص التقني بيتحفظ في سجل التشخيص بس.
  static String _serverMessage(Object e, {String? table}) {
    final raw = e is PostgrestException ? '${e.message}'.trim() : '$e'.trim();
    if (raw.isNotEmpty) logIt('MartIQ sync server message (${table ?? '-'}): $raw');
    switch (table) {
      case 'stock_moves': return 'تعذر رفع حركة المخزون، سنعيد المحاولة تلقائيًا';
      case 'sales': return 'تعذر رفع عملية البيع، سنعيد المحاولة تلقائيًا';
      case 'returns': return 'تعذر رفع المرتجع، سنعيد المحاولة تلقائيًا';
      case 'expenses': return 'تعذر رفع المصروف، سنعيد المحاولة تلقائيًا';
      case 'products': return 'تعذر رفع الصنف، سنعيد المحاولة تلقائيًا';
      case 'customers': return 'تعذر رفع حساب العميل، سنعيد المحاولة تلقائيًا';
      case 'suppliers': return 'تعذر رفع حساب المورد، سنعيد المحاولة تلقائيًا';
    }
    return 'تعذر رفع البيانات، سنعيد المحاولة تلقائيًا';
  }

  static bool _isPermissionError(Object e) {
    final m = '$e'.toLowerCase();
    return m.contains('permission denied') || m.contains('42501') || m.contains('row-level security') || m.contains('jwt expired') || m.contains('pgrst301');
  }

  static RealtimeChannel? _syncChannel;
  static String? _syncChannelUid;
  static Timer? _realtimeRetry;
  static int _realtimeBackoff = 2;
  static final Map<String, Timer> _pullDebounce = {};

  /// اشتراك لحظي على التسع جداول: أي تغيير → سحب جزئي للجدول ده بس بعد ثانية.
  static void startRealtimeWatch() {
    // الاشتراك اللحظي القديم مش مستخدم في نظام delta.
    return;
    // ignore: dead_code
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    if (_syncChannel != null && _syncChannelUid == uid) return;
    _realtimeRetry?.cancel();
    _realtimeRetry = null;
    try { _syncChannel?.unsubscribe(); } catch (_) {}
    _syncChannel = null;
    _syncChannelUid = uid;
    try {
      var ch = client.channel('martiq-sync-$uid');
      for (final table in ShopDb.syncTables) {
        ch = ch.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
          callback: (_) => _scheduleTablePull(table),
        );
      }
      _syncChannel = ch.subscribe((status, error) {
        if (status == RealtimeSubscribeStatus.subscribed) {
          _realtimeBackoff = 2;
          logIt('MartIQ realtime: subscribed');
          return;
        }
        if (status == RealtimeSubscribeStatus.channelError ||
            status == RealtimeSubscribeStatus.closed ||
            status == RealtimeSubscribeStatus.timedOut) {
          logIt('MartIQ realtime: $status $error');
          _scheduleRealtimeRetry();
        }
      });
    } catch (e) {
      logIt('MartIQ realtime watch: $e');
      _scheduleRealtimeRetry();
    }
  }

  /// إعادة الاشتراك بـbackoff (٢، ٤، ٨، ١٦، ٣٠ ثانية — سقف ٣٠).
  static void _scheduleRealtimeRetry() {
    if (_realtimeRetry != null) return;
    final delay = Duration(seconds: _realtimeBackoff);
    _realtimeBackoff = (_realtimeBackoff * 2).clamp(2, 30);
    _realtimeRetry = Timer(delay, () {
      _realtimeRetry = null;
      try { _syncChannel?.unsubscribe(); } catch (_) {}
      _syncChannel = null;
      _syncChannelUid = null;
      startRealtimeWatch();
    });
  }

  /// ثانية بعد آخر حدث على الجدول: سحب جزئي للجدول ده بس.
  static void _scheduleTablePull(String table) {
    _pullDebounce[table]?.cancel();
    _pullDebounce[table] = Timer(const Duration(seconds: 1), () {
      _pullDebounce.remove(table);
      unawaited(pullTableNow(table));
    });
  }

  /// سحب جزئي لجدول واحد (من علامته) — بيرجع بعد ما الشاشات تتحدث.
  static Future<void> pullTableNow(String table) async {
    if (paused) return;
    // مفيش سحب جدول كامل هنا: أي حدث بيدخل على مزامنة delta بمؤشرات،
    // والسحب بياخد صفحة محدودة من sync_pull.
    _scheduleDeltaSync();
  }

  static Timer? _deltaSyncDebounce;
  static DateTime _lastDeltaSync = DateTime.fromMillisecondsSinceEpoch(0);

  /// مزامنة delta واحدة بعد تهدئة — عشان عشرات أحداث الـrealtime ما يعملوش عشرات السحبات.
  static void _scheduleDeltaSync() {
    if (paused) return;
    _deltaSyncDebounce?.cancel();
    final sinceLast = DateTime.now().difference(_lastDeltaSync);
    final wait = sinceLast < const Duration(seconds: 5)
        ? const Duration(seconds: 5) - sinceLast
        : const Duration(milliseconds: 800);
    _deltaSyncDebounce = Timer(wait, () {
      _deltaSyncDebounce = null;
      if (paused || DeltaSync.instance.running || running) return;
      _lastDeltaSync = DateTime.now();
      unawaited(DeltaSync.instance.sync());
    });
  }

  static Timer? _pullTick;
  static bool _tickBusy = false;
  static int _tickCount = 0;

  /// سحب دوري خفيف كل ١٥ ثانية وهو في المقدمة — شبكة أمان لو الاشتراك اللحظي مات.
  /// لو سحب سابق لسه شغال بيتخطى الدورة (مفيش تراكم).
  static void startPullTick() {
    // المسار القديم (سحب بمؤشر لكل جدول) اتشال — المزامنة بقت delta بمؤشرات.
    return;
    // ignore: dead_code
    if (_pullTick != null) return;
    _pullTick = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (paused || running || _tickBusy) return;
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      _tickBusy = true;
      try {
        // جلسة واحدة لكل حساب: كل ٣٠ ثانية نتأكد إن الجلسة دي لسه الحالية
        _tickCount++;
        if (_tickCount % 2 == 0) {
          await guardSession();
          if (client.auth.currentUser == null) return;
        }
        // رفع اللي متغيّر + سحب جزئي بالـcursor. الكتابة محلية فورًا،
        // والدورة دي بترفع أول ما النت يرجع (أقصى تأخير ١٥ ثانية).
        await syncNow();
      } catch (e) {
        logIt('MartIQ sync tick: $e');
      } finally {
        _tickBusy = false;
      }
    });
  }

  static void stopPullTick() {
    _pullTick?.cancel();
    _pullTick = null;
  }

  static void stopRealtimeWatch() {
    _realtimeRetry?.cancel();
    _realtimeRetry = null;
    for (final t in _pullDebounce.values) { t.cancel(); }
    _pullDebounce.clear();
    try { _syncChannel?.unsubscribe(); } catch (_) {}
    _syncChannel = null;
    _syncChannelUid = null;
  }

  /// رجوع التطبيق للمقدمة: اشتراك جديد + سحب جزئي لكل جدول (اللي فات وقت القطع).
  static void resumeRealtime() {
    startRealtimeWatch();
    startPullTick();
    for (final table in ShopDb.syncTables) {
      unawaited(pullTableNow(table));
    }
  }

  // الأسماء القديمة — الصفحات بتناديها.
  static void startServerStockWatch() => startRealtimeWatch();
  static void stopServerStockWatch() => stopRealtimeWatch();

  /// سحب الأصناف بس (رخيص) — من الاشتراك اللحظي أو المؤقت.
  static Future<void> pullProductsOnly() async {
    if (paused) return;
    if (!AccountStore.instance.stockServer || running) return;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) return;
    // مفيش «هات كل الأصناف» تاني: نفس مزامنة delta بمؤشر، بتهديء وبتاخد صفحة محدودة.
    _scheduleDeltaSync();
  }

  /// تثبيت الكميات الافتتاحية على السيرفر — بشرطين:
  /// (١) سحب كامل ناجح قبلها (مفيش pending_full_pull)، (٢) الأصناف اللي بكمية أكبر من صفر بس.
  /// كده مفيش صنف بيتثبت على صفر ولا على كمية ناقصة، ولو القايمة المحلية مش جاهزة يتأجل.
  static Future<bool> _claimStockIfSafe({required dynamic client}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pulledBefore = (prefs.getString(accountScopedKey('last_pull')) ?? '').isNotEmpty;
      final pendingFull = prefs.getBool(accountScopedKey('pending_full_pull')) ?? false;
      final products = await ShopDb.instance.products();
      final ready = products.where((p) => numOf(p['quantity']) > 0).toList();
      if (!pulledBefore || pendingFull || ready.isEmpty) {
        logIt('MartIQ claim stock deferred: rows=${products.length} ready=${ready.length} pulled=$pulledBefore pending=$pendingFull');
        return false;
      }
      for (var i = 0; i < ready.length; i += 200) {
        final chunk = ready.skip(i).take(200).map((p) => {'code': '${p['code']}', 'qty': numOf(p['quantity'])}).toList();
        await client.rpc('martiq_claim_stock', params: {'p_items': chunk});
      }
      logIt('MartIQ claim stock: claimed ${ready.length} of ${products.length} products');
      return true;
    } catch (e) {
      logIt('MartIQ claim stock: $e');
      return false;
    }
  }

  /// تفعيل موديل المخزون على السيرفر + قفل الكميات الافتتاحية (يستخدم عند MQS03 فقط).
  static Future<bool> ensureServerStockReady() async {
    try {
      final client = Supabase.instance.client;
      await client.rpc('martiq_enable_server_stock');
      AccountStore.instance.stockServer = true;
      await _claimStockIfSafe(client: client);
      return true;
    } catch (e) {
      logIt('MartIQ enable server stock: $e');
      return false;
    }
  }

  /// رفض قاعدة عمل من السيرفر (رسالة عربية) مش مشكلة شبكة: الصف بيترجع زي ما كان.
  static bool _isDeleteRefused(Object e) {
    if (_isSaleHasReturnError(e)) return true;
    final m = e is PostgrestException ? '${e.message}' : '$e';
    return RegExp(r'[\u0600-\u06FF]').hasMatch(m);
  }

  /// تكرار المفتاح الفريد (user_id, local_id) معناه إن العملية اتسجلت خلاص — مش خطأ.
  static bool _isDuplicateError(Object e) {
    if (e is PostgrestException) {
      if ('${e.code ?? ''}' == '23505') return true;
      final m = '${e.message}'.toLowerCase();
      return m.contains('duplicate key') || m.contains('already exists');
    }
    final m = '$e'.toLowerCase();
    return m.contains('duplicate key') || m.contains('23505');
  }

  /// علامة السحب لكل جدول: آخر updated_at جاي من السيرفر واتطبق فعلاً.
  static String _pullMarkKey(String table) => accountScopedKey('last_pull_$table');
  static const String _pullEpoch = '1970-01-01T00:00:00.000Z';

  /// سحب جدول واحد من علامته. بيرجع العلامة الجديدة، أو null لو فشل.
  /// [full] = من الأول خالص (أول مزامنة بعد الترقية، أو شبكة الأمان الأسبوعية).
  static Future<String?> _pullTable(dynamic client, ShopDb db, SharedPreferences prefs, String table,
      {bool full = false, List<String>? failed}) async {
    final key = _pullMarkKey(table);
    final from = full ? _pullEpoch : (prefs.getString(key) ?? _pullEpoch);
    var newest = from;
    var offset = 0;
    while (true) {
      List<dynamic> data;
      try {
        // gte مش gt: ممكن أكتر من صف يبقى ليهم نفس updated_at على الحد، و gt كان هيفوّتهم.
        // التكرار الناتج مش مشكلة — تطبيق الصف عندنا idempotent.
        var q = client.from(table).select();
        if (!full) q = q.gte('updated_at', from);
        data = await q.order('updated_at', ascending: true).range(offset, offset + 499);
      } catch (e) {
        logIt('MartIQ pull $table failed: $e');
        if (isAccessGateError(e)) { await AccountStore.instance.blockForInviteAccess(); }
        if (await AccountStore.instance.handleExpiredSession(e)) { /* الجلسة انتهت */ }
        AccountStore.instance.notePermissionError(e);
        if (lastErrorDetail.isEmpty) await _rememberError('pull $table', e);
        if (failed != null && !failed.contains(table)) failed.add(table);
        return null;
      }
      for (final raw in (data as List)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final ts = '${row['updated_at']}';
        if (ts.compareTo(newest) > 0) newest = ts;
        try {
        if (table == 'products') {
          await db.applyRemoteProduct(row);
        } else if (table == 'stock_moves') {
          await db.applyRemoteRow(table, row, ['code', 'qty', 'unit_cost', 'total_cost', 'created_at']);
        } else if (table == 'sales') {
          await db.applyRemoteRow(table, row, ['code', 'product_name', 'qty', 'unit_price', 'unit_cost', 'revenue', 'gross_profit', 'created_at', 'order_no']);
        } else if (table == 'expenses') {
          await db.applyRemoteRow(table, row, ['title', 'amount', 'due_date', 'paid', 'created_at']);
        } else if (table == 'customers' || table == 'suppliers') {
          await db.applyRemoteRow(table, row, ['name', 'amount', 'due_date', 'note', 'paid', 'created_at']);
        } else if (table == 'returns') {
          await db.applyRemoteRow(table, row, ['code', 'product_name', 'kind', 'qty', 'unit_price', 'unit_cost', 'amount', 'profit_delta', 'reason', 'created_at', 'stock_applied']);
        } else if (table == 'notes') {
          await db.applyRemoteNote(row);
        }
        } catch (e) {
          if (isDatabaseClosed(e)) {
            // الملف اتقفل في نص التطبيق: نوقف بهدوء، والصفوف هتنزل في المزامنة الجاية
            logIt('MartIQ apply $table: local db closed, stopping quietly');
            cancelRequested = true;
            return null;
          }
          logIt('MartIQ apply $table failed: $e');
          AccountStore.instance.notePermissionError(e);
          if (lastErrorDetail.isEmpty) await _rememberError('apply $table', e);
          if (failed != null && !failed.contains(table)) failed.add(table);
        }
      }
      if ((data as List).length < 500) break;
      offset += 500;
    }
    // علامة في المستقبل معناها ساعة بايظة: نرجّع للصفر عشان السحب الجاي يبقى كامل
    final parsed = DateTime.tryParse(newest);
    if (parsed != null && parsed.isAfter(DateTime.now().toUtc().add(const Duration(minutes: 5)))) {
      logIt('MartIQ pull $table: mark in the future, resetting');
      await prefs.setString(key, _pullEpoch);
      return _pullEpoch;
    }
    await prefs.setString(key, newest);
    return newest;
  }

  /// سحب كل الجداول: كامل أو جزئي (كل جدول من علامته).
  static Future<void> _pullAllTables(dynamic client, ShopDb db, SharedPreferences prefs,
      {required bool full, List<String>? failed}) async {
    for (final table in ShopDb.syncTables) {
      await _pullTable(client, db, prefs, table, full: full, failed: failed);
    }
  }

  /// وقت آخر مزامنة نجحت — بيتستخدم لفاصل مزامنة الرجوع من الخلفية.
  static DateTime? lastSuccessAt;

  static Future<String?> syncNow() async {
    if (paused) return null;
    if (running) return null;
    // المسار الجديد (delta) — مفيش dirty ولا طابور
    final res = await DeltaSync.instance.sync();
    if (res == null) lastSyncLabel = DateFormat('HH:mm').format(DateTime.now());
    return res;
    if (!cloudReady) return 'بانتظار الاتصال بالإنترنت';
    final auth = Supabase.instance.client.auth;
    final user = auth.currentUser;
    if (auth.currentSession == null || user == null) return 'تحتاج إلى تسجيل الدخول مرة أخرى';
    final sessionKey = AccountStore.instance.sessionKey.trim().toLowerCase();
    if (sessionKey.isEmpty) return 'تحتاج إلى تسجيل الدخول مرة أخرى';
    if (ShopDb.instance.ownerKey != sessionKey) {
      try {
        await ShopDb.instance.ensureFor(sessionKey);
      } catch (e) {
        logIt('MartIQ sync db align: $e');
      }
      if (ShopDb.instance.ownerKey != sessionKey) return 'تحتاج إلى تسجيل الدخول مرة أخرى';
    }
    running = true;
    lastErrorDetail = '';
    try {
      final db = ShopDb.instance;
      await db.ensureSyncIds();
      final prefs = await SharedPreferences.getInstance();
      final client = Supabase.instance.client;

      final failed = <String>[];
      var sessionGone = false;
      var accessGone = false;
      for (final table in ShopDb.syncTables) {
        final done = <String>[];
        var retried = false;
        var rows = <Map<String, Object?>>[];
        try {
        rows = await db.dirtyRows(table);
        // مرتجع البيع محتاج البيع بتاعه يكون على السيرفر الأول.
        // طول ما فيه مبيعات لسه ما اترفعتش، بنأجل مرتجعات البيع بدل ما السيرفر يرفضها.
        var salesPending = false;
        if (table == 'returns') {
          try {
            final pc = await db.db.rawQuery("SELECT COUNT(*) AS c FROM sales WHERE dirty = 1 AND sync_id NOT IN (SELECT sync_id FROM sync_rejects)");
            salesPending = (((pc.first['c'] as num?) ?? 0).toInt()) > 0;
            // أي مرتجع اتحجز قبل كده بسبب إن البيعة مش موجودة على السيرفر يرجع للطابور
            await db.db.delete('sync_rejects', where: "table_name = 'returns' AND (server_message LIKE ? OR server_message LIKE ?)", whereArgs: ['%بيعة%', '%مرتجع%']);
          } catch (e) {
            logIt('MartIQ sync: returns pre-check failed: $e');
          }
        }
        for (final row in rows) {
          if (table == 'returns' && salesPending && '${row['kind']}' != 'purchase') {
            // مردود البيع مستني مبيعته ترفع: الصف يتخطى (يفضل معلّق) وما يوقفش مردودات الشراء بعده
            logIt('MartIQ sync: sale return deferred until sales are uploaded');
            continue;
          }
          final payload = <String, dynamic>{
            'id': '${row['sync_id']}',
            'user_id': user.id,
            'created_at': utcIso(row['created_at']),
            'deleted': (row['deleted'] as int? ?? 0) == 1,
          };
          if (table == 'sales' || table == 'stock_moves') {
            // local_id على السيرفر bigint: لازم رقم، وأي UUID قديم بيتحول لرقم
            final rawLocal = row['local_id'] ?? row['sync_id'];
            final asInt = rawLocal is int ? rawLocal : int.tryParse('$rawLocal');
            payload['local_id'] = asInt ?? DateTime.now().microsecondsSinceEpoch;
          }
          if (table == 'products') {
            payload.addAll({
              'code': '${row['code']}',
              'name': '${row['name']}',
              'avg_cost': numOf(row['avg_cost']),
              'sale_price': numOf(row['sale_price']),
            });
            // عقد المخزون §10: في موديل السيرفر الكمية ملك السيرفر، فمبنرفعش كمية مطلقة
            // لصنف موجود عليه في الأساس (لو رفعناها بيترجعها زي ما هي). الصنف الجديد بس هو
            // اللي بيتبعت بكميته عشان يتعمل عندنا صح.
            if (!(AccountStore.instance.stockServer && row['remote_updated_at'] != null)) {
              payload['quantity'] = numOf(row['quantity']);
            }
          } else if (table == 'stock_moves') {
            payload.addAll({
              'code': '${row['code']}',
              'qty': numOf(row['qty']),
              'unit_cost': numOf(row['unit_cost']),
              'total_cost': round2(numOf(row['total_cost'])),
            });
            // صف مستورد من نسخة احتياطية: السيرفر ما يطبّقش الكمية تاني
            if ((row['restored'] as int? ?? 0) == 1) payload['restored'] = true;
            // الجرد بيكتب الكمية النهائية كمان: السيرفر بيظبط عليها بدل الفرق
            final tq = row['target_qty'];
            if (tq != null) payload['target_qty'] = numOf(tq);
            // السيرفر محتاج نوع الحركة: purchase / return_sale / return_purchase / adjust
            final kind = '${row['type'] ?? ''}'.trim();
            payload['kind'] = kind.isNotEmpty ? kind : (numOf(row['qty']) > 0 ? 'purchase' : '');
            // الجرد لازم يتبعت ومعاه الجهاز ووقت العدّاد (created_at) عشان السيرفر
            // يطبق الكمية النهائية بس لو الجرد أحدث من آخر حركة على الصنف
            payload['device_id'] = await deviceId();
          } else if (table == 'sales') {
            payload.addAll({
              'code': '${row['code']}',
              'product_name': '${row['product_name']}',
              'qty': numOf(row['qty']),
              'unit_price': numOf(row['unit_price']),
              'unit_cost': numOf(row['unit_cost']),
              // بنعيد حساب الإجمالي من الكمية × السعر قبل الرفع: الصفوف القديمة
              // اللي اتسجلت بتقريب مختلف كانت بتترفض من السيرفر للأبد.
              'revenue': round2(numOf(row['qty']) * numOf(row['unit_price'])),
              'gross_profit': round2(numOf(row['qty']) * (numOf(row['unit_price']) - numOf(row['unit_cost']))),
            });
            final ono = '${row['order_no'] ?? ''}'.trim();
            if (ono.isNotEmpty) payload['order_no'] = ono;
            // السيرفر لازم يعرف الجهاز: مين عمل الأوردر ومن أنهي جهاز
            payload['device_id'] = await deviceId();
            payload['device_tag'] = await deviceTag();
          } else if (table == 'expenses') {
            payload.addAll({
              'title': '${row['title']}',
              'amount': round2(numOf(row['amount'])),
              'due_date': row['due_date'],
              'paid': (row['paid'] as int? ?? 0) == 1,
            });
          } else if (table == 'customers' || table == 'suppliers') {
            payload.addAll({
              'name': '${row['name']}',
              'amount': round2(numOf(row['amount'])),
              'due_date': row['due_date'],
              'note': row['note'],
              'paid': (row['paid'] as int? ?? 0) == 1,
            });
          } else if (table == 'notes') {
            payload.addAll({
              'note_key': '${row['note_key']}',
              'title': '${row['title']}',
              'content': _decodeNoteContent(row['content']),
              'plain_text': '${row['plain_text'] ?? ''}',
            });
          } else if (table == 'returns') {
            payload.addAll({
              'code': '${row['code']}',
              'product_name': '${row['product_name']}',
              'kind': '${row['kind']}',
              'qty': numOf(row['qty']),
              'unit_price': numOf(row['unit_price']),
              'unit_cost': numOf(row['unit_cost']),
              // نفس الحكاية: القيمة لازم تساوي الكمية × السعر بالظبط،
              // والربح لازم يساوي -(الكمية × (السعر - التكلفة)) بالظبط
              'amount': returnAmountOf(numOf(row['qty']), numOf(row['unit_price'])),
              'profit_delta': returnProfitOf(numOf(row['qty']), numOf(row['unit_price']), numOf(row['unit_cost'])),
              'reason': row['reason'],
              // السيرفر بيرجعها boolean، والقيمة الافتراضية ١ (بيأثر على المخزون)
              'stock_applied': (row['stock_applied'] as int? ?? 1) == 1,
            });
          }
          // مفتاح الصف عندنا هو sync_id، فالـ upsert عليه بيمنع أي تكرار لو الطلب اتعاد.
          // وبنبعت local_id كمان عشان الفهرس الفريد الجديد (user_id, local_id) يتملى.
          if (table == 'stock_moves' && '${payload['kind'] ?? ''}'.isEmpty) {
            // حركة قديمة من غير نوع: مش بنبعتها ناقصة، بنعلمها مرفوضة وبنكمل
            logIt('MartIQ sync: stock move without kind, skipped');
            await db.recordReject(table: table, row: row, serverCode: 'LOCAL', message: 'حركة مخزون قديمة دون نوع');
            await db.db.update('stock_moves', {'dirty': 0}, where: 'sync_id = ?', whereArgs: ['${row['sync_id']}']);
            done.add('${row['sync_id']}');
            continue;
          }
          try {
            // الأصناف بتتصادم على (user_id, code): لو الجهاز عنده sync_id مختلف لنفس الكود
            // كانت بترجع 409 وتتعاد كل مزامنة من غير ما تخلص
            if (table == 'products') {
              await withRetry(() => client.from(table).upsert(payload, onConflict: 'user_id,code'));
            } else {
              await withRetry(() => client.from(table).upsert(payload));
            }
          } catch (e) {
            // 409 / 23505: الصف موجود على السيرفر بنفس local_id، يعني العملية نجحت قبل كده
            if (_isDuplicateError(e) && table == 'products') {
              // الصف موجود على السيرفر بمعرف تاني لنفس الكود: ناخد معرف السيرفر محلي
              // عشان الصف مايتعادش كل مزامنة
              try {
                final found = await client.from('products').select('id').eq('user_id', user.id).eq('code', '${row['code']}').maybeSingle();
                final sid = '${found?['id'] ?? ''}'.trim();
                if (sid.isNotEmpty) {
                  await db.db.update('products', {'sync_id': sid}, where: 'code = ?', whereArgs: ['${row['code']}']);
                  logIt('MartIQ sync: adopted server product id');
                }
              } catch (err) {
                logIt('MartIQ sync: product id adopt failed: $err');
              }
            } else if (_isServerTimeout(e)) {
              // مهلة من الخادم على الصف نفسه (statement timeout): مش رفض ومش قطع نت —
              // الصف يتخطى ويفضل معلّق، والجدول يكمل
              logIt('MartIQ sync: server timeout on $table row, skipped for now');
              if (lastErrorDetail.isEmpty) await _rememberError('push $table', e);
              continue;
            } else if (isNetworkError(e)) {
              // النت قطع: الصف يفضل معلق (dirty) ويتعاد تلقائي في المزامنة الجاية
              logIt('MartIQ sync: network still down for $table, leaving rows pending');
              failed.add(table);
              break;
            } else if (_isDuplicateError(e) && table == 'sales' && '${payload['order_no'] ?? ''}'.isNotEmpty) {
              // تعارض على رقم الأوردر: ممنوع ناخد id بيعة تانية.
              // لو الصف اللي على السيرفر هو نفس صفنا (نفس المعرّف) يبقى خلص،
              // ولو صف تاني بنولّد رقم جديد بكود جهاز جديد ونعيد المحاولة مرة واحدة،
              // ولو فشلت كمان الصف بيتحجز في sync_rejects ويظهر للمستخدم.
              String existingId = '';
              try {
                final found = await client.from('sales').select('id').eq('user_id', user.id).eq('order_no', '${payload['order_no']}').maybeSingle();
                existingId = '${found?['id'] ?? ''}'.trim();
              } catch (err) {
                logIt('MartIQ sync: sale dup lookup failed: $err');
              }
              if (existingId.isNotEmpty && existingId == '${row['sync_id']}') {
                await db.db.update('sales', {'dirty': 0}, where: 'sync_id = ?', whereArgs: ['${row['sync_id']}']);
                done.add('${row['sync_id']}');
                continue;
              }
              var retried = false;
              try {
                final used = await _usedOrderNos(db.db);
                // كود الجهاز مبيتغيّرش أوتوماتيك: بناخد رقم جديد بنفس الكود
                final tag = await deviceTag();
                final n = _nextFreeOrderNo((await _seq5(db.db)) + 1, used, tag);
                await _saveSeq5(db.db, n);
                final newNo = formatOrderNo(n, tag);
                final retry = Map<String, dynamic>.from(payload)..['order_no'] = newNo;
                await withRetry(() => client.from(table).upsert(retry));
                await db.db.update('sales', {'order_no': newNo}, where: 'sync_id = ?', whereArgs: ['${row['sync_id']}']);
                logIt('MartIQ sync: sale retried with new order_no $newNo');
                retried = true;
              } catch (err) {
                logIt('MartIQ sync: sale retry failed: $err');
              }
              if (retried) { done.add('${row['sync_id']}'); continue; }
              await db.recordReject(table: table, row: row, serverCode: _serverCode(e), message: _serverMessage(e, table: table));
              await db.db.update('sales', {'dirty': 0}, where: 'sync_id = ?', whereArgs: ['${row['sync_id']}']);
              continue;
            } else if (_isDuplicateError(e)) {
              logIt('MartIQ sync: duplicate row treated as done ($table)');
            } else if (payload.containsKey('device_tag') && '${e}'.toLowerCase().contains('device_tag')) {
              // العمود مش موجود على السيرفر: بنبعت الصف من غير كود الجهاز بدل ما المزامنة تعلّق
              logIt('MartIQ sync: server has no device_tag column on $table, sending without it');
              payload.remove('device_tag');
              await client.from(table).upsert(payload);
            } else if (payload.containsKey('order_no') && '${e}'.toLowerCase().contains('order_no')) {
              // العمود غير متوفر بعد على السيرفر: بنبعت الصف من غير الرقم بدل ما المزامنة تقف
              logIt('MartIQ sync: server has no order_no column, sending without it');
              payload.remove('order_no');
              await client.from(table).upsert(payload);
            } else if (_serverCode(e) == 'MQS01') {
              // السيرفر لسه ما شافش الصنف (أو المخزون مش كفاية عنده). ده مش رفض:
              // الصف يفضل معلّق زي ما هو، بيتخطى في الدورة دي، ويتعاد لوحده لما الصنف يوصل.
              // مفيش حجز، مفيش حذف من الجهاز، ومفيش أي رسالة للمستخدم.
              logIt('MartIQ sync: MQS01 on $table, row kept pending');
              if (lastErrorDetail.isEmpty) await _rememberError('push $table', e);
              continue;
            } else if (_serverCode(e) == 'MQS02') {
              logIt('MartIQ sync: MQS02 on $table — app version too old');
              failed.add(table);
              break;
            } else if (_serverCode(e) == 'MQS03' && !retried) {
              logIt('MartIQ sync: MQS03 — enabling server stock then retrying once');
              retried = true;
              if (!await SyncService.ensureServerStockReady()) {
                failed.add(table);
                break;
              }
              await client.from(table).upsert(payload);
            } else if (payload['deleted'] == true && const ['sales', 'returns', 'expenses'].contains(table) && _isDeleteRefused(e)) {
              // السيرفر رفض الحذف (زي بيعة ليها مرتجع): نرجع الصف زي ما كان، ونعكس حركة المخزون
              // اللي تم إنشاءت وقت الحذف، والصف ميتسيبش عالق في طابور المزامنة
              logIt('MartIQ sync: server refused deleting a row in $table');
              final qty = numOf(row['qty']);
              await db.db.transaction((txn) async {
                await txn.update(table, {'deleted': 0, 'dirty': 0}, where: 'sync_id = ?', whereArgs: ['${row['sync_id']}']);
                if (table == 'sales') {
                  await txn.rawUpdate('UPDATE products SET quantity = quantity - ?, dirty = 1 WHERE code = ?', [qty, '${row['code']}']);
                } else if (table == 'returns') {
                  final undo = '${row['kind']}' == 'purchase' ? -qty : qty;
                  await txn.rawUpdate('UPDATE products SET quantity = quantity + ?, dirty = 1 WHERE code = ?', [undo, '${row['code']}']);
                }
              });
              bumpDataRevision();
            } else if (table == 'returns' && _isReturnWaitingForSale(e)) {
              // السيرفر رفض المرتجع لأن البيعة بتاعته لسه ما وصلتش: مش عطل ومش حجز،
              // الصف بيفضل معلق وبيتعاد لوحده في المزامنة الجاية
              logIt('MartIQ sync: return waiting for its sale, deferred');
              continue;
            } else if (_isPermanentRowError(e)) {
              // السيرفر رفض الصف رفض نهائي (قيد/تحقق، مش مشكلة نت):
              // بيتحجز في sync_rejects وباقي الطابور بيكمل بدل ما يعلق للأبد
              logIt('MartIQ sync: permanent reject on $table (${_serverCode(e)})');
              await db.recordReject(table: table, row: row, serverCode: _serverCode(e), message: _serverMessage(e, table: table));
              // مفيش لمس لـ dirty: الصف بيفضل مش متزامن وظاهر، بس مش بيتعاد بشكل تلقائي
            } else if (isAccessGateError(e)) {
              // بوابة الوصول: وقف الرفع، مفيش حجز، والصفوف تفضل dirty
              logIt('MartIQ sync: access_gate rejection on $table');
              await AccountStore.instance.blockForInviteAccess();
              accessGone = true;
              break;
            } else if (await AccountStore.instance.handleExpiredSession(e)) {
              // الجلسة اتقفلت: الصف مش مرفوض، بنوقف الرفع ونرجع لشاشة الدخول
              sessionGone = true;
              break;
            } else {
              // خطأ غير مصنّف على الصف: يتخطى ويفضل معلّق، والجدول يكمل — صف واحد ما يوقفش الطابور
              logIt('MartIQ sync: unclassified row error on $table: $e');
              if (lastErrorDetail.isEmpty) await _rememberError('push $table', e);
              continue;
            }
          }
          done.add('${row['sync_id']}');
        }
        await db.markSynced(table, done);
        } catch (e) {
          // جدول واحد بيفشل ميعطلش باقي المزامنة
          logIt('MartIQ push $table failed: $e');
          if (isAccessGateError(e)) {
            logIt('MartIQ sync: access_gate on $table');
            await AccountStore.instance.blockForInviteAccess();
            accessGone = true;
            break;
          }
          // الجلسة اتقفلت من السيرفر: مش عطل في البيانات، فبنخرج ونرجعه لشاشة الدخول
          if (await AccountStore.instance.handleExpiredSession(e)) { sessionGone = true; break; }
          if (_isPermissionError(e)) AccountStore.instance.notePermissionError(e);
          if (lastErrorDetail.isEmpty) await _rememberError('push $table', e);
          failed.add(table);
        }
      }

      // عقد المخزون §10: بعد أي استرجاع، سحب كامل قبل أي رفع
      if (prefs.getBool(accountScopedKey('pending_full_pull')) ?? false) {
        logIt('MartIQ sync: full pull before push (after restore)');
        await _pullAllTables(client, db, prefs, full: true, failed: failed);
        if (failed.isNotEmpty) {
          // السحب ما كملش: منرفعش حاجة خالص ونسيب العلامة عشان نعيد المحاولة.
          // بعد ٥ محاولات فاشلة بنفك العلامة عشان الجهاز ما يعلقش أبد في حالة
          // السحب مستحيل (جدول ناقص على السيرفر على سبيل المثال) — الرفع ساعتها بيكمل عادي.
          final tries = (prefs.getInt(accountScopedKey('pending_full_pull_tries')) ?? 0) + 1;
          await prefs.setInt(accountScopedKey('pending_full_pull_tries'), tries);
          logIt('MartIQ sync: pending full pull failed (try $tries): ${failed.join(', ')}');
          if (tries < 5) {
            await _stampSyncLabel();
            return 'لم تكتمل المزامنة، حاول بعد قليل';
          }
          logIt('MartIQ sync: giving up on the full pull, pushing anyway');
          await prefs.setBool(accountScopedKey('pending_full_pull'), false);
          await prefs.remove(accountScopedKey('pending_full_pull_tries'));
        } else {
          await prefs.setString(accountScopedKey('last_pull'), DateTime.now().toUtc().toIso8601String());
          await prefs.setString(accountScopedKey('last_full_pull_at'), DateTime.now().toUtc().toIso8601String());
          await prefs.setBool(accountScopedKey('pull_marks_ready'), true);
          await prefs.setBool(accountScopedKey('pending_full_pull'), false);
          await prefs.remove(accountScopedKey('pending_full_pull_tries'));
          logIt('MartIQ sync: full pull done, now pushing');
          // لو التثبيت كان اتأجل عشان السحب ما كانش كامل، بنعمله دلوقتي
          if (AccountStore.instance.stockServer) await _claimStockIfSafe(client: client);
        }
      }
      // 3.3.0: سحب جزئي بعلامة لكل جدول. أول مرة بعد الترقية (أو بعد استرجاع) كامل.
      var needFull = !(prefs.getBool(accountScopedKey('pull_marks_ready')) ?? false);
      if (!needFull) {
        final lastFull = DateTime.tryParse(prefs.getString(accountScopedKey('last_full_pull_at')) ?? '');
        if (lastFull == null || DateTime.now().difference(lastFull) > const Duration(days: 7)) {
          needFull = true; // شبكة أمان: سحب كامل مرة كل أسبوع
          logIt('MartIQ pull: weekly full pull');
        }
      }
      if (!needFull) {
        var localRows = 0;
        for (final t in ShopDb.syncTables) {
          try {
            final c = await db.db.rawQuery('SELECT COUNT(*) AS c FROM $t');
            localRows += ((c.first['c'] as num?) ?? 0).toInt();
          } catch (_) {}
        }
        if (localRows == 0) {
          needFull = true;
          logIt('MartIQ pull: local db is empty, doing a full pull');
        }
      }
      await _pullAllTables(client, db, prefs, full: needFull, failed: failed);
      if (failed.isEmpty) {
        if (needFull) {
          await prefs.setBool(accountScopedKey('pull_marks_ready'), true);
          await prefs.setString(accountScopedKey('last_full_pull_at'), DateTime.now().toUtc().toIso8601String());
          logIt('MartIQ pull: full pull done');
        }
        // العلامة القديمة العامة لسه بتتقرأ في _claimStockIfSafe (بتتأكد إن فيه سحب حصل)
        await prefs.setString(accountScopedKey('last_pull'), DateTime.now().toUtc().toIso8601String());
      }
      await _stampSyncLabel();
      // أي صف نزل من السحابة من غير رقم أوردر بياخد رقم قبل ما الصفحات تقرأ
      try {
        await ensureOrderNumbers(db.db);
      } catch (e) {
        logIt('MartIQ order numbers after pull: $e');
      }
      // البيانات اللي نزلت من السحابة بقت في ملف الحساب — الصفحات المفتوحة تعيد القراءة
      AccountStore.instance.bumpRevision();
      try {
        await db.syncSourceProducts(client, user.id);
        if (prefs.getBool(accountScopedKey('src_sync_failed')) ?? false) {
          await prefs.setBool(accountScopedKey('src_sync_failed'), false);
        }
        // «مصدري» ليه مسار منفصل، فبيبلّغ الشاشات بنفسه بعد ما يخلص
        AccountStore.instance.bumpRevision();
        try { await db.syncProductBarcodes(client, user.id); } catch (e) { logIt('MartIQ barcode sync: $e'); }
      } catch (e) {
        // متوقفش باقي المزامنة، بس لازم المستخدم يعرف — مرة واحدة لحد ما ينجح
        logIt('MartIQ source_products sync: $e');
        AccountStore.instance.notePermissionError(e);
        if (lastErrorDetail.isEmpty) await _rememberError('source_products', e);
        if (!(prefs.getBool(accountScopedKey('src_sync_failed')) ?? false)) {
          await prefs.setBool(accountScopedKey('src_sync_failed'), true);
        }
      }
      if (accessGone) {
        logIt('MartIQ sync: access gate closed the run');
        return null;
      }
      if (sessionGone) {
        logIt('MartIQ sync: session ended, asking for login');
        return null;
      }
      if (failed.isNotEmpty) {
        logIt('MartIQ sync failed tables: ${failed.join(', ')}');
        return 'لم تكتمل المزامنة، حاول بعد قليل';
      }
      // تسجيل آخر ظهور للجهاز وتحديث كاش الأجهزة (best-effort، مش بيعطّل المزامنة)
      unawaited(syncDevicesRegistry());
      lastSuccessAt = DateTime.now();
      return null;
    } catch (e) {
      logIt('MartIQ sync failed: $e');
      AccountStore.instance.notePermissionError(e);
      await _rememberError('sync', e);
      return 'لم تتم المزامنة. ${friendlyError(e)}';
    } finally {
      running = false;
      // الاشتراك اللحظي بيتفتح مهما كانت نتيجة المزامنة — جدول فاشل ما يمنعش اللحظي
      startRealtimeWatch();
      startPullTick();
      AccountStore.instance.recheckInvite();
    }
  }
}


/// لون زر «اطلب كود» — أزرق واضح ومختلف عن أزرار التأكيد.
const Color kAskCodeColor = Color(0xFF1E5A8A);

/// بار «مش معاك كود؟ اطلب كودك» — نفس الشكل في التسجيل وفي شاشة كود التفعيل.
class RequestCodeBar extends StatelessWidget {
  /// لون الزرار البارز (نص أبيض عليه). الافتراضي أزرق العلامة.
  final Color color;
  const RequestCodeBar({super.key, this.color = kAskCodeColor});

  Future<void> _open(BuildContext context) async {
    const number = '201116559534';
    final text = Uri.encodeComponent('أريد كود تفعيل MartIQ');
    try {
      if (await launchUrl(Uri.parse('https://wa.me/$number?text=$text'), mode: LaunchMode.externalApplication)) return;
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('لا يمكن فتح واتساب. تأكد من تثبيته على الهاتف')));
    } catch (e) {
      logIt('MartIQ request invite code: $e');
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('لا يمكن فتح واتساب. تأكد من تثبيته على الهاتف')));
    }
  }

  @override Widget build(BuildContext context) => InkWell(
    onTap: () => _open(context),
    borderRadius: BorderRadius.circular(12),
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12), border: Border.all(color: color)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        // شعار واتساب أبيض على الزرار الملوّن
        ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: Image.asset('assets/wa.png', width: 18, height: 18, fit: BoxFit.contain)),
        const SizedBox(width: 6),
        const Text('طلب كود تفعيل', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
      ]),
    ),
  );
}

/// نصوص جاية من السيرفر: بنوحّد «كود التفعيل» بدل «كود الدعوة» قبل ما تظهر للمستخدم.
String inviteWordFix(String text) => text.replaceAll('الدعوة', 'التفعيل').replaceAll('دعوة', 'تفعيل');

/// أي سبب راجع من السيرفر في مسار التفعيل يتحول لعربي — ممنوع إنجليزي على الشاشة.
/// سبب إيقاف التفعيل بكلام واضح على شاشة الإيقاف.
String inviteBlockedMessage(String raw) {
  final r = raw.toLowerCase();
  // الوصول نفسه مقفول على السيرفر: الحساب محتاج كود ساري قبل أي شغل
  if (r.contains('access')) return 'حسابك يحتاج كود تفعيل ساري للمتابعة. بياناتك على الجهاز كما هي ولن تتأثر.';
  // شاشة التفعيل الملغاة: سطرين بس، والزرار اللي تحت هو اللي بيطلب الكود
  if (r.contains('revoked') || r.contains('revoke')) return 'هذا الكود ملغى. اطلب كودًا جديدًا.';
  if (r.contains('expired') || r.contains('expire')) return 'انتهت صلاحية التفعيل. بياناتك محفوظة كما هي.';
  // fail-closed: لا يوجد تفعيل نشط أو الحالة غير معروفة
  if (r.contains('no_invite') || r.contains('no invite')) return 'اكتب كود التفعيل للمتابعة.';
  if (r.contains('unknown')) return 'تعذّر التحقق من حالة حسابك. اتصل بالإنترنت ثم أعد فتح التطبيق.';
  if (raw.trim().isEmpty) return 'اكتب كود التفعيل للمتابعة.';
  return inviteReasonArabic(raw);
}

/// تاريخ بالأرقام العربية بصيغة يوم/شهر/سنة — لنص شاشة التفعيل.
String arabicDateOf(DateTime d) {
  const months = ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
  const western = ['0','1','2','3','4','5','6','7','8','9'];
  const arabic = ['٠','١','٢','٣','٤','٥','٦','٧','٨','٩'];
  String ar(String v) { final b = StringBuffer(); for (final ch in v.split('')) { final i = western.indexOf(ch); b.write(i >= 0 ? arabic[i] : ch); } return b.toString(); }
  return '${ar(d.day.toString())} ${months[d.month - 1]} ${ar(d.year.toString())}';
}

String inviteReasonArabic(String raw) {
  final r = raw.trim().toLowerCase();
  if (r.isEmpty) return '';
  if (r.contains('rate') || r.contains('too many')) return 'حاولت مرات كثيرة، انتظر قليلًا ثم أعد المحاولة';
  if (r.contains('offline') || r.contains('network') || r.contains('connection') || r.contains('socket')) return 'تحتاج اتصالًا بالإنترنت للتحقق من الكود';
  if (r.contains('revoked') || r.contains('revoke')) return 'هذا الكود ملغى';
  if (r.contains('used') || r.contains('already')) return 'هذا الكود مستخدم من قبل';
  if (r.contains('expired') || r.contains('expire')) return 'انتهت صلاحية هذا الكود';
  if (RegExp(r'[\u0600-\u06FF]').hasMatch(raw)) return raw.trim();
  return 'الكود غير صحيح، حاول مرة أخرى';
}

/// ليبل حالة كود التفعيل. قيم السيرفر أربعة بس: unused / used / revoked / expired،
/// فالمطابقة تامة — ممنوع contains لأن 'used' جوه 'unused'.
String inviteStateLabel(String rawState, {String usedAt = ''}) {
  switch (rawState.trim().toLowerCase()) {
    case 'unused':
      return 'كود نشط';
    case 'used':
      return 'مستخدم';
    case 'revoked':
      return 'كود معطل';
    case 'expired':
      return 'كود منتهي';
  }
  return usedAt.trim().isEmpty ? 'كود نشط' : 'مستخدم';
}

/// صلاحية كود التفعيل: ٣٠ يوم من تاريخ تنشيطه. القاعدة دي هي المرجع الوحيد
/// لحالة «منتهي» في كل الشاشات، عشان الفلتر وصفحة الحساب ما يختلفوش أبدًا.
const int kCodeValidDays = 30;

DateTime? inviteUsedAt(Map<String, dynamic>? m) => DateTime.tryParse('${m?['used_at'] ?? ''}')?.toLocal();

/// الكود منتهي؟ المرجع الأول هو تاريخ الانتهاء اللي على السيرفر (expires_at)،
/// وبنرجع لقاعدة الـ٣٠ يوم بس لو السيرفر مبعتهوش. كده الشاشة وسيرفر التسجيل
/// بيحكموا بنفس التاريخ وعمرهم ما يختلفوا.
bool inviteExpiredByDate(Map<String, dynamic>? m) {
  final serverExpiry = DateTime.tryParse('${m?['expires_at'] ?? ''}')?.toLocal();
  if (serverExpiry != null) return DateTime.now().isAfter(serverExpiry);
  final used = inviteUsedAt(m);
  if (used == null) return false;
  return DateTime.now().isAfter(used.add(const Duration(days: kCodeValidDays)));
}

/// زرار توليد أكواد التفعيل جوه مدير الحسابات. الأكواد نفسها بتظهر جوه قائمة الحسابات.
class _InviteAdminCard extends StatefulWidget {
  const _InviteAdminCard();
  @override State<_InviteAdminCard> createState() => _InviteAdminCardState();
}

class _InviteAdminCardState extends State<_InviteAdminCard> {
  bool busy = false;
  String last = '';
  bool copied = false;
  Timer? _copiedTimer;

  @override void dispose() { _copiedTimer?.cancel(); super.dispose(); }

  void _toast(String m) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(m))); }

  /// بينسخ الكود، والعلم بيتحول ✓ لمدة ثانيتين وبعدها بيرجع أيقونة النسخ.
  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: last));
    _toast('تم نسخ الكود');
    if (!mounted) return;
    setState(() => copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () { if (mounted) setState(() => copied = false); });
  }

  Future<void> generate() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final res = await Supabase.instance.client.rpc('create_invite').timeout(const Duration(seconds: 20));
      final code = '$res'.trim();
      if (mounted) setState(() => last = code);
      _toast(code.isEmpty ? 'تم إنشاء كود جديد' : 'تم إنشاء كود جديد: $code');
    } catch (e) {
      logIt('MartIQ create invite: $e');
      _toast(adminErrorText(e, 'لا يمكن إنشاء كود الآن'));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: busy ? null : generate,
          icon: busy ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: onBrand)) : const Icon(Icons.add, size: 18),
          label: Text(busy ? 'جاري إنشاء كود…' : 'توليد كود'),
          style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 44)),
        )),
        if (last.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Text('الكود الجديد: ', style: TextStyle(fontSize: 11.5, color: muted)),
            Text(last, textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
            const Spacer(),
            TextButton.icon(
              onPressed: _copyCode,
              icon: Icon(copied ? Icons.check_rounded : Icons.copy_rounded, size: 16, color: copied ? sage : null),
              label: const Text('نسخ', style: TextStyle(fontSize: 12)),
            ),
          ]),
        ),
      ]),
    );
  }
}

class AdminPage extends StatefulWidget {
  /// صفوف جاهزة للاختبارات واللقطات بس — في التطبيق بتتجاب من الخادم.
  final List<Map<String, dynamic>>? previewRows;
  /// كود جاهز للقطات بس (حالة «الكود اتولد دلوقتي»).
  final String? previewCode;
  /// أكواد التفعيل الجاهزة للقطات بس.
  final Map<String, Map<String, dynamic>>? previewInvites;
  const AdminPage({super.key, this.previewRows, this.previewCode, this.previewInvites});
  @override State<AdminPage> createState() => _AdminPageState();
}

// آخر حالة عرضناها لقائمة الحسابات، عشان الرجوع للصفحة ما يرجعش للودينج
List<Map<String, dynamic>> _adminLastRows = [];
String? _adminLastCachedAt;

class _AdminPageState extends State<AdminPage> {
  List<Map<String, dynamic>> rows = [];
  Map<String, Map<String, dynamic>> inviteByEmail = {};
  bool loading = true;
  String? error;
  final search = TextEditingController();
  String filter = 'all';
  String? cachedAt;

  Timer? _retry;

  /// الكود اللي اتولد من كارت حسابك
  String newCode = '';
  bool genBusy = false;
  bool codeCopied = false;
  Timer? _copyTimer;
  Timer? _codeTimer;

  @override void initState() {
    super.initState();
    final preview = widget.previewRows;
    if (preview != null) {
      rows = List<Map<String, dynamic>>.from(preview);
      cachedAt = null;
      loading = false;
      newCode = widget.previewCode ?? '';
      if (widget.previewInvites != null) inviteByEmail = Map<String, Map<String, dynamic>>.from(widget.previewInvites!);
      return; // لقطة أو اختبار: مفيش تحميل من الشبكة
    }
    rows = List<Map<String, dynamic>>.from(_adminLastRows);
    cachedAt = _adminLastCachedAt;
    loading = rows.isEmpty; // اللودينج بس أول تحميل فاضي بجد
    refreshTick.addListener(_onRefreshTick);
    load(); // تحديث في الخلفية من غير ما يغطي على اللي معروض
    // لو فشل التحميل، بنأعد المحاولة لوحده أول ما النت يرجع
    _retry = Timer.periodic(const Duration(seconds: 30), (_) {
      if (error != null && !loading) load();
    });
  }

  void _onRefreshTick() { if (mounted) load(); }

  @override void dispose() { refreshTick.removeListener(_onRefreshTick); _retry?.cancel(); _copyTimer?.cancel(); _codeTimer?.cancel(); search.dispose(); super.dispose(); }

  String get _myEmail {
    var email = '';
    // من غير ما نكسر الشاشة لو السيرفر لسه مش متوصل (أوفلاين أو اختبار)
    try { email = Supabase.instance.client.auth.currentUser?.email ?? ''; } catch (_) {}
    if (email.isEmpty) email = AccountStore.instance.sessionKey;
    return email.trim().toLowerCase();
  }
  bool isMe(Map<String, dynamic> r) => _myEmail.isNotEmpty && '${r['username']}'.trim().toLowerCase() == _myEmail;
  bool isDeleted(Map<String, dynamic> r) => r['is_deleted'] == true;
  bool isFrozen(Map<String, dynamic> r) => r['is_frozen'] == true;

  Future<void> load() async {
    setState(() { if (rows.isEmpty) loading = true; error = null; });
    final prefs = await SharedPreferences.getInstance();
    if (!cloudReady) {
      // أوفلاين: التاب بيفضل ظاهر وبنعرض حالة «مفيش نت» بدل ما الشاشة تختفي
      if (mounted) setState(() { loading = false; if (rows.isEmpty) error = 'لا يوجد اتصال بالإنترنت'; });
      return;
    }
    try {
      List<Map<String, dynamic>> data;
      try {
        final res = await Supabase.instance.client.rpc('admin_account_overview');
        data = (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (e) {
        logIt('MartIQ admin overview: $e');
        // رفض الصلاحية مش مشكلة نت: مانروحش نقرا الجدول بدل الدالة
        if ('$e'.toLowerCase().contains('not allowed')) rethrow;
        final res = await Supabase.instance.client.from('profiles').select().order('created_at', ascending: false);
        data = (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      // مفيش كاش لبيانات كل المحلات على الجهاز: بنجيبها من السيرفر كل مرة
      try {
        await prefs.remove(accountScopedKey('admin_overview_cache'));
        await prefs.remove(accountScopedKey('admin_overview_at'));
      } catch (e) {
        logIt('MartIQ admin cache clear: $e');
      }
      _adminLastRows = data;
      _adminLastCachedAt = null;
      if (mounted) setState(() { rows = data; cachedAt = null; loading = false; });
      await _loadInvites();
    } catch (e) {
      logIt('MartIQ admin load: $e');
      if (await AccountStore.instance.handleExpiredSession(e)) return;
      if (mounted) setState(() {
        if (rows.isEmpty) { cachedAt = null; error = 'تعذر تحميل الحسابات، حاول مرة أخرى'; }
        loading = false;
      });
    }
  }

  /// كود التفعيل اللي كل حساب استخدمه، مربوط بالبريد الإلكتروني.
  Future<void> _loadInvites() async {
    try {
      final res = await Supabase.instance.client.rpc('list_invites').timeout(const Duration(seconds: 20));
      final map = <String, Map<String, dynamic>>{};
      if (res is List) {
        for (final e in res) {
          final m = Map<String, dynamic>.from(e as Map);
          for (final k in ['used_email', 'signup_email']) {
            final em = '${m[k] ?? ''}'.trim().toLowerCase();
            if (em.isEmpty) continue;
            final cur = map[em];
            // الأحدث هو الكود الحالي للحساب، والقديم بيبقى ملغي على السيرفر
            if (cur == null || _inviteStamp(m).isAfter(_inviteStamp(cur))) map[em] = m;
          }
        }
      }
      if (mounted) setState(() => inviteByEmail = map);
    } catch (e) {
      logIt('MartIQ invites by email: $e');
    }
  }

  DateTime _inviteStamp(Map<String, dynamic> m) {
    return DateTime.tryParse('${m['used_at'] ?? ''}') ?? DateTime.tryParse('${m['created_at'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// تاريخ تفعيل الكود (وقت ما اتصرف).
  String _inviteDate(Map<String, dynamic>? m) {
    if (m == null) return '';
    final d = DateTime.tryParse('${m['used_at'] ?? ''}');
    return d == null ? '' : DateFormat('yyyy/MM/dd').format(d.toLocal());
  }

  String _inviteState(Map<String, dynamic>? m) {
    if (m == null) return '';
    return inviteStateLabel('${m['state'] ?? ''}', usedAt: '${m['used_at'] ?? ''}');
  }

  String get _cachedLabel {
    final at = DateTime.tryParse(cachedAt ?? '');
    if (at == null) return 'أنت تشاهد آخر نسخة محفوظة';
    return 'تشاهد آخر نسخة محفوظة • ${DateFormat('dd/MM HH:mm').format(at.toLocal())}';
  }

  List<Map<String, dynamic>> get alive => rows.where((r) => !isDeleted(r)).toList();

  /// حالة كود التفعيل بتاع حساب: unused / used / revoked / expired
  String _inviteRawState(Map<String, dynamic> r) {
    final inv = inviteByEmail['${r['username']}'.trim().toLowerCase()];
    return '${inv?['state'] ?? ''}'.trim().toLowerCase();
  }

  /// حسابك إنت، بيتعرض لوحده تحت العنوان
  Map<String, dynamic>? get _me {
    for (final r in alive) {
      if (isMe(r)) return r;
    }
    return null;
  }

  List<Map<String, dynamic>> get shown {
    final q = search.text.trim().toLowerCase();
    // حسابك مش جزء من القايمة، فمش بيتفلتر ولا بيتكرر تحتها
    var list = alive.where((r) => !isMe(r)).where((r) => q.isEmpty || '${r['username']}'.toLowerCase().contains(q) || '${r['shop_name']}'.toLowerCase().contains(q)).toList();
    if (filter == 'active') list = list.where((r) => !isFrozen(r)).toList();
    if (filter == 'frozen') list = list.where((r) => isFrozen(r)).toList();
    // «كود تفعيل منتهي»: نفس قاعدة الـ٣٠ يوم اللي في صفحة الحساب
    if (filter == 'expired') list = list.where((r) {
      final inv = inviteByEmail['${r['username']}'.trim().toLowerCase()];
      return _inviteRawState(r) == 'expired' || inviteExpiredByDate(inv);
    }).toList();
    list.sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
    // حسابك بيتعرض لوحده فوق القايمة، فمش بيتكرر هنا ولا بيتأثر بالبحث
    return list;
  }

  double _num(Object? v) => (v is num) ? v.toDouble() : (double.tryParse('$v') ?? 0);
  int _int(Object? v) => _num(v).toInt();
  DateTime? _date(Object? v) => DateTime.tryParse('$v');
  String _day(Object? v) { final d = _date(v); return d == null ? '-' : DateFormat('yyyy/MM/dd').format(d.toLocal()); }
  Future<void> _export() async {
    if (AccountStore.instance.inviteBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 2), content: Text('فعّل حسابك لمتابعة التصدير')));
      return;
    }
    try {
      final me = _me;
      final list = [if (me != null) me, ...shown];
      final lines = <String>['المحل,البريد الإلكتروني,تاريخ التسجيل,الحالة,عدد المنتجات,إجمالي المبيعات,عدد عمليات البيع,آخر نشاط'];
      // منع CSV injection: أي خلية بتبدأ بـ = أو + أو - أو @ بنحط قبلها apostrophe
      String q(String v) {
        var s = v;
        final t = s.trimLeft();
        if (t.isNotEmpty && '=+-@\t\r'.contains(t[0])) s = "'" + s;
        return '"${s.replaceAll('"', '""')}"';
      }
      for (final r in list) {
        lines.add([
          q('${r['shop_name']}'), q('${r['username']}'), q(_day(r['created_at'])),
          q(isFrozen(r) ? 'موقوف' : 'نشط'), q('${_int(r['products_count'])}'),
          q('${_num(r['sales_total'])}'), q('${_int(r['sales_count'])}'), q(_day(r['last_activity'])),
        ].join(','));
      }
      final dir = await getTemporaryDirectory();
      // أي تصدير قديم بيتشال قبل ما نكتب الجديد: مفيش نسخ من قائمة الحسابات تفضل على الجهاز
      try {
        for (final old in dir.listSync()) {
          if (old is File && p.basename(old.path).startsWith('MartIQ_accounts_') && old.path.endsWith('.csv')) {
            await old.delete();
          }
        }
      } catch (_) {}
      final f = File(p.join(dir.path, 'MartIQ_accounts_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv'));
      await f.writeAsString('\uFEFF${lines.join('\n')}');
      await Share.shareXFiles([XFile(f.path)], text: 'قائمة الحسابات');
      // وبعد المشاركة بنمسح الملف كمان (بعد مهلة قصيرة عشان التطبيق اللي بيستقبله يقراه)
      Future<void>.delayed(const Duration(seconds: 5), () async { try { if (await f.exists()) await f.delete(); } catch (_) {} });
    } catch (e) {
      logIt('MartIQ export accounts: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text('لا يمكن تصدير القائمة الآن')));
    }
  }

  Future<void> _openDetail(Map<String, dynamic> r) async {
    final inv = inviteByEmail['${r['username']}'.trim().toLowerCase()];
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AdminAccountPage(account: r, isMe: isMe(r), inviteCode: '${inv?['code'] ?? ''}', inviteState: _inviteState(inv))));
    await _loadInvites(); // حالة الأكواد بتتحدث لما نرجع من الحساب
    if (changed == true && mounted) {
      // بنحدث الصف والعدادات على طول، من غير ما نستنى إعادة التحميل
      setState(() {
        for (final row in rows) {
          if ('${row['user_id']}' == '${r['user_id']}') row['is_frozen'] = !(r['is_frozen'] == true);
        }
        _adminLastRows = rows;
      });
      return; // الصف والعدادات اتحدثوا خلاص، مفيش داعي لإعادة تحميل فيها لودينج
    }
    await load();
  }

  void _toast(String m) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(m))); }

  /// توليد كود مصدر جديد من كارت حسابك، من غير ما تفتح الحساب.
  Future<void> _generate() async {
    if (genBusy) return;
    if (!cloudReady) { _toast('لا يوجد اتصال بالإنترنت'); return; }
    setState(() => genBusy = true);
    try {
      final res = await Supabase.instance.client.rpc('create_invite').timeout(const Duration(seconds: 20));
      final code = '$res'.trim();
      if (!mounted) return;
      // الكود بيفضل معروض ٣ ثواني بس وبعدها الشريط بيرجع للشرطات
      setState(() { newCode = code; codeCopied = false; });
      _codeTimer?.cancel();
      _codeTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() { newCode = ''; codeCopied = false; });
      });
    } catch (e) {
      logIt('MartIQ admin create invite: $e');
      _toast(adminErrorText(e, 'لا يمكن إنشاء كود الآن'));
    } finally { if (mounted) setState(() => genBusy = false); }
  }

  Future<void> _copyCode() async {
    if (newCode.isEmpty) return; // مفيش كود معروض، مفيش حاجة تتنسخ
    await Clipboard.setData(ClipboardData(text: newCode));
    _toast('تم نسخ الكود');
    if (!mounted) return;
    setState(() => codeCopied = true);
    _copyTimer?.cancel();
    _copyTimer = Timer(const Duration(seconds: 2), () { if (mounted) setState(() => codeCopied = false); });
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? kChipSelected : card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: selected ? kChipSelected : line),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: selected ? onBrand : navy)),
    ),
  );

  /// ورقة «ترتيب وفلترة» اللي بيفتحها الزرار اللي جنب البحث.
  Future<void> _openFilterSheet() async {
    Widget opt(String label, bool on, VoidCallback onTap) => InkWell(
      onTap: () { onTap(); Navigator.pop(context); },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: navy))),
          if (on) Icon(Icons.check_rounded, size: 18, color: sage),
        ]),
      ),
    );
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Align(alignment: Alignment.centerRight, child: Text('ترتيب وفلترة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: muted)))),
        opt('الكل', filter == 'all', () => setState(() => filter = 'all')),
        opt('نشط', filter == 'active', () => setState(() => filter = 'active')),
        opt('موقوف', filter == 'frozen', () => setState(() => filter = 'frozen')),
        opt('كود تفعيل منتهي', filter == 'expired', () => setState(() => filter = 'expired')),
        const SizedBox(height: 8),
      ]))),
    );
  }

  /// كارت المدير: الاسم ثابت، البريد، وزرار توليد الكود، والكود في شريط صغير تحته.
  Widget _myCard() {
    final email = _myEmail;
    // في الفاتح: كارت فاتح بلمسة من لون التطبيق وحد رفيع، عشان يفضل مميّز عن باقي الكروت.
    // في الغامق: الكحلي زي ما هو.
    final isDark = activePalette.value == darkPalette;
    final cardBg = isDark ? brandFill : softFill;
    final fg = isDark ? onBrand : navy;
    final soft = isDark ? onBrand.withValues(alpha: .8) : muted;
    final btnBg = isDark ? Colors.white.withValues(alpha: .16) : brandFill.withValues(alpha: .08);
    final stripBg = isDark ? Colors.white.withValues(alpha: .14) : brandFill.withValues(alpha: .06);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: isDark ? null : Border.all(color: sage.withValues(alpha: .38), width: 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'المدير', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg)),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Icon(Icons.verified, size: 20, color: kVerifySeal),
              ),
            ),
            TextSpan(text: '(حسام السبعاوي)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: soft)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textDirection: TextDirection.rtl,
        ),
        const SizedBox(height: 4),
        Text(email, textDirection: TextDirection.ltr, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: soft)),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: genBusy ? null : _generate,
          icon: genBusy ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg)) : const Icon(Icons.add, size: 18),
          label: Text(genBusy ? 'جاري الإنشاء…' : 'توليد كود'),
          style: FilledButton.styleFrom(
            backgroundColor: btnBg,
            foregroundColor: fg,
            minimumSize: const Size(0, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        )),
        // شريط الكود: شرطات في الحالة العادية، والكود في النص ٣ ثواني وبعدها يرجع شرطات
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Container(
            height: 40,
            decoration: BoxDecoration(color: stripBg, borderRadius: BorderRadius.circular(10)),
            child: Stack(children: [
              Center(child: Text(
                newCode.isEmpty ? '- - - - - - - -' : newCode,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: newCode.isEmpty ? 15 : 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: newCode.isEmpty ? 1.5 : 3,
                  color: fg,
                ),
              )),
              Positioned(left: 4, top: 0, bottom: 0, child: Center(child: InkWell(
                onTap: newCode.isEmpty ? null : _copyCode,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(codeCopied ? Icons.check_rounded : Icons.copy_rounded, size: 17, color: newCode.isEmpty ? soft : fg),
                ),
              ))),
            ]),
          ),
        ),
      ]),
    );
  }

  /// كارت البحث والفلاتر مع بعض.
  Widget _searchCard() => Container(
    margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
    child: Column(children: [
      Row(children: [
        Expanded(child: TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'بحث بالاسم أو المحل',
            suffixIcon: search.text.isEmpty ? null : IconButton(tooltip: 'مسح', icon: const Icon(Icons.close, size: 18), onPressed: () => setState(search.clear)),
          ),
        )),
        const SizedBox(width: 8),
        InkWell(
          onTap: _openFilterSheet,
          borderRadius: BorderRadius.circular(12),
          child: Container(width: 44, height: 44, decoration: BoxDecoration(color: brandFill, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.tune_rounded, size: 20, color: onBrand)),
        ),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 5, runSpacing: 6, children: [
        _chip('الكل', filter == 'all', () => setState(() => filter = 'all')),
        _chip('نشط', filter == 'active', () => setState(() => filter = 'active')),
        _chip('موقوف', filter == 'frozen', () => setState(() => filter = 'frozen')),
        _chip('كود تفعيل منتهي', filter == 'expired', () => setState(() => filter = 'expired')),
      ]),
    ]),
  );

  /// صف حساب: الاسم والبريد، وسهم بيفتح صفحة الحساب.
  Widget _accountRow(Map<String, dynamic> r) {
    final shop = '${r['shop_name']}'.trim();
    final email = '${r['username']}'.trim();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openDetail(r),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(shop.isEmpty ? 'بدون اسم' : shop, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 3),
              Text(email, textDirection: TextDirection.ltr, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted)),
            ])),
            Icon(Icons.chevron_left, color: muted, size: 20),
          ]),
        ),
      ),
    );
  }

  /// كارت واحد لكل الحسابات، وأرقامه بتوصف الصفوف اللي جواه بس.
  Widget _accountsCard(List<Map<String, dynamic>> list) {
    final others = alive.where((r) => !isMe(r)).toList();
    final active = others.where((r) => !isFrozen(r)).length;
    final frozen = others.length - active;
    final filtered = search.text.trim().isNotEmpty || filter != 'all';
    Widget dot() => Container(width: 3, height: 3, decoration: BoxDecoration(color: muted, shape: BoxShape.circle));
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Row(children: [
            Text(filtered ? 'معروض ${list.length} من ${others.length}' : '${others.length} حسابات أخرى',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(width: 10), dot(), const SizedBox(width: 10),
            Text('$active نشط', style: TextStyle(fontSize: 12, color: sage, fontWeight: FontWeight.w700)),
            const SizedBox(width: 10),
            Text('$frozen موقوف', style: TextStyle(fontSize: 12, color: warnInk, fontWeight: FontWeight.w700)),
          ]),
        ),
        Divider(height: 1, thickness: 1, color: line),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 26), child: Text('لا توجد حسابات', style: TextStyle(fontSize: 12.5, color: muted)))
        else
          ...List.generate(list.length, (i) => Column(children: [
            _accountRow(list[i]),
            if (i != list.length - 1) Divider(height: 1, thickness: 1, color: line),
          ])),
      ]),
    );
  }

  @override Widget build(BuildContext context) {
    final list = shown;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(
        title: Text('مدير الحسابات'),
        actions: [
          IconButton(tooltip: 'تصدير القائمة', icon: Icon(Icons.ios_share), onPressed: _export),
          IconButton(tooltip: 'تحديث', icon: Icon(Icons.refresh), onPressed: load),
        ],
      ),
      body: Column(children: [
        if (cachedAt != null) Container(
          width: double.infinity,
          margin: EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: sage.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(Icons.cloud_off_outlined, size: 15, color: sage),
            SizedBox(width: 8),
            Expanded(child: Text(_cachedLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: navy, fontWeight: FontWeight.w600))),
          ]),
        ),
        Expanded(child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
            ? Center(child: Padding(padding: EdgeInsets.all(20), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.cloud_off, color: muted, size: 42),
                SizedBox(height: 10),
                Text(error!, textAlign: TextAlign.center, style: TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w800)),
                if (error == 'لا يوجد اتصال بالإنترنت') Padding(padding: EdgeInsets.only(top: 6), child: Text('تحمل الحسابات من الخادم، وستظهر بشكل تلقائي بمجرد عودة الاتصال.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12, height: 1.6))),
                SizedBox(height: 12),
                FilledButton(onPressed: load, child: Text('إعادة المحاولة')),
              ])))
            : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                if (_myEmail.isNotEmpty) _myCard(),
                _searchCard(),
                _accountsCard(list),
              ]),
        ),
      ]),
    ));
  }
}

/// صفحة حساب واحد: بياناته ونشاطه، والتجميد والحذف من هنا.
class AdminAccountPage extends StatefulWidget {
  final Map<String, dynamic> account;
  final bool isMe;
  final String inviteCode;
  final String inviteState;
  /// تاريخ تنشيط الكود للقطات بس — في التطبيق بييجي من السيرفر.
  final DateTime? previewUsedAt;
  const AdminAccountPage({super.key, required this.account, required this.isMe, this.inviteCode = '', this.inviteState = '', this.previewUsedAt});
  @override State<AdminAccountPage> createState() => _AdminAccountPageState();
}

class _AdminAccountPageState extends State<AdminAccountPage> {
  late Map<String, dynamic> r = Map<String, dynamic>.from(widget.account);
  bool busy = false;
  // اسم الزرار اللي شغال دلوقتي: عشان يظهر spinner مكان اسمه وميحصلش دبل-تاب
  String pending = '';
  bool changed = false;
  late String inviteCode = widget.inviteCode;
  late String inviteState = widget.inviteState;

  @override void initState() {
    super.initState();
    final at = widget.previewUsedAt;
    if (at != null) _inviteUsedDay = DateFormat('yyyy/MM/dd').format(at);
    _loadInvite();
  }

  /// كود التفعيل بتاع الحساب ده، بنجيبه من السيرفر مش من القائمة.
  Future<void> _loadInvite() async {
    try {
      final res = await Supabase.instance.client.rpc('list_invites').timeout(const Duration(seconds: 20));
      if (res is! List) return;
      final email = '${r['username']}'.trim().toLowerCase();
      if (email.isEmpty) return;
      for (final e in res) {
        final m = Map<String, dynamic>.from(e as Map);
        final used = '${m['used_email'] ?? ''}'.trim().toLowerCase();
        final signup = '${m['signup_email'] ?? ''}'.trim().toLowerCase();
        if (used == email || signup == email) {
          if (mounted) setState(() {
            inviteCode = '${m['code'] ?? ''}'.trim();
            inviteState = _inviteStateOf(m);
            _inviteRow = m;
            final at = inviteUsedAt(m);
            _inviteUsedDay = at == null ? '-' : DateFormat('yyyy/MM/dd').format(at);
          });
          return;
        }
      }
    } catch (e) {
      logIt('MartIQ account invite: $e');
    }
  }

  String _inviteStateOf(Map<String, dynamic> m) {
    // نفس قاعدة الـ٣٠ يوم: الكود اللي عدّى على تنشيطه ٣٠ يوم بيبقى منتهي
    if (inviteExpiredByDate(m)) return 'كود منتهي';
    return inviteStateLabel('${m['state'] ?? ''}', usedAt: '${m['used_at'] ?? ''}');
  }

  /// تاريخ تنشيط الكود اللي بيتعرض في صف «تنشيط الكود»
  String _inviteUsedDay = '-';
  Map<String, dynamic>? _inviteRow;

  // الكود بتاع الحساب مستخدم بطبيعته، فالممنوع بس الملغي أو المنتهي
  bool get _canRevokeInvite => inviteCode.isNotEmpty && inviteState != 'كود معطل' && inviteState != 'كود منتهي';

  double _num(Object? v) => (v is num) ? v.toDouble() : (double.tryParse('$v') ?? 0);
  int _int(Object? v) => _num(v).toInt();
  String _day(Object? v) { final d = DateTime.tryParse('$v'); return d == null ? '-' : DateFormat('yyyy/MM/dd').format(d.toLocal()); }
  void _msg(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(s))); }

  /// رقم مش موجود ≠ صفر: بنعرض «—» بدل ما الشاشة تقول صفر وهي مش عارفة
  String _countOrDash(Object? v) {
    if (v == null || '$v'.trim().isEmpty) return '—';
    return '${_int(v)}';
  }
  String _moneyOrDash(Object? v) {
    if (v == null || '$v'.trim().isEmpty) return '—';
    return money.format(_num(v));
  }

  Future<void> _reload() async {
    try {
      final res = await Supabase.instance.client.rpc('admin_account_overview');
      final found = (res as List).map((e) => Map<String, dynamic>.from(e as Map)).firstWhere((e) => '${e['user_id']}' == '${r['user_id']}', orElse: () => r);
      if (!found.containsKey('products_count') && !found.containsKey('sales_count') && !found.containsKey('sales_total')) {
        // الأرقام مش جاية بالأسماء المتوقعة: بنسجل الأسماء اللي وصلت بدل ما نخمّن
        logIt('MartIQ overview keys: ${found.keys.join(',')}');
      }
      if (mounted) setState(() { r = found; });
    } catch (e) {
      logIt('MartIQ account reload: $e');
    }
  }

  Future<void> _toggleFrozen() async {
    if (busy) return;
    setState(() { busy = true; pending = 'freeze'; });
    if (!await confirmAdminPassword(context, 'تأكيد بكلمة المرور')) {
      if (mounted) { setState(() { busy = false; pending = ''; }); }
      return;
    }
    if (!mounted) return;
    final wasFrozen = r['is_frozen'] == true;
    final target = !wasFrozen;
    try {
      await Supabase.instance.client.rpc('admin_set_frozen', params: {'target': r['user_id'], 'frozen': target});
      changed = true;
      if (mounted) setState(() { r['is_frozen'] = target; });
      _msg(target ? 'تم تجميد الحساب' : 'تم فك التجميد');
      SyncService.syncNow();
    } catch (e) {
      logIt('MartIQ freeze: $e');
      // السيرفر رفض: الصف بيفضل زي ما هو وبنقول له
      if (mounted) setState(() { r['is_frozen'] = wasFrozen; });
      _msg(adminErrorText(e, 'تعذر تنفيذ الطلب، والحساب كما هو'));
    } finally {
      if (mounted) setState(() { busy = false; pending = ''; });
    }
  }

  /// تعطيل كود التفعيل اللي الحساب ده استخدمه.
  Future<void> _revokeInvite() async {
    if (busy) return;
    setState(() { busy = true; pending = 'revoke'; });
    final sure = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6),
      title: const Text('تعطيل الكود'),
      content: Text('كود التفعيل الخاص بـ «${r['shop_name']}» سيعطل، ولن يمكن استخدامه مرة أخرى. هل تريد المتابعة؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('تعطيل'))],
    ));
    if (sure != true || !mounted) { if (mounted) setState(() { busy = false; pending = ''; }); return; }
    if (!await confirmAdminPassword(context, 'تأكيد بكلمة المرور')) {
      if (mounted) { setState(() { busy = false; pending = ''; }); }
      return;
    }
    if (!mounted) return;
    try {
      await Supabase.instance.client.rpc('revoke_invite', params: {'p_code': inviteCode}).timeout(const Duration(seconds: 20));
      changed = true;
      if (mounted) setState(() => inviteState = 'كود معطل');
      _msg('تم تعطيل الكود');
    } catch (e) {
      logIt('MartIQ admin revoke invite: $e');
      _msg(adminErrorText(e, 'تعذر تعطيل الكود'));
    } finally {
      if (mounted) setState(() { busy = false; pending = ''; });
    }
  }

  /// رجوع الكود المعطل شغال تاني.
  Future<void> _unrevokeInvite() async {
    if (busy) return;
    setState(() { busy = true; pending = 'unrevoke'; });
    if (!await confirmAdminPassword(context, 'تأكيد بكلمة المرور')) {
      if (mounted) { setState(() { busy = false; pending = ''; }); }
      return;
    }
    if (!mounted) return;
    try {
      await Supabase.instance.client.rpc('unrevoke_invite', params: {'p_code': inviteCode}).timeout(const Duration(seconds: 20));
      changed = true;
      // الليبل من الحالة الحقيقية بعد التحديث — مش من القيمة الراجعة
      await _loadInvite();
      if (!mounted) return;
      if (inviteState == 'كود معطل') {
        _msg('لم يتغير شيء، الكود ما زال معطل');
      } else if (inviteState == 'مستخدم') {
        _msg('تم رفع التعطيل، لكن الكود مستخدم بالفعل');
      } else if (inviteState == 'كود منتهي') {
        _msg('تم رفع التعطيل، لكن صلاحية الكود انتهت');
      } else {
        _msg('عاد الكود للعمل');
      }
    } catch (e) {
      logIt('MartIQ admin unrevoke invite: $e');
      final raw = e.toString().toLowerCase();
      if (raw.contains('could not find the function') || raw.contains('does not exist') || raw.contains('pgrst202') || raw.contains('404')) {
        _msg('غير متاح الآن');
      } else if (raw.contains('not allowed')) {
        _msg('غير مسموح لك بهذا الإجراء');
      } else {
        _msg('تعذر تنفيذ الطلب، حاول مرة أخرى');
      }
    } finally {
      if (mounted) setState(() { busy = false; pending = ''; });
    }
  }

  Future<void> _delete() async {
    if (busy) return;
    setState(() { busy = true; pending = 'delete'; });
    if (!await confirmAdminPassword(context, 'تأكيد بكلمة المرور')) {
      if (mounted) { setState(() { busy = false; pending = ''; }); _msg('كلمة المرور غير صحيحة، ولم يحذف شيء'); }
      return;
    }
    if (!mounted) return;
    final first = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('حذف حساب'),
      content: Text('سيتم حذف بيانات «${r['shop_name']}» والحساب بشكل نهائي. هل أنت متأكد؟', style: TextStyle(height: 1.5)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('لا')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger), child: const Text('متابعة'))],
    ));
    if (first != true || !mounted) { if (mounted) setState(() { busy = false; pending = ''; }); return; }
    final second = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('تأكيد نهائي'),
      content: Text('لا يمكن التراجع عن هذه الخطوة. اضغط «حذف» إن كنت متأكد.', style: TextStyle(height: 1.5)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger), child: const Text('حذف'))],
    ));
    if (second != true || !mounted) { if (mounted) setState(() { busy = false; pending = ''; }); return; }
    try {
      await Supabase.instance.client.rpc('admin_delete_account', params: {'target': r['user_id']});
      _msg('تم حذف الحساب بشكل نهائي');
      if (mounted) Navigator.pop(context, true);
      return;
    } catch (e) {
      logIt('MartIQ delete account: $e');
      _msg(adminErrorText(e, 'تعذر حذف الحساب'));
    } finally {
      if (mounted) setState(() { busy = false; pending = ''; });
    }
  }

  Widget _line(String label, String value) => Padding(
    padding: EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      Text(label, style: TextStyle(fontSize: 12, color: muted)),
      Spacer(),
      Flexible(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.left, style: TextStyle(fontSize: 13, color: navy, fontWeight: FontWeight.w700))),
    ]),
  );

  @override Widget build(BuildContext context) {
    final frozen = r['is_frozen'] == true;
    final shop = '${r['shop_name']}'.trim();
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: Text(shop.isEmpty ? 'حساب' : shop)),
      body: SafeArea(child: RefreshIndicator(onRefresh: _reload, child: ListView(padding: EdgeInsets.fromLTRB(14, 10, 14, 20), children: [
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            CircleAvatar(radius: 30, backgroundColor: widget.isMe ? sage : brandFill, child: Text(shop.isEmpty ? '؟' : shop.characters.first, style: TextStyle(color: onBrand, fontSize: 24, fontWeight: FontWeight.bold))),
            SizedBox(height: 10),
            Text(shop.isEmpty ? 'بدون اسم' : shop, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
            SizedBox(height: 4),
            Text('${r['username']}', textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: muted)),
            SizedBox(height: 8),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: (frozen ? Color(0xFFC9863F) : sage).withValues(alpha: .16), borderRadius: BorderRadius.circular(8)),
              child: Text(frozen ? 'موقوف' : 'نشط', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: frozen ? warnInk : sage)),
            ),
          ]),
        ),
        SizedBox(height: 12),
        Container(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            _line('تاريخ التسجيل', _day(r['created_at'])),
            Divider(height: 1),
            _line('كود التفعيل', inviteCode.isEmpty ? 'بدون كود' : inviteCode),
            const Divider(height: 1),
            _line('عدد المنتجات', _countOrDash(r['products_count'])),
            Divider(height: 1),
            _line('عدد عمليات البيع', _countOrDash(r['sales_count'])),
            Divider(height: 1),
            _line('إجمالي المبيعات', _moneyOrDash(r['sales_total'])),
            Divider(height: 1),
            _line('آخر نشاط', _day(r['last_activity'])),
            Divider(height: 1),
            _line('تنشيط الكود', _inviteUsedDay),
          ]),
        ),
        if (widget.isMe) ...[
          SizedBox(height: 18),
          const _InviteAdminCard(),
        ],
        if (!widget.isMe) ...[
          SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: (busy || !_canRevokeInvite) ? null : _revokeInvite,
            icon: Icon(Icons.block, color: _canRevokeInvite ? warnInk : muted, size: 20),
            label: pending == 'revoke'
              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: warnInk))
              : Text(inviteState == 'كود معطل' ? 'معطل' : 'تعطيل الكود', style: TextStyle(color: _canRevokeInvite ? warnInk : muted, fontWeight: FontWeight.w700)),
            style: OutlinedButton.styleFrom(minimumSize: Size(0, 48), side: BorderSide(color: (_canRevokeInvite ? const Color(0xFFC9863F) : line).withValues(alpha: .5))),
          ),
          if (inviteState == 'كود معطل') ...[
            SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : _unrevokeInvite,
              icon: Icon(Icons.check_circle_outline, color: sage, size: 20),
              label: pending == 'unrevoke'
                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: sage))
                : Text('تفعيل الكود', style: TextStyle(color: sage, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(minimumSize: Size(0, 48), side: BorderSide(color: sage.withValues(alpha: .5))),
            ),
          ],
          SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : _toggleFrozen,
            icon: Icon(frozen ? Icons.play_circle_outline : Icons.pause_circle_outline, color: frozen ? sage : Color(0xFFC9863F), size: 20),
            label: pending == 'freeze'
              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: frozen ? sage : warnInk))
              : Text(frozen ? 'فك التجميد' : 'تجميد الحساب', style: TextStyle(color: frozen ? sage : warnInk, fontWeight: FontWeight.w700)),
            style: OutlinedButton.styleFrom(minimumSize: Size(0, 48), side: BorderSide(color: (frozen ? sage : const Color(0xFFC9863F)).withValues(alpha: .5))),
          ),
          SizedBox(height: 10),
          FilledButton.icon(
            onPressed: busy ? null : _delete,
            icon: Icon(Icons.delete_outline, color: onDanger, size: 20),
            label: pending == 'delete'
              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onDanger))
              : Text('حذف الحساب', style: TextStyle(color: onDanger, fontWeight: FontWeight.bold)),
            style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger, minimumSize: const Size(0, 48)),
          ),
        ],
      ]))),
    ));
  }
}

/// شاشة مسح الباركود: كاميرا كاملة، بترجع نص الباركود، أو null لو المستخدم قفل.
class BarcodeScanPage extends StatefulWidget {
  const BarcodeScanPage({super.key});
  @override State<BarcodeScanPage> createState() => _BarcodeScanPageState();
}

class _BarcodeScanPageState extends State<BarcodeScanPage> {
  final MobileScannerController _c = MobileScannerController(formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.code128, BarcodeFormat.code39, BarcodeFormat.upcA, BarcodeFormat.upcE, BarcodeFormat.itf]);
  bool _done = false;
  /// حالة الفلاش زي ما الكاميرا بتقولها، مش تخمين من عندنا.
  bool _torchOn = false;
  /// الكاميرا مش متاحة (مفيش إذن أو مفيش كاميرا): الفلاش بيتقفل.
  bool _camDown = false;

  @override void dispose() { _c.dispose(); super.dispose(); }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text(t)));
  }

  /// الفلاش: بنقرأ حالة الكاميرا بعد كل ضغطة، ولو مش مدعوم بنقول للمستخدم بدل ما الزرار يبان شغال وهو مش شغال.
  Future<void> _toggleTorch() async {
    if (_camDown) { _msg('الكاميرا غير متاحة، لذا لا يوجد فلاش'); return; }
    try {
      if (_c.value.torchState == TorchState.unavailable) { _msg('هذه الكاميرا لا تدعم الفلاش'); return; }
      await _c.toggleTorch();
      if (!mounted) return;
      setState(() => _torchOn = _c.value.torchState == TorchState.on);
    } catch (e) {
      logIt('MartIQ torch: $e');
      _msg('تعذر تشغيل الفلاش على الكاميرا دي');
    }
  }

  void _hit(String raw) {
    final code = ShopDb.normBarcode(raw);
    if (code.isEmpty || _done) return;
    _done = true;
    Navigator.pop(context, code);
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: const Color(0xFF101619),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 6), child: Row(children: [
        IconButton(tooltip: 'إلغاء', icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(context)),
        const Spacer(),
        const Text('مسح باركود', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
        const Spacer(),
        IconButton(
          tooltip: _torchOn ? 'إطفاء الإضاءة' : 'تشغيل الإضاءة',
          icon: Icon(_torchOn ? Icons.flashlight_on : Icons.flashlight_off,
              color: _torchOn ? const Color(0xFFFFD54F) : (_camDown ? Colors.white24 : Colors.white70)),
          onPressed: _camDown ? null : _toggleTorch,
        ),
      ])),
      Expanded(child: Center(child: SizedBox(width: 260, height: 170, child: Stack(children: [
        MobileScanner(
          controller: _c,
          errorBuilder: (ctx, err, child) {
            if (!_camDown) {
              _camDown = true;
              WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) setState(() {}); });
            }
            return Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(
            'الكاميرا غير متاحة. اسمح للتطبيق باستخدام الكاميرا من إعدادات الهاتف ثم حاول مرة أخرى.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.7))));
          },
          onDetect: (capture) {
            for (final b in capture.barcodes) {
              final v = b.rawValue ?? '';
              if (v.trim().isNotEmpty) { _hit(v); return; }
            }
          },
        ),
        Positioned.fill(child: IgnorePointer(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(18))))),
        Align(alignment: Alignment.center, child: IgnorePointer(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 18), color: sage.withValues(alpha: .8)))),
      ])))),
      const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 8), child: Text('وجّه الكاميرا نحو الباركود', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700))),
      const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 22), child: Text('يعمل دون إنترنت، ويطلب إذن الكاميرا في المرة الأولى فقط.', style: TextStyle(color: Colors.white54, fontSize: 11.5))),
    ])),
  ));
}

/// غلاف التطبيق: القفل بيترسم فوق الـNavigator نفسه، فأي صفحة مفتوحة (تقارير، فورم منتج،
/// أي حاجة) بتبقى تحته ومش شايفاها ولا قابلة للاستخدام لما التطبيق يقفل.
Widget appLockShell(BuildContext ctx, Widget? child) => Directionality(
  textDirection: TextDirection.rtl,
  child: ValueListenableBuilder<int>(
    valueListenable: AccountStore.instance.revision,
    builder: (_, __, ___) {
      final pin = PinLock.instance;
      // صفحة كود التفعيل هي الاستثناء الوحيد: لما التفعيل تكون موقوفة بتظهر قبل القفل،
      // وبعد ما يتكتب كود جديد صحيح القفل بيظهر. مفيش أي صفحة تانية فوق القفل.
      final inviteFirst = AccountStore.instance.inviteChecked && AccountStore.instance.inviteBlocked;
      final showLock = AccountStore.instance.signedIn && pin.ready && pin.hasPin && !pin.unlocked && !inviteFirst;
      // منع التصوير شغال وقت القفل بس.
      // النافذة الأصلية بتفتح وFLAG_SECURE متفعّل دايمًا (حماية أول فريم)، فلازم مزامنة
      // إجبارية واحدة أول ما حالة القفل تبقى معروفة — وإلا الفلاج بيفضل شغال طول الجلسة.
      final lockKnown = pin.ready || (AccountStore.instance.inviteChecked && !AccountStore.instance.signedIn);
      if (lockKnown && !secureWindowSynced) {
        secureWindowSynced = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => setSecureWindow(showLock, force: true));
      } else if (showLock != secureWindowOn) {
        WidgetsBinding.instance.addPostFrameCallback((_) => setSecureWindow(showLock));
      }
      return Stack(children: [
        // القفل بوابة مش ستارة: المحتوى اللي تحته بيتقفل تمامًا — لا لمس ولا قراية بقارئ الشاشة.
        AbsorbPointer(
          absorbing: showLock,
          child: ExcludeSemantics(
            excluding: showLock,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        if (showLock) const Positioned.fill(child: PinScreen()),
      ]);
    },
  ),
);

class MartIQApp extends StatefulWidget {
  const MartIQApp({super.key});
  @override State<MartIQApp> createState() => _MartIQAppState();
}

class _MartIQAppState extends State<MartIQApp> with WidgetsBindingObserver {
  ThemeMode mode = ThemeMode.system;

  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    mode = appThemeMode.value;
    appThemeMode.addListener(_onMode);
  }

  void _onMode() { if (mounted) setState(() => mode = appThemeMode.value); }

  @override void dispose() {
    appThemeMode.removeListener(_onMode);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// التطبيق خارج المقدمة: نقفل التصوير فورًا (بلقطة «التطبيقات الحديثة»)،
  /// وأول ما يرجع نعيد التقييم بالقيمة الحقيقية — فالتصوير يرجع شغال لو مش مقفول.
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final pin = PinLock.instance;
      final inviteFirst = AccountStore.instance.inviteChecked && AccountStore.instance.inviteBlocked;
      final showLock = AccountStore.instance.signedIn && pin.ready && pin.hasPin && !pin.unlocked && !inviteFirst;
      setSecureWindow(showLock, force: true);
    } else {
      setSecureWindow(true, force: true);
    }
  }

  @override void didChangePlatformBrightness() { if (mounted) setState(() {}); }

  /// الزرار الخلفي والقفل ظاهر: الاستعادة بترجع للرمز، والرمز مبيقفلش التطبيق.
  /// أي حالة تانية بترجع للسلوك العادي (الرجوع من الرئيسية بيقفل التطبيق).
  @override Future<bool> didPopRoute() async {
    final pin = PinLock.instance;
    final inviteFirst = AccountStore.instance.inviteChecked && AccountStore.instance.inviteBlocked;
    final locked = AccountStore.instance.signedIn && pin.ready && pin.hasPin && !pin.unlocked && !inviteFirst;
    if (locked) {
      if (pinRecoveryOpen.value) pinRecoveryOpen.value = false;
      return true;
    }
    return super.didPopRoute();
  }

  @override Widget build(BuildContext context) {
    final platformDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final isDark = mode == ThemeMode.dark || (mode == ThemeMode.system && platformDark);
    activePalette.value = isDark ? darkPalette : lightPalette;
    return MaterialApp(
      debugShowCheckedModeBanner: false, title: 'MartIQ',
      scaffoldMessengerKey: appMessengerKey,
      localizationsDelegates: const [af.AppFlowyEditorLocalizations.delegate],
      theme: martiqTheme(Brightness.light),
      darkTheme: martiqTheme(Brightness.dark),
      themeMode: mode,
      themeAnimationDuration: Duration.zero,
      builder: appLockShell,
      home: ValueListenableBuilder<String>(valueListenable: currencySymbol, builder: (_, __, ___) => AccountGate()));
  }
}


/// لون البيل المختار (اتاخد بالقطارة من صورة المستخدم).
const Color pillNavy = Color(0xFF1F3449);

/// أزرار علوية بشكل بيل: المختار كحلي بنص أبيض، وغير المختار أبيض بحد رفيع.
Widget pillTabs(List<List<String>> items, String selected, void Function(String) onTap) {
  final dark = activePalette.value == darkPalette;
  return Row(children: [
  for (final it in items) Expanded(child: GestureDetector(
    onTap: () => onTap(it[0]),
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        // قاعدة واحدة: المحدد #2C4A64، وغير المحدد لون السطح من غير إطار
        color: selected == it[0] ? kChipSelected : card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: selected == it[0] ? kChipSelected : Colors.transparent),
      ),
      child: Text(it[1], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected == it[0] ? Colors.white : navy)),
    ),
  )),
]);
}


/// شاشة «المرفوض»: كل سطر رفضه السيرفر، بسببه وبإجراءين — إعادة المحاولة أو الحذف.
class RejectedRowsPage extends StatefulWidget {
  const RejectedRowsPage({super.key});
  @override State<RejectedRowsPage> createState() => _RejectedRowsPageState();
}

class _RejectedRowsPageState extends State<RejectedRowsPage> {
  bool loading = true;
  bool retryingAll = false;
  List<Map<String, Object?>> rows = [];

  /// عدّاد إعادات مؤقت: أي إعادة (فردية أو جماعية) بتتجمع في نافذة قصيرة،
  /// وبعد آخر سطر بيطلع ملخص واحد + مزامنة واحدة.
  int _pendingRetries = 0;
  Timer? _retryTimer;

  void _queueRetry(int n) {
    if (n <= 0) return;
    _pendingRetries += n;
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(milliseconds: 2500), () {
      final total = _pendingRetries;
      _pendingRetries = 0;
      if (total <= 0) return;
      SyncService.syncNow();
      _toast('أُعيدت $total حركة إلى الطابور وستتم المحاولة مع المزامنة');
    });
  }

  @override void dispose() {
    _retryTimer?.cancel();
    _retryTimer = null;
    // مفيش رسالة تطلع بعد ما الشاشة تتقفل
    try { appMessengerKey.currentState?.clearSnackBars(); } catch (_) {}
    super.dispose();
  }

  /// رسالة واحدة بس: أي رسالة قديمة تتشال قبل الجديدة، ومفيش طابور رسائل.
  void _toast(String text) {
    if (!mounted) return;
    final m = appMessengerKey.currentState ?? ScaffoldMessenger.of(context);
    m.clearSnackBars();
    m.showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text(text)));
  }

  /// إعادة الكل: دفعة واحدة، مزامنة واحدة، ورسالة واحدة بالعدد الفعلي.
  Future<void> _retryAll() async {
    if (retryingAll) return;
    setState(() => retryingAll = true);
    var n = 0;
    try {
      n = await ShopDb.instance.retryAllQuarantined();
    } catch (e) {
      logIt('MartIQ rejects retryAll: $e');
    }
    await load();
    if (mounted) setState(() => retryingAll = false);
    if (n > 0) {
      _queueRetry(n);
    } else {
      _toast('لا توجد سطور للإعادة');
    }
  }

  @override void initState() { super.initState(); load(); }

  bool signedIn = true;

  Future<void> load() async {
    try {
      // الصفحة بتحرس نفسها: لازم جلسة، والملف لازم يكون ملف الحساب الحالي
      if (!AccountStore.instance.signedIn) {
        if (mounted) setState(() { rows = []; signedIn = false; loading = false; });
        return;
      }
      await ShopDb.instance.ensureFor(AccountStore.instance.sessionKey);
      final q = await ShopDb.instance.quarantinedRows(limit: 300);
      if (mounted) setState(() { rows = q; signedIn = true; loading = false; });
    } catch (e) {
      logIt('MartIQ rejects load: $e');
      if (mounted) setState(() => loading = false);
    }
  }

  String _type(Object? t) {
    switch ('${t ?? ''}') {
      case 'sales': return 'بيعة';
      case 'returns': return 'مرتجع';
      case 'products': return 'صنف';
      case 'stock_moves': return 'حركة مخزون';
      case 'expenses': return 'مصروف';
      case 'customers': return 'عميل';
      case 'suppliers': return 'مورد';
    }
    return 'سطر';
  }

  /// الرسائل اللي بتتعرض في «السطور المرفوضة»: سبب الخادم الحقيقي بالعربي.
  String _friendly(String msg) => rejectReasonAr(msg);

  String _reason(Map<String, Object?> r) {
    final msg = '${r['server_message'] ?? ''}'.trim();
    if (msg.isNotEmpty) return _friendly(msg);
    switch ('${r['server_code'] ?? ''}') {
      case 'MQS01': return 'المخزون على الخادم غير كافٍ لهذه الحركة';
      case 'LOCAL': return 'السطر ناقص بيانات ومحتاج يتسجل من جديد';
    }
    return 'الخادم رفض السطر';
  }

  String _detail(Map<String, Object?> r) {
    final code = '${r['code'] ?? ''}'.trim();
    final qty = numOf(r['qty']);
    final parts = <String>[];
    if (code.isNotEmpty) parts.add('الكود $code');
    if (qty != 0) parts.add('الكمية ${money.format(qty)}');
    final at = DateTime.tryParse('${r['created_at'] ?? ''}');
    if (at != null) parts.add(DateFormat('yyyy/MM/dd HH:mm').format(at.toLocal()));
    return parts.join(' • ');
  }

  Future<void> _retry(Map<String, Object?> r) async {
    final n = await ShopDb.instance.retryQuarantined('${r['sync_id']}');
    await load();
    if (n > 0) {
      _queueRetry(n);
    } else {
      _toast('السطر لم يعد موجودًا');
    }
  }

  Future<void> _remove(Map<String, Object?> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        backgroundColor: card,
        title: Text('حذف من القائمة؟', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy)),
        content: Text('لن يُسجَّل هذا السطر بعد الآن، ولن يُحسب في أي أرقام. هل تريد الحذف؟', style: TextStyle(fontSize: 12.5, color: navy, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('حذف', style: TextStyle(color: danger, fontWeight: FontWeight.w800))),
        ],
      )),
    );
    if (ok != true) return;
    await ShopDb.instance.deleteQuarantined('${r['sync_id']}');
    await load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 1), content: Text('تم الحذف من القائمة')));
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('السطور المرفوضة'), actions: [
      if (!loading && rows.isNotEmpty)
        retryingAll
          ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))))
          : TextButton(onPressed: _retryAll, child: const Text('إعادة الكل')),
    ]),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : !signedIn
        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('سجّل الدخول الأول', style: TextStyle(fontSize: 14, color: muted, fontWeight: FontWeight.w700))))
        : rows.isEmpty
        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('لا توجد عمليات مرفوضة', style: TextStyle(fontSize: 14, color: muted, fontWeight: FontWeight.w700))))
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, kFabClear),
            itemCount: rows.length,
            itemBuilder: (ctx, i) {
              final r = rows[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: warnInk.withValues(alpha: .14), borderRadius: BorderRadius.circular(7)),
                      child: Text(_type(r['table_name']), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: warnInk)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_detail(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted))),
                  ]),
                  const SizedBox(height: 6),
                  Text(_reason(r), style: TextStyle(fontSize: 12.5, height: 1.5, color: navy, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(children: [
                    TextButton.icon(
                      onPressed: () => _retry(r),
                      icon: Icon(Icons.refresh_rounded, size: 17, color: sage),
                      label: Text('إعادة المحاولة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sage)),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _remove(r),
                      icon: Icon(Icons.delete_outline_rounded, size: 17, color: danger),
                      label: Text('حذف من القائمة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: danger)),
                    ),
                  ]),
                ]),
              );
            },
          ),
  ));
}

/// تنبيه في الرئيسية بعدد السطور المرفوضة — عشان بيعة ما تختفيش في صمت.
class RejectedNotice extends StatefulWidget {
  const RejectedNotice({super.key});
  @override State<RejectedNotice> createState() => _RejectedNoticeState();
}

class _RejectedNoticeState extends State<RejectedNotice> {
  int count = 0;
  @override void initState() { super.initState(); _load(); dataRevision.addListener(_load); }
  @override void dispose() { dataRevision.removeListener(_load); super.dispose(); }
  Future<void> _load() async {
    try {
      final q = await ShopDb.instance.quarantinedRows(limit: 300);
      if (mounted && q.length != count) setState(() => count = q.length);
    } catch (_) {}
  }
  @override Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Material(
        color: warnInk.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const RejectedRowsPage()));
            _load();
          },
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              Icon(Icons.error_outline_rounded, size: 20, color: warnInk),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('$count سطر مرفوض', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 2),
                Text('الخادم رفضها ومحتاجة مراجعة', style: TextStyle(fontSize: 11, color: muted)),
              ])),
              Icon(Icons.chevron_left, size: 20, color: muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// صفحة عامة بتتنقل من الرئيسية: نفس الصفحات القديمة، بس في شاشة لوحدها.
Future<void> openPage(BuildContext context, String title, Widget body) => Navigator.push(context, MaterialPageRoute(builder: (_) => _PushedPage(title: title, body: body)));

/// نفس هيدر الرئيسية على أي شاشة بتتفتح من الرئيسية: عنوان + تحديث + إشعارات،
/// والرجوع في مكان المنيو.
class _PushedPage extends StatefulWidget {
  final String title;
  final Widget body;
  const _PushedPage({required this.title, required this.body});
  @override State<_PushedPage> createState() => _PushedPageState();
}

class _PushedPageState extends State<_PushedPage> {
  bool _refreshing = false;
  bool _calcOpen = false;

  Future<void> _refreshNow() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    refreshTick.value++;
    await Future.delayed(const Duration(milliseconds: 550));
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage()));
  }

  @override Widget build(BuildContext context) => PopScope(
    canPop: !_calcOpen,
    onPopInvokedWithResult: (didPop, _) { if (!didPop && _calcOpen) setState(() => _calcOpen = false); },
    child: Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(
      centerTitle: true,
      title: brandWordmark(size: 20, weight: FontWeight.w800),
      leading: IconButton(tooltip: 'رجوع', icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => Navigator.maybePop(context)),
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: _refreshing ? null : _refreshNow,
          icon: _refreshing
            ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: navy))
            : Icon(Icons.refresh_rounded, color: navy),
        ),
        IconButton(tooltip: 'الإشعارات', onPressed: _openNotifications, icon: Icon(Icons.notifications_none_rounded, color: navy)),
        SizedBox(width: 4),
      ],
    ),
    floatingActionButton: ValueListenableBuilder<bool>(
      valueListenable: calcVisible,
      builder: (_, vis, __) => vis ? const SizedBox.shrink() : Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: calcFabButton(() => setState(() => _calcOpen = true)),
      ),
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    // اسم الشاشة تحت الهيدر كعنوان للصفحة، والهيدر بيفضل MartIQ زي باقي الشاشات
    body: Stack(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text(widget.title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy))),
        Expanded(child: widget.body),
      ]),
      Positioned.fill(child: CalcOverlay(open: _calcOpen, onClose: () => setState(() => _calcOpen = false))),
    ]),
  )));
}

/// زرار الحاسبة العائم: نفس الشكل والمكان والظل في كل الشاشات.
/// الأيقونة أيقونة Material نفسها (calculate) مش صورة، وبتتبدل فورًا مع الوضع:
/// نهاري = أيقونة بيضاء على دايرة كحلي، ليلي = أيقونة سودة على دايرة فاتحة.
Widget calcFabButton(VoidCallback onTap, {bool? forceLight}) => ValueListenableBuilder<Palette>(
  valueListenable: activePalette,
  builder: (_, palette, __) {
    final light = forceLight ?? (palette != darkPalette);
    // أيقونة واحدة (calculate) بألوان الثيم نفسها: في النهاري دايرة سطح بيضاء
    // وأيقونة بلون النص الأساسي، وفي الليلي دايرة العلامة الغامقة وأيقونة بلون النص الفاتح.
    final fill = light ? palette.surface : palette.brand;
    final ink = palette.ink;
    return Tooltip(
      message: 'الحاسبة',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: kCalcFabSize, height: kCalcFabSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: light ? Border.all(color: palette.line, width: 1) : null,
            boxShadow: light
                ? const [BoxShadow(color: Color(0x1F1F3449), blurRadius: 10, spreadRadius: 1, offset: Offset(0, 2))]
                : const [BoxShadow(color: Color(0x33000000), blurRadius: 10, spreadRadius: 1, offset: Offset(0, 2))],
          ),
          child: Icon(Icons.calculate, size: kCalcFabIconSize, color: ink),
        ),
      ),
    );
  },
);

/// نافذة الحاسبة العائمة: نفس ستايل «حول التطبيق»، الهيدر بيتسحب، والسحب محدود بحدود الشاشة.
class CalcWindow extends StatefulWidget {
  final VoidCallback onClose;
  const CalcWindow({super.key, required this.onClose});
  @override State<CalcWindow> createState() => _CalcWindowState();
}

class _CalcWindowState extends State<CalcWindow> {
  Offset? pos;
  Offset? _dragLast;
  static const double w = 336;
  static const double h = 548;

  @override void initState() {
    super.initState();
    // ألوان الحاسبة من الثيم الحالي: لازم تعيد البناء لما الثيم يتغيّر أو يتحمّل
    // (كانت بتفضل على لون الثيم القديم لحد أول ضغطة زر)
    activePalette.addListener(_onPaletteChanged);
  }

  void _onPaletteChanged() { if (mounted) setState(() {}); }

  @override void dispose() {
    activePalette.removeListener(_onPaletteChanged);
    super.dispose();
  }

  @override Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final maxX = (size.width - w - 8).clamp(0.0, double.infinity);
    final maxY = (size.height - h - 8).clamp(0.0, double.infinity);
    final at = Offset((pos?.dx ?? (size.width - w) / 2).clamp(0.0, maxX), (pos?.dy ?? (size.height - h) / 2).clamp(0.0, maxY));
    return Stack(children: [Positioned(
      left: at.dx, top: at.dy,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: w, height: h,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x331F3449), blurRadius: 24, offset: Offset(0, 10))], border: Border.all(color: line)),
          child: Column(children: [
            // السحب على مستوى المؤشر: النافذة بتتبع الصبع فورًا من غير أي تأخير
            Listener(
              onPointerDown: (e) => _dragLast = e.position,
              onPointerMove: (e) {
                final last = _dragLast;
                if (last == null) return;
                final d = e.position - last;
                _dragLast = e.position;
                setState(() => pos = Offset((at.dx + d.dx).clamp(0.0, maxX), (at.dy + d.dy).clamp(0.0, maxY)));
              },
              onPointerUp: (_) => _dragLast = null,
              onPointerCancel: (_) => _dragLast = null,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                decoration: BoxDecoration(color: softFill, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
                child: Row(children: [
                  Icon(Icons.drag_indicator, size: 18, color: muted),
                  const SizedBox(width: 6),
                  Expanded(child: Text('الحاسبة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy))),
                  InkWell(borderRadius: BorderRadius.circular(20), onTap: widget.onClose, child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.close_rounded, size: 20, color: navy))),
                ]),
              ),
            ),
            const Expanded(child: Center(child: CalculatorPage())),
          ]),
        ),
      ),
    )]);
  }
}

/// هل نافذة الحاسبة على الشاشة دلوقتي؟ بيشمل مدة القفل كمان،
/// عشان زرار الحاسبة ميظهرش واللوحة لسه بتقفل.
final ValueNotifier<bool> calcVisible = ValueNotifier<bool>(false);

/// فتح وقفل نافذة الحاسبة: بتكبر وتظهر من نص الشاشة بالظبط، وبترجع لنصها وهي بتقفل.
class CalcOverlay extends StatefulWidget {
  final bool open;
  final VoidCallback onClose;
  const CalcOverlay({super.key, required this.open, required this.onClose});
  @override State<CalcOverlay> createState() => _CalcOverlayState();
}

class _CalcOverlayState extends State<CalcOverlay> with SingleTickerProviderStateMixin {
  static const Duration openMs = Duration(milliseconds: 220);
  static const Duration closeMs = Duration(milliseconds: 180);
  late final AnimationController _c = AnimationController(vsync: this, duration: openMs, reverseDuration: closeMs)..addListener(_syncVisible);
  bool _panel = false;

  /// الزرار بيختفي طول ما اللوحة موجودة، بما فيها مدة القفل، ويرجع بعد ما تختفي خالص.
  void _syncVisible() {
    final v = _panel && _c.value > 0;
    if (calcVisible.value != v) calcVisible.value = v;
  }

  @override void initState() {
    super.initState();
    if (widget.open) { _panel = true; _c.forward(); }
  }

  @override void didUpdateWidget(CalcOverlay old) {
    super.didUpdateWidget(old);
    if (widget.open == old.open) return;
    if (widget.open) {
      setState(() => _panel = true);
      _c.forward();
    } else {
      _c.reverse().whenComplete(() {
        if (!mounted) return;
        setState(() => _panel = false);
        _syncVisible();
      });
    }
  }

  @override void dispose() {
    if (calcVisible.value) calcVisible.value = false;
    _c.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context) {
    final scale = Tween<double>(begin: 0.72, end: 1).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    return Stack(children: [
      if (_panel) Positioned.fill(child: FadeTransition(opacity: fade, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onClose, child: Container(color: Colors.black.withValues(alpha: .25))))),
      if (_panel) Positioned.fill(child: IgnorePointer(ignoring: !widget.open, child: FadeTransition(opacity: fade, child: ScaleTransition(scale: scale, alignment: Alignment.center, child: CalcWindow(onClose: widget.onClose))))),
    ]);
  }
}

/// الرئيسية: ٣ كروت أرقام + ٣ أزرار (بيع، إضافة، مرتجع) + آخر ١٠ عمليات.
class HomeDashboard extends StatefulWidget {
  /// زرار «إضافة» في الرئيسية بيفتح تاب المخزون نفسه (كارت الإضافة أول التاب).
  final VoidCallback? onGoStock;
  const HomeDashboard({super.key, this.onGoStock});
  @override State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  List<Map<String, Object?>> products = [];
  List<Map<String, Object?>> sales = [];
  // مرتجعات آخر يومين: بتتقرا من الداتابيز المحلية، فالحساب شغال أوفلاين وبيتحدّث بالمزامنة.
  List<Map<String, Object?>> returns = [];
  bool loading = true;

  @override void initState() {
    super.initState();
    dataRevision.addListener(_onData);
    refreshTick.addListener(_onData);
    // السحب بينتهي بـbumpRevision: من غيره الأرقام بتفضل قديمة لحد أول تعديل محلي
    AccountStore.instance.revision.addListener(_onData);
    _load();
  }
  @override void dispose() {
    dataRevision.removeListener(_onData);
    refreshTick.removeListener(_onData);
    AccountStore.instance.revision.removeListener(_onData);
    super.dispose();
  }
  void _onData() => _load();

  bool get _dbBelongsHere {
    final key = AccountStore.instance.sessionKey.trim().toLowerCase();
    return key.isNotEmpty && ShopDb.instance.ownerKey == key;
  }

  Future<void> _load() async {
    if (!_dbBelongsHere) { if (mounted) setState(() { products = []; sales = []; returns = []; }); return; }
    for (var attempt = 0; attempt < 6; attempt++) {
      if (!_dbBelongsHere) return;
      try {
        final p = await ShopDb.instance.products();
        final r = await ShopDb.instance.sales(days: 30);
        final ret = await ShopDb.instance.returnsSince(2);
        final log = await ShopDb.instance.salesLog(limit: 10);
        if (!_dbBelongsHere) return;
        if (mounted) setState(() { products = p; sales = r; returns = ret; _recent = log; loading = false; });
        return;
      } catch (_) { await Future.delayed(const Duration(milliseconds: 350)); }
    }
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, Object?>> _recent = [];

  double _revenue(Map<String, Object?> r) => r['revenue'] != null ? numOf(r['revenue']) : numOf(r['qty']) * numOf(r['unit_price']);

  @override Widget build(BuildContext context) {
    final avg = avgCostByCode(products);
    final today = DateTime.now();
    bool isToday(Object? raw) {
      final d = DateTime.tryParse('${raw ?? ''}')?.toLocal();
      return d != null && d.year == today.year && d.month == today.month && d.day == today.day;
    }
    final todaySales = sales.where((r) => isToday(r['created_at'])).toList();
    final net = dayNetOf(sales: sales, returns: returns, avgByCode: avg, isToday: isToday, revenueOf: _revenue);
    final revenue = net.revenue;
    final profit = net.profit;
    // الأكثر مبيعًا والأكثر ربحًا — من مبيعات النهاردة بس
    final soldQty = <String, double>{};
    final prodProfit = <String, double>{};
    for (final r in todaySales) {
      final n = '${r['product_name'] ?? ''}'.trim();
      if (n.isEmpty) continue;
      soldQty[n] = (soldQty[n] ?? 0) + numOf(r['qty']);
      prodProfit[n] = (prodProfit[n] ?? 0) + (saleProfitOf(r, avg) ?? 0);
    }
    String? topOf(Map<String, double> m) => m.isEmpty ? null : m.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    final topSold = topOf(soldQty), topProfit = topOf(prodProfit);
    return Directionality(textDirection: TextDirection.rtl, child: ListView(key: const PageStorageKey('home-dash-scroll'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(12, 8, 12, kFabClear), children: [
      const RejectedNotice(),
      // الثلاثة كروت بنفس الارتفاع بالظبط — IntrinsicHeight + stretch، مفيش سطر زيادة في أي كارت
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _kpi('إيراد اليوم', '${money.format(revenue)} $curSym', Icons.payments_outlined, sage)),
        const SizedBox(width: 8),
        Expanded(child: _kpi('ربح البيع اليوم', '${money.format(profit)} $curSym', Icons.trending_up, const Color(0xFF547C91))),
        const SizedBox(width: 8),
        Expanded(child: _kpi('عدد الأصناف', money.format(products.length.toDouble()), Icons.inventory_2_outlined, navy)),
      ])),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _action('بيع', Icons.point_of_sale, kHomeActionColor, () => openPage(context, 'بيع', InventoryPage(section: 'sell')))),
        const SizedBox(width: 8),
        Expanded(child: _action('إضافة منتج', Icons.add_box_outlined, kHomeActionColor, () => widget.onGoStock != null ? widget.onGoStock!() : openPage(context, 'إضافة منتج', InventoryPage(section: 'add')))),
        const SizedBox(width: 8),
        Expanded(child: _action('مرتجع', Icons.assignment_return_outlined, kHomeActionColor, () => openPage(context, 'مرتجع', const ReturnsPage()))),
      ]),
      const SizedBox(height: 14),
      Card(elevation: 0, color: card, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(padding: const EdgeInsets.fromLTRB(12, 10, 12, 10), decoration: BoxDecoration(color: softFill, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))), child: Row(children: [
          Icon(Icons.history, size: 17, color: navy), const SizedBox(width: 7),
          Text('آخر ١٠ عمليات', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: navy)),
          const Spacer(),
          if (_recent.isNotEmpty) Text(_recent.length == 1 ? 'عملية واحدة' : '${_recent.length} عمليات', style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
        ])),
        if (loading) const Padding(padding: EdgeInsets.all(18), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))))
        else if (_recent.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text('لا توجد عمليات بعد', style: TextStyle(fontSize: 12.5, color: muted)))
        else ...[
          // هيدر الجدول: كل رقم تحت عموده
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
            child: Row(children: [
              Expanded(flex: 5, child: Text('الصنف', style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
              Expanded(flex: 2, child: Text('الكود', textAlign: TextAlign.center, style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
              Expanded(flex: 3, child: Text('الأوردر', textAlign: TextAlign.center, style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
              Expanded(flex: 2, child: Text('الإيراد', textAlign: TextAlign.center, style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
            ]),
          ),
          for (final r in _recent.take(10)) Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
            child: Row(children: [
              Expanded(flex: 5, child: Text('${r['product_name'] ?? '-'}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w700, color: navy))),
              Expanded(flex: 2, child: Text('${r['code'] ?? ''}', textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: navy))),
              Expanded(flex: 3, child: Text('${r['order_no'] ?? '—'}', textAlign: TextAlign.center, textDirection: TextDirection.ltr, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted))),
              Expanded(flex: 2, child: Text('${money.format(_revenue(r))}', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: navy))),
            ]),
          ),
        ],
      ])),
      const SizedBox(height: 14),
      // كارت مستقل لملخص مبيعات اليوم
      Card(elevation: 0, color: card, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(padding: const EdgeInsets.fromLTRB(12, 10, 12, 10), decoration: BoxDecoration(color: softFill, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))), child: Row(children: [
          Icon(Icons.today_outlined, size: 17, color: navy), const SizedBox(width: 7),
          Text('ملخص مبيعات اليوم', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: navy)),
          const Spacer(),
          Text(DateFormat('dd/MM').format(today), style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(10, 12, 10, 14), child: Row(children: [
          Expanded(child: _todayStat('عمليات البيع', '${todaySales.length}')),
          Container(width: 1, height: 34, color: line),
          Expanded(child: _todayStat('إجمالي المبيعات', '${money.format(revenue)} $curSym')),
          Container(width: 1, height: 34, color: line),
          Expanded(child: _todayStat('ربح البيع', '${money.format(profit)} $curSym')),
        ])),
        _todayRow('الأكثر مبيعًا', topSold == null ? '—' : '$topSold • ${_qtyWord(soldQty[topSold] ?? 0)}'),
        _todayRow('الأكثر ربحًا', topProfit == null ? '—' : '$topProfit • ${money.format(prodProfit[topProfit] ?? 0)} $curSym'),
        const SizedBox(height: 4),
      ])),
    ]));
  }

  /// الكمية بكلمة عربية مظبوطة: ١ قطعة، ٢ قطعتين، ٣-١٠ قطع، وأكتر قطعة
  String _qtyWord(double q) {
    final n = q == q.roundToDouble() ? q.toInt() : null;
    final word = n == 1 ? 'قطعة' : n == 2 ? 'قطعتين' : (n != null && n >= 3 && n <= 10) ? 'قطع' : 'قطعة';
    return '${money.format(q)} $word';
  }

  /// سطر جوه كارت ملخص اليوم: الاسم على جنب والرقم على الجنب التاني
  Widget _todayRow(String label, String value) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
    child: Row(children: [
      Text(label, style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
      const SizedBox(width: 10),
      Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.left, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: navy))),
    ]),
  );

  Widget _todayStat(String label, String value) => Column(mainAxisSize: MainAxisSize.min, children: [
    FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy))),
    const SizedBox(height: 3),
    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: muted)),
  ]);

  Widget _kpi(String label, String value, IconData icon, Color accent) => Container(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 11),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineColor)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
      Icon(icon, size: 16, color: accent),
      const SizedBox(height: 6),
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: navy)),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w600)),
    ]),
  );

  Widget _action(String label, IconData icon, Color color, VoidCallback tap) => InkWell(
    borderRadius: BorderRadius.circular(16), onTap: tap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        Icon(icon, size: 22, color: Colors.white),
        const SizedBox(height: 6),
        // النص بيتصغّر لوحده لو الزرار ضاق — مفيش قص ولا نقط
        FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white))),
      ]),
    ),
  );
}

/// «الحسابات»: ٣ أزرار، كل واحدة بتفتح صفحتها.
class AccountsHub extends StatefulWidget {
  const AccountsHub({super.key});
  @override State<AccountsHub> createState() => _AccountsHubState();
}

class _AccountsHubState extends State<AccountsHub> {
  String tab = 'expenses';
  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: pillTabs(const [['expenses', 'المصروفات'], ['customers', 'العملاء'], ['suppliers', 'الموردين']], tab, (k) => setState(() => tab = k))),
    Expanded(child: ManagementPage(key: ValueKey('accounts-$tab'), embedded: false, only: {tab}, edgeToEdge: true)),
  ]));
}

/// صفحة المرتجعات: بيلين (مشتريات / مبيعات) وكل واحد بيعرض قسمه.
class ReturnsPage extends StatefulWidget {
  const ReturnsPage({super.key});
  @override State<ReturnsPage> createState() => _ReturnsPageState();
}

class _ReturnsPageState extends State<ReturnsPage> {
  String tab = 'ret_sale';
  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: pillTabs(const [['ret_sale', 'مردودات مبيعات'], ['ret_purchase', 'مردودات مشتريات']], tab, (k) => setState(() => tab = k))),
    Expanded(child: ManagementPage(key: ValueKey('returns-$tab'), embedded: false, only: {tab}, edgeToEdge: true)),
  ]));
}

/// مساحة تحت آخر عنصر في أي صفحة فيها زرار الحاسبة: قطر الزرار ٥٦ + المسافة اللي
/// بيقف بيها فوق اللي تحته ٢٠ = ٧٦. ده أقل مساحة تخلي آخر صف يتزح بالكامل تحت الزرار.
const double kFabClear = 92;

/// أيقونة زرار الحاسبة العائم — أيقونة المستخدم زي ما هي، من غير أي تعديل.
/// قطر زرار الحاسبة العائم. كبّرناه عشان يبان.
const double kCalcFabSize = 68;
/// مقاس أيقونة الحاسبة داخل الزرار (نفس نسبة باقي أزرار التطبيق).
const double kCalcFabIconSize = 34;

const String kCalculatorIconAsset = 'assets/calc_fab_navy.png';
/// أيقونة زر الحاسبة في الوضع العادي بس.
const String kCalculatorIconAssetLight = 'assets/calc_fab_white.png';

/// لون التلات أزرار في الرئيسية: سادة، بدون تدرج، في الفاتح والمظلم.
const Color kHomeActionColor = Color(0xFF2C4A64);
/// زرار التأكيد في أي نافذة منبثقة (نعم/تأكيد/موافق/حفظ). أزرار الحذف والخطر ليها لونها.
const Color kConfirmFill = Color(0xFF2C4A64);
// قاعدة الشرائح/التابات: غير المحدد بدون إطار، والمحدد لون واحد #2C4A64
const Color kChipSelected = Color(0xFF2C4A64);

class HomePage extends StatefulWidget { final Future<void> Function()? onSignOut; const HomePage({super.key, this.onSignOut}); @override State<HomePage> createState() => _HomePageState(); }
class _HomePageState extends State<HomePage> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int tab = 0;
  String shopName = 'MartIQ';
  bool hasUnread = false;
  int localUnread = 0;
  bool _tabReady = false;
  bool _drawerOpen = false;
  bool _calcOpen = false;

  // سحب بين التابات الخمسة: الصفحة بتتبع الصباع، وبعدين تستقر أو ترجع مكانها
  final ValueNotifier<double> _drag = ValueNotifier<double>(0);
  bool _dragBlocked = false;
  Widget? _peekPage;
  // الصفحات بتتبني في كل مرة الصفحة الأم بتتبني، عشان أي تغيير في الوضع أو الثيم
  // يوصلها في نفس الفريم. الحالة نفسها محفوظة عند كل صفحة بمفتاحها الثابت.
  List<Widget> get _builtPages => _pages;
  double _animFrom = 0, _animTo = 0;
  int? _pendingTab;
  // الصفحة اللي بتدخل مع السحب نسخة للعرض بس: ليها سكرول كونترولر لوحدها،
  // وإلا الاتنين بيعلقوا على نفس PrimaryScrollController وده بيكسر السكرول.
  final ScrollController _peekScroll = ScrollController();
  late final AnimationController _swipeAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
    ..addListener(() {
      if (!mounted) return;
      final t = Curves.easeOutCubic.transform(_swipeAnim.value);
      _drag.value = _animFrom + (_animTo - _animFrom) * t;
    })
    ..addStatusListener((st) {
      if (st != AnimationStatus.completed || !mounted) return;
      final pending = _pendingTab;
      _pendingTab = null;
      _peekPage = null;
      if (pending != null) setState(() => tab = pending);
      _drag.value = 0;
    });

  /// بداية السحب: الشريط الأوسط بس (مش الأطراف)، ومش جوه خانة كتابة، ومش والحاسبة مفتوحة.
  /// مكان بداية اللمسة: بيتقاس على أول ما الصباع نزل، مش على لحظة ما السحب اتعرّف عليه.
  bool _edgeBlocked = false;
  void _swipeDown(DragDownDetails d) {
    _edgeBlocked = false;
    final w = MediaQuery.of(context).size.width;
    final x = d.globalPosition.dx;
    // الأطراف مش للتنقل: الشريط الأوسط بس
    if (x < 24 || x > w - 24) { _edgeBlocked = true; return; }
    final f = FocusManager.instance.primaryFocus;
    if (f != null && f.context?.widget is EditableText) { _edgeBlocked = true; return; }
    if (_calcOpen || _drawerOpen) _edgeBlocked = true;
  }

  void _swipeStart(DragStartDetails d) {
    _dragBlocked = _edgeBlocked;
    _drag.value = 0;
    _peekPage = null;
    _pendingTab = null;
    if (_dragBlocked) return;
    _swipeAnim.stop();
  }

  /// الصفحة اللي بتدخل: بتتحدد مرة واحدة أول ما نعرف الاتجاه، مش كل فريم.
  /// مفيش لفّ دائري: عند أول صفحة أو آخر صفحة مفيش صفحة جاية.
  void _ensurePeek(double dx) {
    if (_peekPage != null || dx == 0) return;
    final pages = _builtPages;
    final idx = _safeTab + (dx > 0 ? 1 : -1);
    if (idx < 0 || idx >= pages.length) return;
    _peekPage = pages[idx];
  }

  void _swipeUpdate(DragUpdateDetails d) {
    if (_dragBlocked) return;
    final w = MediaQuery.of(context).size.width;
    var next = _drag.value + d.delta.dx;
    // الطرف: السحب بره آخر صفحة أو قبل أول صفحة مابيتحركش خالص — مفيش لفّ
    final n = _builtPages.length;
    if (next > 0 && _safeTab + 1 >= n) next = 0;
    if (next < 0 && _safeTab <= 0) next = 0;
    final dx = next.clamp(-w, w);
    if (dx == _drag.value) return;
    _ensurePeek(dx);
    _drag.value = dx; // بلا setState: الحركة لوحدها هي اللي بتعيد الرسم
  }

  void _swipeEnd(DragEndDetails d) {
    if (_dragBlocked) { _dragBlocked = false; return; }
    final w = MediaQuery.of(context).size.width;
    final v = d.primaryVelocity ?? 0;
    final flick = v.abs() > 450;
    final dx = _drag.value;
    final commit = dx.abs() > w * .18 || flick;
    if (!commit) { _settleTo(0, null, flick: flick); return; }
    // الاتجاه من الإشارة الأقوى: الخطفة السريعة بتحسم بالسرعة، مش بآخر مسافة صغيرة.
    // التطبيق RTL: التاب اللي بعده في الترتيب قاعد على الشمال، فالسحب لليمين هو اللي بيجيبه.
    // يعني: سحب لليمين = التاب اللي بعده، وسحب لليسار = اللي قبله.
    final rightward = flick ? v > 0 : dx > 0;
    final step = rightward ? 1 : -1;
    final n = _builtPages.length;
    final target = _safeTab + step;
    // مفيش لفّ دائري: عند آخر صفحة أو أول صفحة الحركة بترجع مكانها
    if (target < 0 || target >= n) { _settleTo(0, null, flick: flick); return; }
    // الصفحة بتكمل في نفس اتجاه الصباع، مش ترجع بالعكس
    _settleTo(rightward ? w : -w, target, flick: flick);
  }

  void _settleTo(double target, int? newTab, {bool flick = false}) {
    _animFrom = _drag.value;
    _animTo = target;
    _pendingTab = newTab;
    // خطفة سريعة = حركة أقصر، عشان ماتحسش إنها بتبطأ فجأة
    _swipeAnim.duration = Duration(milliseconds: flick ? 190 : 280);
    _swipeAnim.forward(from: 0);
  }

  bool get _admin => AccountStore.instance.adminVisible;

  List<Widget> get _pages => _admin
      ? [
          HomeDashboard(key: const ValueKey('home'), onGoStock: () => setState(() => tab = 1)),
          StockPage(key: const ValueKey('stock')),
          AdminPage(key: const ValueKey('admin')),
          AccountsHub(key: const ValueKey('accounts')),
          AnalyticsPage(key: const ValueKey('analytics')),
        ]
      : [
          HomeDashboard(key: const ValueKey('home'), onGoStock: () => setState(() => tab = 1)),
          StockPage(key: const ValueKey('stock')),
          AccountsHub(key: const ValueKey('accounts')),
          AnalyticsPage(key: const ValueKey('analytics')),
        ];

  int get _safeTab => tab < 0 ? 0 : (tab >= _pages.length ? _pages.length - 1 : tab);

  List<NavigationDestination> get _destinations => _admin
      ? const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'المخزون'),
          NavigationDestination(icon: Icon(Icons.admin_panel_settings_outlined), selectedIcon: Icon(Icons.admin_panel_settings), label: 'مدير الحسابات'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'الحسابات'),
          NavigationDestination(icon: Icon(Icons.query_stats), selectedIcon: Icon(Icons.query_stats), label: 'التحليلات'),
        ]
      : const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'المخزون'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'الحسابات'),
          NavigationDestination(icon: Icon(Icons.query_stats), selectedIcon: Icon(Icons.query_stats), label: 'التحليلات'),
        ];

  Timer? _netTimer;

  /// الثيم/الوضع اتغيّر: الصفحة الأم بتتبني تاني، فالصفحات بتاخد ألوان الوضع الجديد فورًا
  /// من غير ما تستنى أي لمسة.
  void _onThemeMode() { if (mounted) setState(() {}); }

  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appThemeMode.addListener(_onThemeMode);
    LocalAlerts.instance.revision.addListener(_refreshLocalUnread);
    _refreshLocalUnread();
    _loadName();
    _loadNotifications();
    _loadGate();
    // النت بيرجع في أي وقت: بنأعد المحاولة من غير ما نقفل التطبيق
    _netTimer = Timer.periodic(const Duration(seconds: 25), (_) => _retryCloud());
    // فحص التحديث في الخلفية بعد أول رسم: ما بيوقفش فتح التطبيق ولا بيستنى الشبكة
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  AppReleaseInfo? _update;

  // ---- بوابة الفترة التجريبية ----
  TrialState _trial = const TrialState();
  bool _gateReady = false;

  Future<void> _loadGate() async {
    try {
      if (AccountStore.instance.adminVisible) {
        if (mounted) setState(() { _trial = const TrialState(); _gateReady = true; });
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final acct = await DeltaSync.instance.savedAccount(prefs);
      final at = prefs.getInt(accountScopedKey('delta_account_at')) ?? 0;
      final st = computeTrialState(acct, at);
      if (mounted) setState(() { _trial = st; _gateReady = true; });
    } catch (e) {
      logIt('MartIQ gate: $e');
      if (mounted) setState(() => _gateReady = true);
    }
  }

  Future<void> _retryGate() async {
    await SyncService.syncNow();
    await _loadGate();
  }

  Future<void> _checkForUpdate() async {
    final rel = await AppUpdater.instance.check();
    if (!mounted || rel == null) return;
    setState(() => _update = rel);
    await showUpdateDialog(context, rel, onSkip: () {
      if (mounted) setState(() => _update = null);
    });
  }

  @override void dispose() {
    _netTimer?.cancel();
    appThemeMode.removeListener(_onThemeMode);
    _swipeAnim.dispose();
    _drag.dispose();
    _peekScroll.dispose();
    LocalAlerts.instance.revision.removeListener(_refreshLocalUnread);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refreshLocalUnread() async {
    final n = await LocalAlerts.instance.unreadCount();
    if (mounted && n != localUnread) setState(() => localUnread = n);
  }

  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) { _retryCloud(force: true); SyncService.resumeRealtime(); }
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.detached || state == AppLifecycleState.hidden) {
      SyncService.stopPullTick();
      AccountStore.instance.persistInviteClock();
    }
  }

  Future<void> _retryCloud({bool force = false}) async {
    if (!cloudReady) {
      final ok = await ensureCloud(sync: false);
      if (!ok || !mounted) return;
      setState(() {});
      await _loadNotifications();
      // النت رجع: مزامنة أوتوماتيك على طول
      AccountStore.instance.bumpRevision();
      await SyncService.syncNow();
      if (mounted) setState(() {});
      return;
    }
    if (force) {
      await AccountStore.instance.refreshProfile();
      if (!mounted) return;
      setState(() {});
      // الرجوع من الخلفية: فاصل ٦٠ ثانية عشان مانضربش السيرفر مع كل فتحة
      final last = SyncService.lastSuccessAt;
      if (last != null && DateTime.now().difference(last) < const Duration(seconds: 60)) return;
      SyncService.syncNow();
    }
  }

  Future<void> _loadNotifications() async {
    // العداد من الكاش: بيفضل صح حتى بدون نت
    Future<void> fromCache() async {
      final cached = await NotifCache.all(limit: 1);
      final newest = cached.isEmpty ? '' : '${cached.first['created_at']}';
      _newestNotifAt = newest;
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getString(accountScopedKey('notif_seen_at')) ?? '';
      if (mounted) setState(() => hasUnread = newest.isNotEmpty && newest.compareTo(seen) > 0);
    }
    try {
      await fromCache();
    } catch (e) {
      logIt('MartIQ notifications badge: $e');
    }
    if (!cloudReady) return;
    try {
      await NotifCache.sync();
      await fromCache();
    } catch (e) {
      logIt('MartIQ notifications badge: $e');
    }
  }

  String _newestNotifAt = '';

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage()));
    // علامة القراءة بتتكتب هنا كمان، بالمفتاح الصح للحساب، عشان النقطة متفضلش ترجع
    try {
      if (_newestNotifAt.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(accountScopedKey('notif_seen_at'), _newestNotifAt);
      }
    } catch (e) {
      logIt('MartIQ notif seen: $e');
    }
    if (mounted) setState(() => hasUnread = false);
    await _loadNotifications();
  }

  void _openAccounts() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPage()));
  }

  Future<void> _showSyncError([String? message]) async {
    final detail = SyncService.lastErrorDetail;
    // مفيش رسالة من غير سبب: بنعرض السبب اللي رجع من الخادم، ونسمح بنسخه.
    final body = (message != null && message.trim().isNotEmpty)
        ? message.trim()
        : (detail.isNotEmpty ? syncErrorText(detail) : 'لم يسجل التطبيق تفاصيل هذا الخطأ');
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.7),
      title: const Text('لم تتم المزامنة'),
      content: SingleChildScrollView(child: Text(body, style: const TextStyle(fontSize: 13.5, height: 1.7))),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: '${body}\n---\n$detail'));
            if (ctx.mounted) Navigator.pop(ctx);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  duration: const Duration(seconds: 2), content: Text('تم نسخ تفاصيل الخطأ')));
            }
          },
          child: const Text('انسخ التفاصيل'),
        ),
        TextButton(
          onPressed: () async {
            await SyncService.clearError();
            if (ctx.mounted) Navigator.pop(ctx);
            if (mounted) setState(() {});
          },
          child: const Text('إغلاق'),
        ),
        FilledButton(onPressed: () async { Navigator.pop(ctx); final err = await SyncService.syncNow(); if (mounted) setState(() {}); if (err != null && mounted) _showSyncError(err); }, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand), child: const Text('إعادة المحاولة')),
      ],
    ));
  }

  /// تأكيد الخروج: «نعم» بس، ومفيش خانة كلمة مرور. الإلغاء أو الضغط برة = مفيش خروج.
  Future<bool> _confirmSignOut() => confirmSignOutDialog(context);

  Future<void> _openDeleteAccount() async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('هل أنت متأكد؟'),
      content: Text('سيتم حذف الحساب وكل بياناته بشكل نهائي، ولن يمكن استرجاعها مرة أخرى.', style: TextStyle(height: 1.6)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger), child: const Text('متأكد'))],
    ));
    if (ok != true || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const DeleteAccountPage()));
  }

  int _versionTaps = 0;

  /// «حول التطبيق» صفحة كاملة — أقسام واضحة، لوجو، والإصدار في مكانه.
  void _showAbout() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(onVersionTap: () {
      _versionTaps++;
      if (_versionTaps < 7) return;
      _versionTaps = 0;
      Navigator.push(context, MaterialPageRoute(builder: (_) => SetupPage()));
    })));
  }

  Future<void> _loadName() async {
    final prefs = await SharedPreferences.getInstance();
    SyncService.lastSyncLabel = prefs.getString(accountScopedKey('last_sync_label')) ?? '';
    // مفيش استرجاع لرسالة خطأ قديمة: الخطأ بيعيش في الجلسة اللي حصل فيها بس
    SyncService.lastErrorDetail = '';
    shopNameInBar.value = prefs.getBool(accountScopedKey('show_shop_name')) ?? false;
    if (mounted) setState(() { shopName = prefs.getString(accountScopedKey('shop_name')) ?? 'MartIQ'; shopNameValue.value = shopName; });
    if (AccountStore.instance.signedIn) {
      await AccountStore.instance.refreshProfile();
      if (!mounted) return;
      setState(() {
        if (AccountStore.instance.isAdmin && !_tabReady) { _tabReady = true; tab = 2; }
      });
      SyncService.syncNow();
    }
  }
  Future<void> _contactWhatsapp() async {
    const number = '201116559534';
    final text = Uri.encodeComponent('السلام عليكم، أنا صاحب محل «$shopName» وأستخدم تطبيق مساعد السوق MartIQ وأحتاج إلى مساعدة.');
    final appUrl = Uri.parse('whatsapp://send?phone=$number&text=$text');
    final webUrl = Uri.parse('https://wa.me/$number?text=$text');
    try {
      if (await canLaunchUrl(appUrl)) {
        if (await launchUrl(appUrl, mode: LaunchMode.externalApplication)) return;
      }
      if (await launchUrl(webUrl, mode: LaunchMode.externalApplication)) return;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تعذر فتح واتساب. تأكد من تثبيته على الهاتف')));
    } catch (e) {
      logIt('MartIQ contact: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تعذر فتح واتساب. تأكد من تثبيته على الهاتف')));
    }
  }

  void _setThemeMode(ThemeMode value) {
    appThemeMode.value = value; // الشكل بيتغير على طول، والحفظ بيحصل في الخلفية
    _saveThemeMode(value);
  }

  Future<void> _saveThemeMode(ThemeMode value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('theme_mode'), themeModeValue(value));
    } catch (e) {
      logIt('MartIQ theme mode: $e');
    }
  }

  Widget _darkModeTile() => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (_, m, __) {
      final platformDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
      final isDark = m == ThemeMode.dark || (m == ThemeMode.system && platformDark);
      return ListTile(
        leading: Icon(isDark ? Icons.dark_mode : Icons.light_mode, color: sage),
        title: const Text('الوضع الداكن'),
        trailing: Switch(value: isDark, onChanged: (v) => _setThemeMode(v ? ThemeMode.dark : ThemeMode.light)),
        onTap: () => _setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
      );
    },
  );

  Future<void> _editShop() async {
    final c = TextEditingController(text: shopName == 'MartIQ' ? '' : shopName);
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), title: const Text('اسم المحل'), content: TextField(controller: c, decoration: const InputDecoration(hintText: 'اكتب اسم المحل')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('حفظ'))]));
    if (value != null && value.isNotEmpty) { await AccountStore.instance.updateShopName(value); final prefs = await SharedPreferences.getInstance(); await prefs.setString(accountScopedKey('shop_name'), value); if (mounted) setState(() => shopName = value); }
  }
  Future<void> _backup() async {
    if (!mounted) return;
    // الصلاحية منتهية: مفيش نسخة احتياطية تخرج من الجهاز
    if (AccountStore.instance.inviteBlocked) {
      _msg('فعّل حسابك لمتابعة النسخة الاحتياطية');
      return;
    }
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6),
      title: const Text('نسخة احتياطية'),
      content: const Text('هذا الملف غير محمي بكلمة مرور، وأي شخص يصل إليه يمكنه قراءة كل بيانات المحل. احفظه في مكان آمن، وامسحه بعد الانتهاء منه.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('اعمل النسخة')),
      ],
    ));
    if (ok != true) return;
    File? made;
    try {
      final data = await ShopDb.instance.makeBackup(shopName: shopName);
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'MartIQ_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json'));
      made = file;
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
      await Share.shareXFiles([XFile(file.path)], text: 'نسخة احتياطية من بيانات MartIQ');
    } catch (e) {
      logIt('MartIQ backup: $e');
      _msg('تعذر إنشاء النسخة الاحتياطية، حاول مرة أخرى');
    } finally {
      // بنمسح الملف المؤقت بعد ما شاشة المشاركة تقفل
      try { if (made != null && await made.exists()) await made.delete(); } catch (_) {}
    }
  }
  Future<void> _restore() async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), title: const Text('استعادة نسخة احتياطية'), content: const Text('تنبيه: استعادة النسخة ستستبدل بيانات التطبيق الحالية بالبيانات الموجودة في الملف.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('متابعة'))]));
    if (confirm != true) return;
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
      if (picked == null || picked.files.isEmpty) return;
      final f = picked.files.single;
      if (f.size > kBackupMaxBytes) { _msg('الملف أكبر من الحد المسموح (٢٥ ميجابايت). اختر نسخة أصغر.'); return; }
      final content = f.bytes != null ? utf8.decode(f.bytes!) : await File(f.path!).readAsString();
      Object? decoded;
      try {
        decoded = jsonDecode(content);
      } catch (_) {
        _msg('الملف ليس JSON صالح، تأكد من أنه ملف نسخة احتياطية من MartIQ.');
        return;
      }
      final problem = backupFileError(content.length, decoded);
      if (problem != null) { _msg(problem); return; }
      final restored = <String, dynamic>{};
      for (final entry in (decoded as Map).entries) {
        restored[entry.key as String] = entry.value;
      }
      // مؤشر تقدّم حقيقي: قراءة الملف → التحقق → حفظ كل جدول
      final progress = ValueNotifier<double>(0.05);
      final status = ValueNotifier<String>('قراءة الملف');
      var closed = false;
      unawaited(showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: card,
          title: const Text('استعادة نسخة احتياطية', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          content: ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 92, height: 92, child: Stack(alignment: Alignment.center, children: [
                SizedBox(width: 92, height: 92, child: CircularProgressIndicator(value: v <= 0 ? null : v, strokeWidth: 7, backgroundColor: softFill, color: sage)),
                Text('${(v * 100).round()}%', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
              ])),
              const SizedBox(height: 12),
              ValueListenableBuilder<String>(valueListenable: status, builder: (_, s, __) => Text(s, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted))),
            ]),
          ),
          actions: [TextButton(onPressed: () { closed = true; Navigator.pop(ctx); }, child: const Text('إغلاق'))],
        ),
      ));
      progress.value = 0.1;
      status.value = 'التحقق من الملف';
      // المزامنة بتوقف أثناء الاستعادة عشان مايحصلش رفع في نص الكتابة
      SyncService.paused = true;
      await SyncService.waitIdle();
      final counts = await ShopDb.instance.restoreBackup(restored, onProgress: (v) {
        progress.value = v;
        status.value = v >= 0.82 ? 'ترتيب أرقام العمليات' : 'حفظ الجداول';
      });
      SyncService.paused = false;
      progress.value = 1;
      status.value = 'تمت الاستعادة';
      final restoredName = restored['shopName'];
      if (restoredName is String && restoredName.trim().isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(accountScopedKey('shop_name'), restoredName.trim());
        shopName = restoredName.trim();
      }
      final parts = <String>[];
      void add(String key, String label) { final n = counts[key]; if (n != null) parts.add('$label ${money.format(n.toDouble())}'); }
      add('products', 'صنف');
      add('stock_moves', 'حركة مخزون');
      add('sales', 'بيعة');
      add('expenses', 'مصروف');
      add('returns', 'مرتجع');
      add('customers', 'عميل');
      add('suppliers', 'مورد');
      add('source_products', 'كود في كتالوج الأصناف');
      add('notes', 'ملاحظة');
      // كل الشاشات (الرئيسية وجداولها) تعيد القراءة فورًا من غير إعادة تشغيل
      bumpDataRevision();
      refreshTick.value++;
      AccountStore.instance.bumpRevision();
      if (!closed && mounted) { await Future<void>.delayed(const Duration(milliseconds: 700)); if (mounted) Navigator.of(context, rootNavigator: true).pop(); }
      if (mounted) { setState(() {}); _msg(parts.isEmpty ? 'تمت استعادة البيانات بنجاح' : 'تمت الاستعادة: ${parts.join(' · ')}'); }
      // عقد المخزون §10: أول مزامنة بعد الاسترجاع بتعمل سحب كامل قبل أي رفع.
      // لازم نفكّ الإيقاف قبل النداء، وإلا syncNow بترجع فورًا من غير ما ترفع حاجة.
      SyncService.paused = false;
      if (cloudReady) await SyncService.syncNow();
    } catch (e) {
      logIt('MartIQ restore: $e');
      if (mounted) {
        await showDialog<void>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, title: const Text('لم تكتمل الاستعادة'), content: Text(friendlyError(e), style: const TextStyle(fontSize: 13.5, height: 1.7)), actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('تمام'))]));
      }
    } finally {
      // المزامنة ترجع تشتغل في كل الحالات، حتى لو الاستعادة فشلت
      SyncService.paused = false;
    }
  }
  void _msg(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(s))); }

  /// تحديث يدوي: لفة قصيرة على الزرار، وكل صفحة بتعيد تحميل بياناتها المحلية.
  bool _refreshing = false;
  Future<void> _refreshNow() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    refreshTick.value++;
    await Future.delayed(const Duration(milliseconds: 550));
    if (mounted) setState(() => _refreshing = false);
  }

  /// كارت في البار الجانبي: نفس لغة صفحة «حول التطبيق» — أيقونة على اليمين والنص محاذي لليمين.
  Widget _sideCard(IconData icon, String title, VoidCallback? onTap, {String? subtitle, Color? tint, Widget? trailing, bool highlight = false}) {
    final col = tint ?? navy;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: highlight ? softFill : card,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: highlight ? brandFill : line)),
            child: Row(children: [
              Container(
                width: 30, height: 30,
                decoration: BoxDecoration(color: highlight ? brandFill : softFill, borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 18, color: highlight ? onBrand : col),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(title, textAlign: TextAlign.right, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: col)),
                if (subtitle != null && subtitle.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle, textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: muted))),
              ])),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _darkModeCard() => ValueListenableBuilder<ThemeMode>(
    valueListenable: appThemeMode,
    builder: (_, m, __) {
      final platformDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
      final isDark = m == ThemeMode.dark || (m == ThemeMode.system && platformDark);
      return _sideCard(
        isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
        'الوضع الداكن',
        () => _setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
        trailing: Switch(value: isDark, onChanged: (v) => _setThemeMode(v ? ThemeMode.dark : ThemeMode.light)),
      );
    },
  );

  /// البار الجانبي: عرض جزئي والصفحة باينة وراه.
  Widget _sidebar(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Drawer(
      width: w * 0.78,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: Radius.circular(20))),
      child: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 6), child: Column(children: [
          Image.asset('assets/app_logo.png', width: 74, height: 74),
          const SizedBox(height: 10),
          brandWordmark(size: 21),
          const SizedBox(height: 4),
          Text(shopName, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: muted)),
        ])),
        const SizedBox(height: 10),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 2, 14, 8), children: [
          _sideCard(Icons.menu_book_outlined, 'دليل الاستخدام', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const UsageGuidePage())); }, subtitle: 'شرح كل شاشة وميزة خطوة بخطوة', highlight: true),
          if (_update != null)
            _sideCard(Icons.system_update_alt_rounded, 'تحديث متاح', () { Navigator.pop(context); showUpdateDialog(context, _update!, onSkip: () { if (mounted) setState(() => _update = null); }); }, subtitle: 'الإصدار ${_update!.versionName}', highlight: true),
          _sideCard(Icons.settings_outlined, 'الإعدادات', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsPage(onBackup: _backup, onRestore: _restore, onSignOut: () async { await AccountStore.instance.signOut(); }, onDeleteAccount: _openDeleteAccount))); }),
          _sideCard(Icons.sticky_note_2_outlined, 'نظّم معاملاتك', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const NotesListPage())); }, subtitle: 'سجّل معاملاتك ونظّمها في مكان واحد'),
          _darkModeCard(),
          _sideCard(Icons.chat_bubble_outline, 'تواصل معنا', () { Navigator.pop(context); _contactWhatsapp(); }, subtitle: 'تواصل معنا على واتساب', tint: const Color(0xFF25D366)),
          if (AccountStore.instance.adminVisible)
            _sideCard(Icons.admin_panel_settings_outlined, 'مدير الحسابات', () { Navigator.pop(context); _openAccounts(); }, subtitle: 'كل المحلات المسجلة'),
          _sideCard(Icons.error_outline_rounded, 'السطور المرفوضة', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const RejectedRowsPage())); }, subtitle: 'سطور الخادم رفضها', tint: warnInk),
          ValueListenableBuilder<SyncProgress>(
            valueListenable: DeltaSync.instance.progress,
            builder: (_, sp, __) {
              final busy = sp.running;
              final failed = sp.phase == 'failed';
              final subtitle = busy
                  ? sp.label
                  : sp.phase == 'done'
                      ? sp.label
                      : failed
                          ? 'توقف عند ${sp.percent}% — ${(sp.error ?? 'تعذرت المزامنة').split('\n').first}'
                          : (SyncService.lastSyncLabel.isEmpty ? 'آخر مزامنة: -' : 'آخر مزامنة: ${SyncService.lastSyncLabel}');
              return _sideCard(
                Icons.sync,
                busy ? 'جارٍ المزامنة' : 'مزامنة الآن',
                () async {
                  Navigator.pop(context);
                  final err = await SyncService.syncNow();
                  if (!mounted) return;
                  setState(() {});
                  if (err != null) _showSyncError(err);
                },
                subtitle: subtitle,
                tint: failed ? danger : null,
                trailing: busy
                    ? SizedBox(
                        width: 40, height: 40,
                        child: Stack(alignment: Alignment.center, children: [
                          CircularProgressIndicator(value: sp.total > 0 ? sp.ratio : null, strokeWidth: 3, backgroundColor: line, color: brandFill),
                          Text(sp.total > 0 ? '${sp.percent}%' : '', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: navy)),
                        ]),
                      )
                    : sp.phase == 'done'
                        ? Icon(Icons.check_circle_rounded, size: 26, color: sage)
                        : failed
                            ? Icon(Icons.error_outline_rounded, size: 26, color: danger)
                            : null,
              );
            },
          ),
          if (SyncService.lastErrorDetail.isNotEmpty)
            _sideCard(
              Icons.error_outline,
              'آخر خطأ في المزامنة',
              () { Navigator.pop(context); _showSyncError(); },
              tint: danger,
              trailing: IconButton(
                tooltip: 'إخفاء',
                icon: Icon(Icons.close_rounded, size: 18, color: danger),
                onPressed: () async {
                  await SyncService.clearError();
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
          _sideCard(Icons.info_outline, 'حول التطبيق', () { Navigator.pop(context); _showAbout(); }, subtitle: appVersion),
          _sideCard(Icons.logout, 'تسجيل الخروج', () async { Navigator.pop(context); if (await _confirmSignOut()) { await widget.onSignOut?.call(); } }),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: Text('MartIQ • يعمل بدون إنترنت', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: muted))),
      ])),
    );
  }

  @override Widget build(BuildContext context) {
    // بوابة «انتهت الفترة التجريبية» اتشالت: البوابة الوحيدة هي شاشة كود التفعيل.
    // الصلاحية بتيجي من الكود (٣٠ يوم تُضاف لـ trial_ends_at على السيرفر).
    return _buildHome(context);
  }

  Widget _buildHome(BuildContext context) => PopScope(
    // الرجوع: الحاسبة الأول، وبعدها أي تاب مش الرئيسية بيرجع للرئيسية،
    // ومن الرئيسية بيقفل التطبيق. الصفحات المفتوحة فوق بتتقفل لوحدها قبل كل ده.
    canPop: !_calcOpen && _safeTab == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      if (_calcOpen) { setState(() => _calcOpen = false); return; }
      if (_safeTab != 0) { setState(() => tab = 0); _drag.value = 0; return; }
    },
    child: Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    drawerScrimColor: Colors.black.withValues(alpha: .22),
    onDrawerChanged: (open) { if (open != _drawerOpen) setState(() => _drawerOpen = open); },
    floatingActionButton: ValueListenableBuilder<bool>(
      valueListenable: calcVisible,
      // «مدير الحسابات» مالوش زرار حاسبة خالص، في أي حالة
      builder: (_, calcUp, __) => (_drawerOpen || calcUp || (_admin && _safeTab == 2)) ? const SizedBox.shrink() : ValueListenableBuilder<double>(
        valueListenable: bottomBarInset,
        builder: (_, barH, __) => Padding(
        // فوق الناف بار بمسافة مريحة، وفوق شريط بحث المخزون بالظبط لما نكون في تاب المخزون
        // المخزون: الزرار بيعدّي شريط البحث كله وبيقف فوقه بمسافة عادية، ومش بيغطيه أبدًا.
        // باقي الشاشات: زي ما كانت، الزرار فوق الكروت
        padding: EdgeInsets.only(bottom: tab == 1 ? barH + 20 : 20),
        child: calcFabButton(() => setState(() => _calcOpen = true)),
      ),
      ),
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    appBar: AppBar(centerTitle: true, title: ValueListenableBuilder<bool>(
      valueListenable: shopNameInBar,
      builder: (_, showShop, __) => showShop
          ? ValueListenableBuilder<String>(valueListenable: shopNameValue, builder: (_, name, __) => Text(name, style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: .3, fontSize: 20)))
          : brandWordmark(size: 20, weight: FontWeight.w800),
    ),
      leading: Builder(builder: (ctx) => IconButton(icon: Icon(Icons.menu_rounded), onPressed: () => Scaffold.of(ctx).openDrawer())), actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: _refreshing ? null : _refreshNow,
          icon: _refreshing
            ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: navy))
            : Icon(Icons.refresh_rounded, color: navy),
        ),
        IconButton(tooltip: 'الإشعارات', onPressed: _openNotifications, icon: Stack(clipBehavior: Clip.none, children: [
          Icon(Icons.notifications_none_rounded, color: navy),
          if (hasUnread || localUnread > 0) Positioned(right: -1, top: -1, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: danger, shape: BoxShape.circle))),
        ])),
        SizedBox(width: 4),
      ]),
    drawer: _sidebar(context),
    body: Stack(children: [ Column(children: [
      if (AccountStore.instance.isFrozen || AccountStore.instance.isDeleted) Container(width: double.infinity, padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10), color: dangerSoft, child: Row(children: [Icon(AccountStore.instance.isDeleted ? Icons.block : Icons.pause_circle_outline, color: danger, size: 18), SizedBox(width: 8), Expanded(child: Text(AccountStore.instance.isDeleted ? 'تم حذف هذا الحساب. لن تتمكن من إضافة أو تعديل أي شيء.' : 'تم إيقاف حسابك مؤقت. لن تتمكن من الإضافة أو التعديل حتى يعود الحساب.', style: TextStyle(color: navy, fontSize: 12.5, fontWeight: FontWeight.w700)))])),
      // مساحة تحت كل الصفحات بارتفاع زرار الحاسبة، فالزرار يقف في شريط فاضي
      // وميغطيش أي كارت أو صف أو شيبس (المخزون عنده شريط بحث بيتحسب لوحده)
      // التابات بتتسحب بالصباع: الصفحة الحالية بتتحرك، واللي جنبها بتدخل معاها،
      // والسحب اللي جوه جدول بيتزح على الجدول مش على الصفحة (الجدول بيكسب اللمسة).
      Expanded(child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragDown: _swipeDown,
        onHorizontalDragStart: _swipeStart,
        onHorizontalDragUpdate: _swipeUpdate,
        onHorizontalDragEnd: _swipeEnd,
        child: ClipRect(child: LayoutBuilder(builder: (ctx, cons) {
          final w = cons.maxWidth;
          // الصفحات بتتبني مرة واحدة كـchild ثابت، والحركة لوحدها اللي بتعيد الرسم
          return ValueListenableBuilder<double>(
            valueListenable: _drag,
            child: IndexedStack(index: _safeTab, children: _builtPages),
            builder: (_, dx, child) {
              final peek = _peekPage;
              return Stack(children: [
                Transform.translate(offset: Offset(dx, 0), child: child),
                if (dx != 0 && peek != null)
                  Positioned.fill(child: Transform.translate(
                    offset: Offset(dx + (dx > 0 ? -w : w), 0),
                    child: PrimaryScrollController(
                      controller: _peekScroll,
                      child: KeyedSubtree(key: const ValueKey('swipe-peek'), child: peek),
                    ),
                  )),
              ]);
            },
          );
        })),
      )),
    ],
    ),
      Positioned.fill(child: CalcOverlay(open: _calcOpen, onClose: () => setState(() => _calcOpen = false))),
    ]),
    bottomNavigationBar: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.0, child: NavigationBar(selectedIndex: _safeTab, onDestinationSelected: (v) { setState(() => tab = v); _drag.value = 0; }, destinations: _destinations)))));
}

/// جدول أعرض من الشاشة: شريط تمرير ظاهر على طول عشان المستخدم يعرف إن فيه
/// أعمدة تانية على الجنب (حالة الدفع على سبيل المثال).
class _HScroll extends StatefulWidget {
  final Widget child;
  const _HScroll({required this.child});
  @override State<_HScroll> createState() => _HScrollState();
}

class _HScrollState extends State<_HScroll> {
  final _c = ScrollController();
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Stack(children: [
    // الشريط تحت الجدول
    Scrollbar(
    controller: _c,
    thumbVisibility: true,
    // شريط سميك وواضح: المستخدم لازم يشوف إن الجدول بيتزح على الجنب
    thickness: 8,
    radius: const Radius.circular(4),
    interactive: true,
    scrollbarOrientation: ScrollbarOrientation.bottom,
      child: SingleChildScrollView(controller: _c, scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(bottom: 14), child: widget.child),
    ),
    // تلاشي على الجنب اللي فيه باقي الجدول: علامة مش ممكن تتفوت
    Positioned(left: 0, top: 0, bottom: 14, width: 16, child: IgnorePointer(child: DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [card, card.withValues(alpha: 0)])),
    ))),
  ]);
}

/// شاشة «الإدارة»: المصروفات، حسابات العملاء، حسابات الموردين
class ManagementPage extends StatefulWidget {
  /// جوه «الرئيسية»: من غير سكرول ولا RefreshIndicator خاص، الصفحة الأم بتسكرول.
  final bool embedded;
  /// صفحة واحدة بس: 'expenses' أو 'customers' أو 'suppliers' أو 'ret_purchase' أو 'ret_sale'.
  final Set<String>? only;
  /// تابا «الحسابات» و«المرتجعات»: الكارت بياخد هامش الليستة نفسه (12) زي باقي التابات،
  /// من غير هامش زيادة على الجنب. أي شاشة تانية بتفضل على الهامش القديم بالحرف.
  final bool edgeToEdge;
  const ManagementPage({super.key, this.embedded = false, this.only, this.edgeToEdge = false});
  @override State<ManagementPage> createState() => _ManagementPageState();
}

class _ManagementPageState extends State<ManagementPage> {
  bool _shows(String tag) => widget.only == null || widget.only!.contains(tag);
  final expenseName = TextEditingController();
  final expenseAmount = TextEditingController();
  final expenseDate = TextEditingController();
  final customerName = TextEditingController();
  final customerAmount = TextEditingController();
  final customerDate = TextEditingController();
  final supplierName = TextEditingController();
  final supplierAmount = TextEditingController();
  final supplierDate = TextEditingController();

  List<Map<String, Object?>> expenses = [];
  List<Map<String, Object?>> customers = [];
  List<Map<String, Object?>> suppliers = [];
  List<Map<String, Object?>> returns = [];
  // عرض القوايم الطويلة (٥ في الأول، وبعدين ١٠ كل مرة)
  int expenseShown = kPageFirst, customerShown = kPageFirst, supplierShown = kPageFirst;
  // مرساة لكل جدول: عشان الصفحة ما تنطش لفوق لما الصفوف تقل
  final _expensesKey = GlobalKey(), _customersKey = GlobalKey(), _suppliersKey = GlobalKey();
  final _retPurchaseKey = GlobalKey(), _retSaleKey = GlobalKey();
  int retPurchaseShown = kPageFirst, retSaleShown = kPageFirst;
  final retCode = TextEditingController(), retQty = TextEditingController(), retReason = TextEditingController(), retDate = TextEditingController();
  /// اسم المورد في مرتجع المشتريات: خانة نص حر (مفيش قايمة ولا اقتراحات).
  final retSupplierName = TextEditingController();
  /// المورد اللي بيتخصم من رصيده وقت مرتجع المشتريات (اختياري).
  final sretCode = TextEditingController(), sretQty = TextEditingController(), sretPrice = TextEditingController(), sretReason = TextEditingController(), sretDate = TextEditingController();
  bool loading = true;

  @override void initState() {
    super.initState();
    dataRevision.addListener(_onData);
    refreshTick.addListener(_onData);
    AccountStore.instance.revision.addListener(_onData);
    _load();
  }

  /// أي تغيير في البيانات (مزامنة، استيراد نسخة، حذف كل البيانات) يعيد تحميل الجداول فورًا.
  void _onData() { if (mounted) _load(); }

  @override void dispose() {
    dataRevision.removeListener(_onData);
    refreshTick.removeListener(_onData);
    AccountStore.instance.revision.removeListener(_onData);
    expenseName.dispose(); expenseAmount.dispose(); expenseDate.dispose();
    customerName.dispose(); customerAmount.dispose(); customerDate.dispose();
    supplierName.dispose(); supplierAmount.dispose(); supplierDate.dispose();
    retCode.dispose(); retQty.dispose(); retReason.dispose(); retDate.dispose(); retSupplierName.dispose();
    sretCode.dispose(); sretQty.dispose(); sretPrice.dispose(); sretReason.dispose(); sretDate.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final e = await ShopDb.instance.allExpenses();
      final c = await ShopDb.instance.parties('customers');
      final sp = await ShopDb.instance.parties('suppliers');
      final rt = await ShopDb.instance.returnsList(limit: 60);
      if (mounted) setState(() { expenses = e; customers = c; suppliers = sp; returns = rt; loading = false; });
    } catch (err) {
      logIt('MartIQ management load: $err');
      if (mounted) setState(() => loading = false);
    }
  }

  void _msg(String t) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(t))); }

  String? _normalizeDate(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    final iso = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$').firstMatch(v);
    final dmy = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$').firstMatch(v);
    int? y, m, d;
    if (iso != null) { y = int.parse(iso.group(1)!); m = int.parse(iso.group(2)!); d = int.parse(iso.group(3)!); }
    if (dmy != null) { d = int.parse(dmy.group(1)!); m = int.parse(dmy.group(2)!); y = int.parse(dmy.group(3)!); }
    if (y == null || m == null || d == null) throw Exception('التاريخ غير مفهوم. اكتبه بهذا الشكل 2026-12-31');
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) throw Exception('التاريخ غير موجود في التقويم');
    return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  }

  /// تاريخ الصف: تاريخ الدفع لو المستخدم كتبه، وإلا وقت تسجيل الصف نفسه.
  String _rowDate(Map<String, Object?> r) {
    final due = '${r['due_date'] ?? ''}'.trim();
    return _dateLabel(due.isEmpty ? r['created_at'] : due);
  }

  String _dateLabel(Object? raw) {
    final v = '${raw ?? ''}'.trim();
    if (v.isEmpty) return '—';
    final dt = DateTime.tryParse(v);
    if (dt == null) return v;
    return DateFormat('yyyy/MM/dd').format(dt);
  }

  Future<void> _addExpense() async {
    try {
      final amount = double.tryParse(expenseAmount.text.trim());
      if (expenseName.text.trim().isEmpty) throw Exception('اكتب اسم المصروف');
      if (amount == null || amount <= 0) throw Exception('اكتب قيمة صحيحة للمصروف');
      await ShopDb.instance.addExpense(expenseName.text, amount, dueDate: _normalizeDate(expenseDate.text));
      expenseName.clear(); expenseAmount.clear(); expenseDate.clear();
      await _load();
      _msg('تم إضافة المصروف');
      SyncService.syncNow();
    } catch (e) { _msg(e.toString().replaceFirst('Exception: ', '')); }
  }

  Future<void> _addParty(String table, TextEditingController name, TextEditingController amount, TextEditingController date) async {
    try {
      final value = double.tryParse(amount.text.trim());
      if (name.text.trim().isEmpty) throw Exception('اكتب الاسم');
      if (value == null || value < 0) throw Exception('اكتب مبلغًا صحيحًا');
      await ShopDb.instance.addParty(table, name: name.text, amount: value, dueDate: _normalizeDate(date.text));
      name.clear(); amount.clear(); date.clear();
      await _load();
      _msg('تم الحفظ');
      SyncService.syncNow();
    } catch (e) { _msg(e.toString().replaceFirst('Exception: ', '')); }
  }

  /// حذف عميل أو مورد — بتأكيد قبل الحذف زي أي حذف في التطبيق.
  Future<void> _remove(String table, int id, String name) async {
    final label = name.trim();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: Text(table == 'customers' ? 'حذف عميل' : 'حذف مورد'),
      content: Text(label.isEmpty ? 'هل تريد الحذف؟' : 'هل تريد حذف «$label»؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('حذف')),
      ],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.deleteParty(table, id);
      await _load();
      SyncService.syncNow();
    } catch (e) {
      logIt('MartIQ delete: $e');
      _msg('تعذر حذف هذا السطر، حاول مرة أخرى');
    }
  }

  /// تأكيد قبل الحذف، وبعدين حذف ناعم للمرتجع (بيرجع الكمية) أو للمصروف.
  Future<void> _removeRow(String table, int id, String question) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: Text(table == 'returns' ? 'حذف مردود' : 'حذف مصروف'),
      content: Text(question),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('احذف')),
      ],
    ));
    if (ok != true) return;
    try {
      if (table == 'returns') {
        await ShopDb.instance.deleteReturn(id);
      } else if (table == 'expenses') {
        await ShopDb.instance.deleteExpense(id);
      }
      await _load();
      _msg(table == 'returns' ? 'تم حذف المردود وأُعيدت الكمية كما كانت' : 'حُذف المصروف');
      SyncService.syncNow();
    } catch (e) {
      logIt('MartIQ delete row $table: $e');
      _msg(friendlyError(e));
    }
  }

  /// نفس شكل خانة كارت البيع: خلفية فاتحة، حواف مدوّرة، أيقونة على اليمين.
  Widget _cardField(TextEditingController c, String hint, {IconData? icon, bool number = false, bool max4 = false, VoidCallback? onScan, ValueChanged<String>? onChanged}) => TextField(
    controller: c,
    onChanged: onChanged,
    keyboardType: max4 ? TextInputType.number : (number ? TextInputType.numberWithOptions(decimal: true) : TextInputType.text),
    inputFormatters: codeFieldFormatters(number: number, max4: max4),
    style: const TextStyle(fontSize: 13.5),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13, color: muted),
      filled: true,
      fillColor: fieldBg,
      isDense: true,
      prefixIcon: icon == null ? null : Icon(icon, size: 19, color: muted),
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      suffixIcon: onScan == null ? null : IconButton(
        tooltip: 'مسح باركود',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        icon: Icon(Icons.qr_code_scanner, size: 17, color: sage),
        onPressed: onScan,
      ),
      suffixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: sage, width: 1.2)),
    ),
  );

  Widget _field(TextEditingController c, String hint, {bool number = false, bool max4 = false}) => Expanded(
    child: TextField(
      controller: c,
      keyboardType: max4 ? TextInputType.number : (number ? TextInputType.numberWithOptions(decimal: true) : TextInputType.text),
      inputFormatters: codeFieldFormatters(number: number, max4: max4),
      style: TextStyle(fontSize: 13),
      decoration: InputDecoration(hintText: hint, hintStyle: TextStyle(fontSize: 11.5), filled: true, fillColor: fieldBg, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: const Color(0xFFE3E9E6)))),
    ),
  );

  Widget _header(String title, String subtitle, IconData icon, Color color, String total) => Container(
    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    child: Row(children: [
      Container(width: 38, height: 38, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: Colors.white, size: 21)),
      SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 15)),
        SizedBox(height: 2),
        Text(subtitle, style: TextStyle(color: muted, fontSize: 11)),
      ])),
      Container(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)), child: Text(total, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5))),
    ]),
  );

  // Wrap مش Row: لو الشاشة ضيقة أو خط الموبايل مكبر الأزرار بتنزل سطر تاني
  // بدل ما تخرج بره الشاشة.
  /// أزرار التاريخ السريعة. المرتجعات بترجع للفترة اللي فاتت (المرتجع مبيبقاش في المستقبل)،
  /// والمصاريف والاستحقاقات بتفضل زي ما هي (المستقبل فيها مشروع).
  Widget _dateChips(TextEditingController c, {bool past = false, VoidCallback? onAdd, Color? addColor}) {
    final items = <MapEntry<String, VoidCallback>>[
      MapEntry('اليوم', () => setState(() => c.text = DateFormat('yyyy-MM-dd').format(DateTime.now()))),
      if (past) ...[
        MapEntry('قبل أسبوع', () => setState(() => c.text = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 7))))),
        MapEntry('قبل شهر', () => setState(() => c.text = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 30))))),
      ] else ...[
        MapEntry('بعد أسبوع', () => setState(() => c.text = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 7))))),
        MapEntry('بعد شهر', () => setState(() => c.text = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 30))))),
      ],
      MapEntry('مسح', () => setState(() => c.clear())),
    ];
    final wide = onAdd != null;
    final chips = [for (final it in items) _chip(it.key, it.value)];
    // بدون زر إضافة: صف شرائح عادي بيلتف
    if (!wide) {
      return Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 6, runSpacing: 6, children: chips));
    }
    final add = FilledButton(
      onPressed: onAdd,
      style: FilledButton.styleFrom(backgroundColor: addColor ?? const Color(0xFF547C91), foregroundColor: onBrand, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), minimumSize: const Size(0, 34), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      child: const Text('إضافة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
    );
    // مع زر إضافة: كل شريحة بعرضها الطبيعي، والصف بيلف سطر تاني لو مفيش مساحة —
    // عمر أي شريحة ما تتقص من الطرف.
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [...chips, add]),
    );
  }

  Widget _chip(String label, VoidCallback onTap, {bool expand = false}) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: expand ? 4 : 10, vertical: expand ? 9 : 6),
      alignment: expand ? Alignment.center : null,
      decoration: BoxDecoration(color: fieldBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.transparent)),
      // النص بيتصغّر لوحده بدل ما يتقص
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, textAlign: TextAlign.center, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 11.5, color: navy))),
    ),
  );

  /// خانة الاسم: الاسم وتحته التاريخ بسطر صغير — عشان عمود التاريخ ياخد مساحته
  /// من غير ما يبقى عمود لوحده.
  /// بيغير عدد الصفوف وبعدين بيرجع مكان الجدول زي ما كان بالظبط،
  /// فالصفحة ما تقفزش على جدول تاني لما المستخدم يقفل القايمة.
  Future<void> _pagedAt(GlobalKey key, VoidCallback change) async {
    final before = _topOf(key);
    setState(change);
    await WidgetsBinding.instance.endOfFrame;
    final after = _topOf(key);
    if (before == null || after == null) return;
    final delta = after - before;
    if (delta.abs() < 0.5) return;
    final ctx = key.currentContext;
    if (ctx == null) return;
    final pos = Scrollable.maybeOf(ctx)?.position;
    if (pos == null) return;
    pos.jumpTo((pos.pixels + delta).clamp(pos.minScrollExtent, pos.maxScrollExtent));
  }

  double? _topOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  Widget _nameWithDate(Map<String, Object?> r, String key) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('${r[key]}', maxLines: 2, softWrap: true, style: const TextStyle(fontSize: 12.5)),
      const SizedBox(height: 2),
      Text(_rowDate(r), style: TextStyle(fontSize: 10, color: muted)),
    ],
  );

  /// جدول بشكل جدول المبيعات: صف هيدر، وصف واحد لكل سجل، والتاريخ تحت الاسم
  /// في نفس الخانة، والأزرار جوه الكارت. الأعمدة الرقمية بتتقاس بمقياس الخط.
  /// لما العرض مايكفيش (خط مكبر) الصف بيتحول لسطرين وكل الأرقام بتفضل ظاهرة.
  Widget _refTable({
    required List<String> headers,
    required List<double> widths,
    required List<_RefRow> rows,
    required int total,
    required int shown,
    required VoidCallback onMore,
    required VoidCallback onLess,
    bool empty = false,
    double trailingW = 26,
    String trailingHeader = '',
    double trailingHeaderW = 0,
  }) {
    if (empty) {
      return Padding(padding: const EdgeInsets.fromLTRB(14, 16, 14, 20), child: Align(alignment: Alignment.centerRight, child: Text('لا توجد بيانات بعد', style: TextStyle(color: muted, fontSize: 12.5))));
    }
    return LayoutBuilder(builder: (context, box) {
      final sc = textScaleOf(context);
      // خانة الاسم نسبة ثابتة من عرض الصف (٤٠٪)، والباقي بيتوزع على باقي
      // الأعمدة بنفس نسبها، فالأسماء الطويلة بتلف سطرين والأرقام تفضل مريحة.
      final rowW = box.maxWidth - 16;
      final trailingTotal = (trailingW + 3) * sc;
      final baseSum = widths.fold<double>(0, (a, b) => a + b) * sc;
      final grow = baseSum > 0 ? (rowW - rowW * 0.40 - trailingTotal) / baseSum : 1.0;
      final stacked = grow < 0.72;
      final colW = [for (final w in widths) w * sc * grow];
      Widget head(String t, double w, {TextAlign align = TextAlign.right}) => SizedBox(
        width: w,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(t, textAlign: align, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: kTableHeaderSize * sc, fontWeight: FontWeight.w800, color: navy))),
      );
      Widget body(_RefRow r) {
        final base = BoxDecoration(border: Border(top: BorderSide(color: line)), color: r.tint);
        if (stacked) {
          Widget stat(String label, _RefCell c) => Row(mainAxisSize: MainAxisSize.min, children: [
            Text('$label ', style: TextStyle(fontSize: 9.5 * sc, color: muted)),
            Text(c.text, style: TextStyle(fontSize: 10.5 * sc, fontWeight: FontWeight.w700, color: c.color ?? navy)),
          ]);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: base,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(r.title, maxLines: 2, softWrap: true, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5 * sc, height: 1.25, color: navy))),
                if (r.trailing != null) r.trailing!,
              ]),
              SizedBox(height: 2),
              Text(r.date, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9 * sc, color: muted)),
              SizedBox(height: 4),
              Wrap(spacing: 14, runSpacing: 3, children: [
                for (var i = 0; i < r.cells.length; i++) stat(headers[i + 1], r.cells[i]),
              ]),
            ]),
          );
        }
        // صف: الاسم وتحته التاريخ في نفس الخانة، ثم القيم، ثم الأزرار
        final stripe = rows.indexOf(r).isOdd;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: line)),
            color: r.tint ?? (stripe ? softFill.withValues(alpha: .45) : null),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(r.title, maxLines: 2, softWrap: true, style: TextStyle(fontSize: 11.5 * sc, height: 1.25, color: navy, fontWeight: FontWeight.w600)),
              const SizedBox(height: 1),
              Text(r.date, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9 * sc, color: muted)),
            ])),
            for (var i = 0; i < r.cells.length; i++)
              SizedBox(width: colW[i], child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: _cellWidget(r.cells[i], sc))),
            SizedBox(width: 3 * sc),
            SizedBox(width: trailingW * sc, child: r.trailing),
          ]),
        );
      }
      final Widget header = stacked
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              color: softFill,
              child: Align(alignment: Alignment.centerRight, child: Text(headers[0], maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: kTableHeaderSize * sc, fontWeight: FontWeight.w800, color: navy))),
            )
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              color: softFill,
              child: Row(children: [
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Text(headers[0], maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: kTableHeaderSize * sc, fontWeight: FontWeight.w800, color: navy)))),
                for (var i = 0; i < widths.length; i++) head(headers[i + 1], colW[i], align: TextAlign.center),
                if (trailingHeader.isNotEmpty) head(trailingHeader, trailingHeaderW * sc, align: TextAlign.center),
                SizedBox(width: (trailingW - trailingHeaderW) * sc),
              ]),
            );
      final content = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: stacked ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
        header,
        for (final r in rows) body(r),
        SizedBox(width: box.maxWidth, child: pagerControls(total: total, shown: shown, onMore: onMore, onLess: onLess)),
      ]);
      // أعمدة ثابتة بتتوزع على العرض، فمفيش سحب أفقي
      return content;
    });
  }

  static const double kRowHeight = 40;
  static const double kDateW = 60;

  /// خلية جدول: النص زي ما هو، وحالة الدفع بتبقى شارة صغيرة ملوّنة.
  Widget _cellWidget(_RefCell c, double sc) {
    final paid = c.text == 'مدفوع';
    final unpaid = c.text == 'غير مدفوع';
    if (paid || unpaid) {
      final col = paid ? sage : const Color(0xFFC9863F);
      // الشارة بتصغر نفسها لو الخانة ضيقة بدل ما يتقص نصها
      return Center(child: FittedBox(fit: BoxFit.scaleDown, child: Container(
        padding: EdgeInsets.symmetric(horizontal: 5 * sc, vertical: 2 * sc),
        decoration: BoxDecoration(color: col.withValues(alpha: .13), borderRadius: BorderRadius.circular(20)),
        child: Text(c.text, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 9 * sc, fontWeight: FontWeight.w700, color: col)),
      )));
    }
    return FittedBox(fit: BoxFit.scaleDown, child: Text(c.text, textAlign: TextAlign.center, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 10.5 * sc, color: c.color ?? navy, fontWeight: FontWeight.w700)));
  }

  /// خانة «حالة الدفع».
  Widget _payStatus(Object? raw) {
    final paid = (raw is int ? raw : 0) == 1;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7, decoration: BoxDecoration(color: paid ? sage : Color(0xFFC9863F), shape: BoxShape.circle)),
      SizedBox(width: 6),
      Text(paid ? 'مدفوع' : 'غير مدفوع', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: paid ? sage : Color(0xFFC9863F))),
    ]);
  }

  /// خانة «تم الدفع»: زر «تم السداد» للصفوف اللي لسه متدفعتش.
  Widget _payCell(String table, Map<String, Object?> row, String what) {
    final paid = ((row['paid'] as int?) ?? 0) == 1;
    if (paid) return Text('—', style: TextStyle(fontSize: 12.5, color: muted));
    // أيقونة بدل نص «سداد» عشان عمود الأزرار يبقى بعرض ثابت ومفيش قص
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _payRow(table, row['id'] as int, what),
      child: Icon(Icons.check_circle_outline, size: 17, color: sage),
    );
  }

  Future<void> _payRow(String table, int id, String what) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('تأكيد السداد'),
      content: Text('هل أنت متأكد من سداد $what؟', style: TextStyle(height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('لا')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: Text('نعم')),
      ],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.markPaid(table, id);
      await _load();
      _msg('تم تسجيل السداد');
      SyncService.syncNow();
    } catch (e) {
      logIt('MartIQ markPaid: $e');
      _msg('تعذر تسجيل السداد، حاول مرة أخرى');
    }
  }

  /// زر التصفير أسفل كل جدول.
  Widget _clearButton(String table, String label) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: () => _clearTable(table, label),
      icon: Icon(Icons.delete_sweep_outlined, size: 17),
      label: Text('تصفير $label', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      style: TextButton.styleFrom(foregroundColor: danger, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    ),
  );

  Future<void> _clearTable(String table, String label) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('تصفير $label'),
      content: Text('هل أنت متأكد من تصفير $label بالكامل؟ سيحذف ذلك من السحابة أيضًا.', style: TextStyle(height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('لا')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger), child: const Text('نعم، صفر')),
      ],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.clearTable(table);
      await _load();
      _msg('تم تصفير $label');
      SyncService.syncNow();
    } catch (e) {
      logIt('MartIQ clearTable: $e');
      _msg('تعذر التصفير، حاول مرة أخرى');
    }
  }

  /// مسح باركود في المرتجعات: بيجيب الكود الرباعي واسم الصنف زي صفحة البيع.
  Future<void> _scanForReturn(bool purchase) async {
    String? b;
    try {
      b = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScanPage()));
    } catch (e) {
      logIt('MartIQ returns scan open: $e');
      return;
    }
    final raw = (b ?? '').trim();
    if (raw.isEmpty || !mounted) return;
    var code = '';
    var name = '';
    try {
      final p = await ShopDb.instance.productByBarcode(raw);
      if (p != null) {
        code = '${p['code']}';
        name = '${p['name']}';
      } else {
        final owner = await ShopDb.instance.barcodeOwner(raw);
        if (owner != null && owner.isNotEmpty) {
          code = owner;
          final src = await ShopDb.instance.findSourceProduct(owner);
          name = '${src?['product_name'] ?? ''}'.trim();
        }
      }
    } catch (e) {
      logIt('MartIQ returns scan lookup: $e');
    }
    if (!mounted) return;
    if (code.isEmpty) {
      _msg('الباركود $raw غير مسجَّل — سجّله من تبويب «كود المنتج»');
      return;
    }
    setState(() {
      (purchase ? retCode : sretCode).text = code;
    });
    if (name.isNotEmpty) _msg('الصنف: $name — كود $code');
  }

  Future<void> _addReturn({required bool purchase}) async {
    final code = purchase ? retCode : sretCode;
    final qty = purchase ? retQty : sretQty;
    final reason = purchase ? retReason : sretReason;
    final date = purchase ? retDate : sretDate;
    try {
      final q = double.tryParse(qty.text.trim());
      if (code.text.trim().isEmpty) throw Exception('اكتب كود المنتج');
      if (q == null || q <= 0) throw Exception('يجب أن تكون الكمية أكبر من صفر');
      // المرتجع مبيبقاش في المستقبل: بنقفش على تاريخ بعد النهارده
      final typed = date.text.trim();
      if (typed.isNotEmpty) {
        final d = DateTime.tryParse(typed);
        if (d == null) throw Exception('التاريخ غير مفهوم. اكتبه بهذا الشكل 2026-12-31');
        final today = DateTime.now();
        final todayOnly = DateTime(today.year, today.month, today.day);
        final dayOnly = DateTime(d.year, d.month, d.day);
        if (dayOnly.isAfter(todayOnly)) throw Exception('لا يمكن أن يكون تاريخ المرتجع في المستقبل');
      }
      final at = typed.isEmpty ? null : DateTime.tryParse(typed)?.toIso8601String();
      // سقف سعر الإرجاع في الواجهة: ممنوع يتعدى سعر بيع الصنف
      if (!purchase) {
        final typedPrice = double.tryParse(sretPrice.text.trim());
        if (typedPrice != null) {
          final prod = await ShopDb.instance.productByCode(code.text.trim());
          final listPrice = prod == null ? null : numOf(prod['sale_price']);
          if (listPrice != null && typedPrice > listPrice + 0.0000001) {
            throw Exception('سعر الإرجاع لا يمكن أن يتجاوز سعر البيع.');
          }
        }
      }
      // المورد بالاسم: لو الاسم مطابق لمورد مسجل، رصيده بيتخصم زي الأول؛ غير كده المرتجع بيسجل بالاسم بس
      int? supplierId;
      final typedSupplier = retSupplierName.text.trim();
      if (purchase && typedSupplier.isNotEmpty) {
        final hit = suppliers.where((sp) => nameKey('${sp['name']}') == nameKey(typedSupplier)).toList();
        if (hit.isNotEmpty) supplierId = hit.first['id'] as int;
      }
      final r = purchase
          ? await ShopDb.instance.purchaseReturn(code: code.text, qty: q, reason: reason.text, at: at, supplierId: supplierId)
          : await ShopDb.instance.saleReturn(code: code.text, qty: q, unitPrice: sretPrice.text.trim().isEmpty ? null : double.tryParse(sretPrice.text.trim()), reason: reason.text, at: at);
      code.clear(); qty.clear(); reason.clear(); date.clear();
      retSupplierName.clear();
      if (!purchase) sretPrice.clear();
      _msg('${purchase ? 'تم تسجيل المردود' : 'تم تسجيل المردود'}: ${r['name']} — ${money.format(numOf(r['amount']))} $curSym');
      await _load();
      SyncService.syncNow();
    } catch (e) {
      _msg(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _clearReturns(bool purchase) async {
    final label = purchase ? 'مردودات المشتريات' : 'مردودات المبيعات';
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('تصفير $label'),
      content: Text('هل أنت متأكد من تصفير $label بالكامل؟ سيحذف ذلك من السحابة أيضًا.', style: TextStyle(height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('لا')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger), child: const Text('نعم، صفر')),
      ],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.clearReturns(purchase ? 'purchase' : 'sale');
      await _load();
      SyncService.syncNow();
      _msg('تم تصفير $label');
    } catch (e) {
      logIt('MartIQ clearReturns: $e');
      _msg(friendlyError(e));
    }
  }

  Widget _clearReturnsButton(bool purchase) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: () => _clearReturns(purchase),
      icon: Icon(Icons.delete_sweep_outlined, size: 17),
      label: Text('تصفير ${purchase ? 'مردودات المشتريات' : 'مردودات المبيعات'}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      style: TextButton.styleFrom(foregroundColor: danger, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    ),
  );

  String _returnDay(Object? raw) {
    final v = '${raw ?? ''}'.trim();
    if (v.isEmpty) return '—';
    final dt = DateTime.tryParse(v);
    if (dt == null) return v;
    return DateFormat('yyyy/MM/dd').format(dt.toLocal());
  }

  Widget _returnsSection({required bool purchase}) {
    if (!_shows(purchase ? 'ret_purchase' : 'ret_sale')) return const SizedBox.shrink();
    final rows = returns.where((r) => '${r['kind']}' == (purchase ? 'purchase' : 'sale')).toList();
    final total = rows.fold<double>(0, (v, r) => v + numOf(r['amount']));
    return _section(
      title: purchase ? 'مردودات المشتريات' : 'مردودات المبيعات',
      subtitle: purchase ? 'ترجيع كمية من منتج للمورد' : 'عميل رجع منتج',
      icon: purchase ? Icons.assignment_return_outlined : Icons.assignment_return,
      color: const Color(0xFF547C91),
      total: '${money.format(total)}',
      form: [
        // نفس شكل كارت البيع: كارت واحد، الكود فوق، وبعده الكمية والقيمة جنب بعض
        _cardField(purchase ? retCode : sretCode, 'كود المنتج', max4: true, onScan: () => _scanForReturn(purchase)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _cardField(purchase ? retQty : sretQty, 'الكمية', number: true)),
          const SizedBox(width: 10),
          Expanded(child: purchase
            ? _cardField(retSupplierName, 'اسم المورد')
            : _cardField(sretPrice, 'سعر البيع', number: true)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _cardField(purchase ? retReason : sretReason, 'السبب (اختياري)')),
          const SizedBox(width: 10),
          Expanded(child: _cardField(purchase ? retDate : sretDate, 'التاريخ (اختياري)')),
        ]),
        _dateChips(purchase ? retDate : sretDate, past: true,
            onAdd: () => _addReturn(purchase: purchase), addColor: const Color(0xFF547C91)),
      ],
      table: _refTable(
        headers: const ['الصنف', 'الكود', 'الكمية', 'القيمة'],
        widths: const [50, 38, 62],
        trailingW: 34,
        empty: rows.isEmpty,
        total: rows.length,
        shown: purchase ? retPurchaseShown : retSaleShown,
        onMore: () => _pagedAt(purchase ? _retPurchaseKey : _retSaleKey, () => setState(() => purchase ? retPurchaseShown = pagedMore(retPurchaseShown, rows.length) : retSaleShown = pagedMore(retSaleShown, rows.length))),
        onLess: () => _pagedAt(purchase ? _retPurchaseKey : _retSaleKey, () => setState(() => purchase ? retPurchaseShown = pagedLess(retPurchaseShown) : retSaleShown = pagedLess(retSaleShown))),
        rows: [
          for (final r in rows.take(purchase ? retPurchaseShown : retSaleShown))
            _RefRow(
              title: '${r['product_name']}',
              date: (r['stock_applied'] as int? ?? 1) == 0
                  ? '${_dateLabel(r['created_at'])} • بدون مخزون'
                  : _dateLabel(r['created_at']),
              cells: [
                _RefCell('${r['code'] ?? ''}'),
                _RefCell(money.format(numOf(r['qty']))),
                _RefCell('${money.format(numOf(r['amount']))}'),
              ],
              trailing: SizedBox(width: 26, child: InkWell(onTap: () => _removeRow('returns', r['id'] as int, 'سنحذف مردود «${r['product_name']}» وتعاد الكمية ${money.format(numOf(r['qty']))} عكس ما تم وقت تسجيله. هل تريد المتابعة؟'), child: Icon(Icons.delete_outline, size: 17, color: danger))),
            ),
        ],
      ),
      footer: _clearReturnsButton(purchase),
    );
  }

  Widget _section({Key? key, required String title, required String subtitle, required IconData icon, required Color color, required String total, required List<Widget> form, required Widget table, Widget? footer, String tag = ''}) => (tag.isNotEmpty && !_shows(tag)) ? const SizedBox.shrink() : Card(
    key: key,
    margin: widget.edgeToEdge ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 0, 12, 0),
    elevation: 0, color: card, clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(title, subtitle, icon, color, total),
      Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), child: Column(children: form)),
      const Divider(height: 18),
      table,
      if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(12, 2, 12, 6), child: footer),
      const SizedBox(height: 6),
    ]),
  );

  @override Widget build(BuildContext context) {
    // الإجمالي فوق = المتبقي غير المدفوع بس، فبيتغير مع كل سداد أو حذف
    final expenseTotal = expenses.where((r) => ((r['paid'] as int?) ?? 0) != 1).fold<double>(0, (v, r) => v + numOf(r['amount']));
    final customerTotal = customers.where((r) => ((r['paid'] as int?) ?? 0) != 1).fold<double>(0, (v, r) => v + numOf(r['amount']));
    final supplierTotal = suppliers.where((r) => ((r['paid'] as int?) ?? 0) != 1).fold<double>(0, (v, r) => v + numOf(r['amount']));
    final kids = <Widget>[
        _section(
          key: _expensesKey,
          tag: 'expenses',
          title: 'إدارة المصروفات', subtitle: 'المتبقي غير المدفوع', icon: Icons.receipt_long_outlined, color: const Color(0xFF547C91),
          total: '${money.format(expenseTotal)}',
          form: [
            Row(children: [_field(expenseName, 'اسم المصروف'), const SizedBox(width: 6), _field(expenseAmount, 'القيمة', number: true)]),
            const SizedBox(height: 8),
            Row(children: [_field(expenseDate, 'تاريخ الدفع (اختياري)')]),
            _dateChips(expenseDate, onAdd: _addExpense, addColor: const Color(0xFF547C91)),
          ],
          table: _refTable(
            headers: const ['المصروف', 'القيمة', 'الحالة', 'السداد'],
            widths: const [62, 68],
            trailingW: 52,
            trailingHeader: 'السداد',
            trailingHeaderW: 40,
            empty: expenses.isEmpty,
            total: expenses.length,
            shown: expenseShown,
            onMore: () => _pagedAt(_expensesKey, () => expenseShown = pagedMore(expenseShown, expenses.length)),
            onLess: () => _pagedAt(_expensesKey, () => expenseShown = pagedLess(expenseShown)),
            rows: [
              for (final r in expenses.take(expenseShown))
                _RefRow(
                  title: '${r['title']}',
                  date: _rowDate(r),
                  tint: ((r['paid'] as int?) ?? 0) == 1 ? sage.withValues(alpha: .08) : null,
                  cells: [
                    _RefCell('${money.format(numOf(r['amount']))}'),
                    _RefCell(((r['paid'] as int?) ?? 0) == 1 ? 'مدفوع' : 'غير مدفوع', color: ((r['paid'] as int?) ?? 0) == 1 ? sage : const Color(0xFFC9863F)),
                  ],
                  trailing: Row(children: [
                    _payCell('expenses', r, 'المصروف'),
                    SizedBox(width: 26, child: InkWell(onTap: () => _removeRow('expenses', r['id'] as int, 'سنحذف المصروف «${r['title']}» من القائمة. هل تريد المتابعة؟'), child: Icon(Icons.delete_outline, size: 17, color: danger))),
                  ]),
                ),
            ],
          ),
          footer: _clearButton('expenses', 'المصاريف'),
        ),
        const SizedBox(height: 12),
        _section(
          key: _customersKey,
          tag: 'customers',
          title: 'حسابات العملاء', subtitle: 'المبالغ المستحقة لك', icon: Icons.people_alt_outlined, color: const Color(0xFF547C91),
          total: '${money.format(customerTotal)}',
          form: [
            Row(children: [_field(customerName, 'اسم العميل'), const SizedBox(width: 6), _field(customerAmount, 'المبلغ المستحق', number: true)]),
            const SizedBox(height: 8),
            Row(children: [_field(customerDate, 'تاريخ الاستحقاق (اختياري)')]),
            _dateChips(customerDate, onAdd: () => _addParty('customers', customerName, customerAmount, customerDate), addColor: const Color(0xFF547C91)),
          ],
          table: _refTable(
            headers: const ['العميل', 'المستحق', 'الحالة', 'السداد'],
            widths: const [62, 68],
            trailingW: 52,
            trailingHeader: 'السداد',
            trailingHeaderW: 40,
            empty: customers.isEmpty,
            total: customers.length,
            shown: customerShown,
            onMore: () => _pagedAt(_customersKey, () => customerShown = pagedMore(customerShown, customers.length)),
            onLess: () => _pagedAt(_customersKey, () => customerShown = pagedLess(customerShown)),
            rows: [
              for (final r in customers.take(customerShown))
                _RefRow(
                  title: '${r['name']}',
                  date: _rowDate(r),
                  tint: ((r['paid'] as int?) ?? 0) == 1 ? sage.withValues(alpha: .08) : null,
                  cells: [
                    _RefCell('${money.format(numOf(r['amount']))}'),
                    _RefCell(((r['paid'] as int?) ?? 0) == 1 ? 'مدفوع' : 'غير مدفوع', color: ((r['paid'] as int?) ?? 0) == 1 ? sage : const Color(0xFFC9863F)),
                  ],
                  trailing: Row(children: [
                    _payCell('customers', r, 'حساب العميل'),
                    SizedBox(width: 26, child: InkWell(onTap: () => _remove('customers', r['id'] as int, '${r['name']}'), child: Icon(Icons.delete_outline, size: 17, color: danger))),
                  ]),
                ),
            ],
          ),
          footer: _clearButton('customers', 'الحسابات'),
        ),
        const SizedBox(height: 12),
        _section(
          key: _suppliersKey,
          tag: 'suppliers',
          title: 'حسابات الموردين', subtitle: 'المبالغ المستحقة عليك', icon: Icons.local_shipping_outlined, color: const Color(0xFF547C91),
          total: '${money.format(supplierTotal)}',
          form: [
            Row(children: [_field(supplierName, 'اسم المورد'), const SizedBox(width: 6), _field(supplierAmount, 'المبلغ المستحق', number: true)]),
            const SizedBox(height: 8),
            Row(children: [_field(supplierDate, 'تاريخ الاستحقاق (اختياري)')]),
            _dateChips(supplierDate, onAdd: () => _addParty('suppliers', supplierName, supplierAmount, supplierDate), addColor: const Color(0xFF547C91)),
          ],
          table: _refTable(
            headers: const ['المورد', 'المستحق', 'الحالة', 'السداد'],
            widths: const [62, 68],
            trailingW: 52,
            trailingHeader: 'السداد',
            trailingHeaderW: 40,
            empty: suppliers.isEmpty,
            total: suppliers.length,
            shown: supplierShown,
            onMore: () => _pagedAt(_suppliersKey, () => supplierShown = pagedMore(supplierShown, suppliers.length)),
            onLess: () => _pagedAt(_suppliersKey, () => supplierShown = pagedLess(supplierShown)),
            rows: [
              for (final r in suppliers.take(supplierShown))
                _RefRow(
                  title: '${r['name']}',
                  date: _rowDate(r),
                  tint: ((r['paid'] as int?) ?? 0) == 1 ? sage.withValues(alpha: .08) : null,
                  cells: [
                    _RefCell('${money.format(numOf(r['amount']))}'),
                    _RefCell(((r['paid'] as int?) ?? 0) == 1 ? 'مدفوع' : 'غير مدفوع', color: ((r['paid'] as int?) ?? 0) == 1 ? sage : const Color(0xFFC9863F)),
                  ],
                  trailing: Row(children: [
                    _payCell('suppliers', r, 'حساب المورد'),
                    SizedBox(width: 26, child: InkWell(onTap: () => _remove('suppliers', r['id'] as int, '${r['name']}'), child: Icon(Icons.delete_outline, size: 17, color: danger))),
                  ]),
                ),
            ],
          ),
          footer: _clearButton('suppliers', 'الموردين'),
        ),
        SizedBox(height: 12),
        _returnsSection(purchase: true),
        SizedBox(height: 12),
        _returnsSection(purchase: false),
        SizedBox(height: 12),
        if (_shows('today')) TodaySummaryPanel(),
        if (_shows('today') && SyncService.lastErrorDetail.isNotEmpty) ...[
          SizedBox(height: 12),
          Card(elevation: 0, color: card, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
            leading: Icon(Icons.error_outline, color: danger),
            title: Text('تفاصيل آخر خطأ في المزامنة', style: TextStyle(color: danger, fontSize: 13, fontWeight: FontWeight.w700)),
            subtitle: const Text('اضغط لعرض النص ونسخه', style: TextStyle(fontSize: 11)),
            trailing: IconButton(
              tooltip: 'إخفاء',
              icon: Icon(Icons.close_rounded, size: 18, color: danger),
              onPressed: () async {
                await SyncService.clearError();
                if (context.mounted) setState(() {});
              },
            ),
            onTap: () => showDialog<void>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
              title: const Text('آخر خطأ في المزامنة'),
              content: Text('لم تكتمل المزامنة. بياناتك على الجهاز كما هي، وسنحاول مرة أخرى بشكل تلقائي. إن استمرت المشكلة، أرسل لنا التفاصيل بالزر أدناه.', style: TextStyle(fontSize: 13.5, height: 1.6)),
              actions: [
                TextButton(onPressed: () async { await copyThenClear(SyncService.lastErrorDetail); if (ctx.mounted) Navigator.pop(ctx); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم نسخ التفاصيل — أرسل لنا ما تم نسخه'))); }, child: const Text('انسخ التفاصيل')),
                FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('تمام')),
              ],
            )),
          )),
        ],
      ];
    if (widget.embedded) {
      return Directionality(textDirection: TextDirection.rtl, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids));
    }
    return Directionality(textDirection: TextDirection.rtl, child: loading
      ? const Center(child: CircularProgressIndicator())
      : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, kFabClear), children: kids)));
  }
}

class TodaySummaryPanel extends StatefulWidget {
  const TodaySummaryPanel({super.key});
  @override State<TodaySummaryPanel> createState() => _TodaySummaryPanelState();
}

class _TodaySummaryPanelState extends State<TodaySummaryPanel> {
  Map<String, Object?>? summary;
  bool loading = true;

  @override void initState() { super.initState(); _load(); }

  Timer? _guard;

  Future<void> _load() async {
    // لو القراءة اتأخرت أو علّقت، الشاشة ما تفضلش سبينر للأبد
    _guard?.cancel();
    _guard = Timer(const Duration(seconds: 8), () { if (mounted && loading) setState(() => loading = false); });
    try {
      final s = await ShopDb.instance.todaySummary();
      if (mounted) setState(() { summary = s; loading = false; });
    } catch (e) {
      logIt('MartIQ summary: $e');
      if (mounted) setState(() => loading = false);
    } finally {
      _guard?.cancel();
    }
  }

  @override void dispose() { _guard?.cancel(); super.dispose(); }

  Widget _kvRow(String label, String value) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: TextStyle(color: muted, fontSize: 13)),
    const SizedBox(width: 10),
    Expanded(child: Text(value, textAlign: TextAlign.left, maxLines: 2, style: TextStyle(color: navy, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.4))),
  ]));

  @override Widget build(BuildContext context) {
    final s = summary;
    final count = (s?['count'] as int?) ?? 0;
    return Card(
      elevation: 0, color: card, margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: sage.withValues(alpha: .13)), child: Row(children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: sage, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.today_outlined, color: Colors.white, size: 20)),
          SizedBox(width: 10),
          Expanded(child: Text('ملخص مبيعات اليوم', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 15))),
        ])),
        if (loading) Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), child: Row(children: [
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
          const SizedBox(width: 10),
          Text('جارٍ التحميل...', style: TextStyle(color: muted, fontSize: 12.5)),
        ]))
        else if (count == 0) Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 20), child: Row(children: [
          Icon(Icons.info_outline, size: 17, color: muted),
          const SizedBox(width: 8),
          Expanded(child: Text('لا توجد مبيعات اليوم', style: TextStyle(color: muted, fontSize: 12.5))),
          TextButton(onPressed: _load, child: const Text('أعد المحاولة', style: TextStyle(fontSize: 12))),
        ]))
        else ...[
          _kvRow('عدد عمليات البيع', '${s?['count'] ?? 0}'),
          _kvRow('القطع المباعة', money.format(numOf(s?['units']))),
          _kvRow('إجمالي الإيراد', '${money.format(numOf(s?['revenue']))}'),
          _kvRow('إجمالي الربح', '${money.format(numOf(s?['profit']))}'),
          _kvRow('أعلى صنف مبيع', (s?['top'] as String?) ?? '-'),
          const SizedBox(height: 6),
        ],
      ]),
    );
  }
}

/// نص سياسة الخصوصية — نص صاحب التطبيق زي ما هو.
const String kPrivacyPolicy = r'''سياسة الخصوصية
آخر تحديث: ديسمبر 2026
نحن في MartIQ نحرص على حماية خصوصية المستخدمين والحفاظ على سرية بياناتهم. توضح هذه السياسة كيفية جمع البيانات واستخدامها وتخزينها وحمايتها عند استخدام التطبيق.
1. البيانات التي نجمعها
بيانات الحساب وتسجيل الدخول.
اسم المتجر والبيانات الأساسية الخاصة به.
بيانات المنتجات والأصناف.
بيانات المخزون والكميات والأسعار.
بيانات عمليات البيع والشراء.
البيانات اللازمة لتشغيل التطبيق وتحسين أدائه.
2. كيفية استخدام البيانات
تشغيل خدمات التطبيق وتوفير وظائفه.
حفظ بيانات المتجر ومزامنتها بين الأجهزة المرتبطة بالحساب نفسه.
إدارة المنتجات والمخزون.
تحسين أداء التطبيق واكتشاف الأخطاء.
حماية الحسابات ومنع الوصول غير المصرح به.
3. تخزين البيانات وحمايتها
يتم تخزين بعض بيانات التطبيق على خوادم إلكترونية لتوفير إمكانية الوصول إليها ومزامنتها.
نعمل على تطبيق إجراءات تقنية وتنظيمية مناسبة لحماية البيانات من الوصول غير المصرح به أو التعديل أو الفقدان.
ومع ذلك، لا يمكن ضمان أمان أي نظام إلكتروني بنسبة 100%.
4. مشاركة البيانات
لا نقوم ببيع البيانات الشخصية للمستخدمين أو تأجيرها لأطراف أخرى.
قد تتم معالجة البيانات من خلال مزودي خدمات الاستضافة والبنية التحتية اللازمين لتشغيل التطبيق، وذلك في حدود متطلبات تقديم الخدمة.
5. الوصول إلى الحساب
يسمح باستخدام بيانات المتجر من خلال الأجهزة المرتبطة بالحساب نفسه وفق صلاحيات الوصول المعتمدة.
يتحمل المستخدم مسؤولية الحفاظ على سرية بيانات تسجيل الدخول وعدم مشاركتها مع أشخاص غير مصرح لهم.
6. الاحتفاظ بالبيانات
نحتفظ بالبيانات طالما كان ذلك ضروري لتقديم خدمات التطبيق، أو وفق المتطلبات القانونية والتنظيمية المعمول بها.
7. حقوق المستخدم
يحق للمستخدم:
الاطلاع على بياناته.
طلب تصحيح البيانات غير الدقيقة.
طلب حذف حسابه وبياناته وفق الإجراءات المتاحة.
التوقف عن استخدام التطبيق.
8. خصوصية الأطفال
التطبيق مخصص للاستخدام التجاري والإداري، وليس موجه للأطفال.
9. التعديلات على سياسة الخصوصية
قد نقوم بتحديث هذه السياسة من وقت لآخر، وسيتم نشر أي تعديلات داخل التطبيق.
10. التواصل معنا
للاستفسارات المتعلقة بالخصوصية أو حماية البيانات، يمكن التواصل مع فريق MartIQ من خلال وسائل التواصل الرسمية الخاصة بالتطبيق.
MartIQ
Smart Management, Better Business.''';
/// نص شروط الاستخدام — نص صاحب التطبيق زي ما هو.
const String kTermsOfUse = r'''شروط الاستخدام
آخر تحديث: ديسمبر 2026
نرحب بك في MartIQ، تطبيق الإدارة الذكية للمحلات التجارية.
باستخدامك للتطبيق، فإنك توافق على الالتزام بالشروط والأحكام التالية. يرجى قراءتها بعناية قبل استخدام خدمات التطبيق.
1. طبيعة الخدمة
يوفر MartIQ أدوات إدارية تساعد أصحاب المحلات التجارية على:
إدارة المنتجات والأصناف.
متابعة المخزون والكميات.
تسجيل ومتابعة عمليات البيع والشراء.
البحث عن المنتجات باستخدام الاسم أو الباركود.
الوصول إلى بيانات المتجر من عدة أجهزة مرتبطة بالحساب نفسه.
2. إنشاء الحساب واستخدامه
يجب تقديم بيانات صحيحة عند إنشاء الحساب.
يتحمل المستخدم مسؤولية الحفاظ على سرية بيانات تسجيل الدخول.
الحساب مخصص لإدارة متجر واحد وفق نظام ربط الحساب المعتمد.
يتحمل صاحب الحساب مسؤولية الأجهزة والأشخاص الذين يسمح لهم بالوصول إلى حسابه.
3. مسؤولية البيانات
المستخدم مسؤول عن صحة البيانات التي يقوم بإدخالها.
يجب مراجعة بيانات المنتجات والأسعار والكميات بصورة دورية.
لا يتحمل التطبيق مسؤولية الخسائر الناتجة عن إدخال بيانات غير صحيحة أو عدم تحديث المخزون.
ينصح بالاحتفاظ بنسخ احتياطية من البيانات المهمة متى توفرت إمكانية ذلك.
4. الاستخدام المسموح
يسمح باستخدام التطبيق للأغراض التجارية والإدارية المشروعة فقط.
ويمنع:
محاولة اختراق التطبيق أو الخادم.
محاولة الوصول إلى بيانات متاجر أو حسابات أخرى.
استغلال ثغرات التطبيق أو تعطيل خدماته.
استخدام التطبيق في أي نشاط مخالف للقوانين.
التلاعب بالخدمات أو محاولة تجاوز أنظمة الحماية.
5. حماية الحساب والبيانات
يلتزم المستخدم بعدم مشاركة بيانات الدخول مع أشخاص غير موثوق بهم، ويجب عليه إبلاغ فريق الدعم عند الاشتباه في وجود وصول غير مصرح به إلى حسابه.
6. توفر الخدمة والتحديثات
نسعى إلى توفير الخدمة بصورة مستقرة، ولكن قد تحدث انقطاعات مؤقتة نتيجة أعمال الصيانة أو التحديثات أو مشكلات البنية التحتية أو خدمات الاستضافة الخارجية.
نحتفظ بالحق في تطوير التطبيق وإضافة أو تعديل خصائصه بهدف تحسين تجربة الاستخدام.
7. حدود المسؤولية
يقدم MartIQ كأداة مساعدة للإدارة والتنظيم، ولا يعد بديل عن المراجعة المحاسبية أو الرقابة البشرية.
لا نضمن خلو الخدمة من الأعطال بصورة مطلقة، ولا نتحمل المسؤولية عن الأضرار الناتجة عن سوء الاستخدام أو الظروف الخارجة عن سيطرتنا، وذلك في الحدود التي يسمح بها القانون.
8. إيقاف الحساب
يجوز تقييد أو إيقاف الوصول إلى الحساب عند اكتشاف استخدام مخالف لهذه الشروط أو محاولات تهدد أمن التطبيق أو بيانات المستخدمين.
9. تحديث الشروط
قد يتم تعديل هذه الشروط من وقت لآخر، وسيتم نشر النسخة المحدثة داخل التطبيق.
10. الموافقة على الشروط
باستخدام MartIQ، يقر المستخدم بأنه قرأ شروط الاستخدام وفهمها ووافق على الالتزام بها.
MartIQ
Smart Management, Better Business.''';
/// نص «عن التطبيق» — نص صاحب التطبيق زي ما هو.
const String kAboutIntro1 = 'MartIQ هو تطبيق إداري مصمم لمساعدة أصحاب المحلات التجارية على إدارة أعمالهم اليومية بسهولة واحترافية، من خلال نظام متكامل لإدارة المنتجات والمخزون ومتابعة حركة البيع والشراء.';
const String kAboutIntro2 = 'يهدف التطبيق إلى تبسيط العمليات اليومية، وتنظيم بيانات المنتجات، وتوفير رؤية أوضح لحالة المخزون، مما يساعد أصحاب المتاجر على اتخاذ قرارات أفضل وإدارة أعمالهم بكفاءة.';
const List<String> kAboutFeatures = [
  'إدارة المنتجات والأصناف.',
  'متابعة المخزون والكميات المتاحة.',
  'البحث عن المنتجات بالاسم أو الباركود.',
  'تنظيم عمليات البيع والشراء.',
  'متابعة حركة المخزون.',
];
const String kVision = 'أن نجعل إدارة المحلات التجارية أكثر سهولة وتنظيمًا، ونوفر أدوات إدارية عملية تساعد المشاريع الصغيرة على التطور والنمو.';
const String kAboutTagline = 'MartIQ – Smart Management, Better Business.';

/// صفحة «حول التطبيق»: اللوجو والاسم فوق، وأربع أزرار بعرض الشاشة.
/// تفاصيل كل إصدار: بند أو أكتر لكل إصدار، بالعربي الفصيح، والشاشة نفسها مش بتتغير.
const Map<String, List<String>> kReleaseNotes = {
  '3.3.8': [
    'أيقونة جديدة لزر الحاسبة: بيضاء في الوضع النهاري وداكنة في الوضع الليلي.',
    'تكبير زر الحاسبة العائم ليظهر بوضوح.',
  ],
  '3.3.7': [
    'زر «إعادة الكل» في «السطور المرفوضة» يعيد كل الحركات دفعة واحدة برسالة واحدة.',
    'كل العمليات الجماعية أصبحت رسالة واحدة بالعدد الفعلي بدل رسالة لكل سطر، ولا توجد رسائل معلقة بعد تسجيل الخروج.',
    'شاشة كود التفعيل تفضل ظاهرة للحساب المتوقف، وإدخال كود صحيح يدخّلك التطبيق من غير إعادة تسجيل الدخول.',
    'تغيير «كود الدعوة» إلى «كود التفعيل» في كل التطبيق.',
  ],
  '3.3.6': [
    'إصلاح مزامنة حركات الجرد: لم يعد يُرسل كود الجهاز لجدول حركات المخزون.',
    'رسائل أخطاء المزامنة أصبحت بالعربية الفصحى دون تفاصيل تقنية، والتفاصيل في سجل التشخيص.',
  ],
  '3.3.5': [
    'إضافة صفحة «دليل الاستخدام» تشرح كل شاشة خطوة بخطوة، مع بحث داخلي.',
    'وضع «دليل الاستخدام» في أعلى القائمة الجانبية.',
    'إزالة كارت «تقرير المحل» من القائمة الجانبية.',
    'تحسين صياغة رسائل الخادم بالعربية الفصحى.',
  ],
  '3.1.20': [
    'تصغير حجم التطبيق بنحو ١٠ ميجابايت مع الحفاظ على مسح الباركود دون إنترنت.',
  ],
  '3.1.19': [
    'مسح الباركود بالكاميرا في البيع، وفي إضافة صنف، وفي صفحة كود المنتج، وفي بحث المخزون.',
    'الباركود الواحد يُسجَّل مع الصنف، والصنف الواحد يمكن أن يكون له أكثر من باركود.',
    'إذا كان الباركود مستخدمًا لصنف آخر يظهر تنبيه، ويتم التغيير بموافقتك.',
    'جدول الباركودات يتزامن مع حسابك ويعمل دون إنترنت على كل الأجهزة.',
  ],
  '3.1.18': [
    'إصلاح خصم المخزون مرتين عند استرجاع عملية، وإصلاح تعارض الكميات بين الأجهزة.',
    'إصلاح توقف المخزون عن الظهور بعد خمس جلسات، ورجوع السطور المحذوفة.',
    'بطاقة الجهاز أصبحت واحدة لكل جهاز، و«الجهاز الحالي» يظهر مرة واحدة.',
    'الآلة الحاسبة تفتح بمظهر التطبيق نفسه من أول مرة، والأرقام بترتيبها الصحيح من اليمين إلى اليسار.',
    '«آخر نشاط» في شاشة مدير الحسابات أصبح يتحدث مع كل فتح للتطبيق.',
    'تحسين نصوص شاشة عمليات المزامنة، وعلامة ✓ في خانة كود الجهاز.',
  ],
  '3.1.15': [
    'رقم الأوردر الجديد يبدأ بكود الجهاز، مثل AB-10001، ويمكنك تغيير الكود من إعدادات الحساب.',
    'مزامنة تلقائية في الخلفية أربع مرات في اليوم: ١٢ ص، ٦ ص، ١٢ م، ٦ م.',
    'شاشة «عمليات لم تتزامن» تعرض أي عملية رُفضت مع إعادة المحاولة.',
    'شاشة «الأجهزة النشطة» بتعرض أجهزتك وآخر ظهور لكل جهاز.',
    'صلاحية الكود أصبحت تُتحقق على الخادم أيضًا، وليس على الجهاز فقط.',
    'لقطة التطبيقات الحديثة مقفولة، والتطبيق يفتح على شاشة القفل.',
  ],
  '3.1.14': [
    'صلاحية كود التفعيل أصبحت تُحسب بالساعة من تاريخ التفعيل، ويتوقف التطبيق بعدها حتى يُفعَّل كود جديد.',
  ],
  '3.1.13': [
    'تم إصلاح منع تصوير الشاشة؛ أصبح يعمل وقت القفل فقط.',
  ],
  '3.1.12': [
    'تم تبسيط كارت ربح البيع اليوم وإزالة السطر الصغير منه.',
    'كروت الرئيسية الثلاثة أصبحت بنفس الارتفاع والمحاذاة.',
    'السحب بين الصفحات أصبح يقف عند أول صفحة وآخر صفحة.',
  ],
  '3.1.11': [
    'تم إصلاح اسم «إيقاف رمز القفل» في كل الشاشات.',
    'صافي اليوم في الرئيسية أصبح بعد خصم مرتجعات المبيعات.',
    'تمت إضافة علامة مسح داخل خانة البحث.',
    'أزرار التأكيد في النوافذ أصبحت أوضح.',
    'تم إصلاح ظهور زر «إنهاء الجلسات الأخرى».',
  ],
  '3.1.10': [
    'تم إصلاح تبديل الوضع الفاتح والغامق؛ فألوان الصفحات والقوائم تتغير فورًا.',
    'تم إصلاح تحديث محتوى الصفحات عند التنقل بين التبويبات.',
  ],
  '3.1.9': [
    'تم تقوية القفل؛ فالمحتوى الذي تحت شاشة القفل لا يستجيب للمس ولا يُقرأ بقارئ الشاشة.',
    'تم نقل بيانات رمز القفل إلى تخزين مشفر على الجهاز.',
    'تم منع تصوير شاشة القفل وظهورها في قائمة التطبيقات الحديثة.',
    'الجهاز الذي كان دون اتصال يطلب رمز القفل الجديد بعد تغييره من جهاز آخر.',
    'تم إصلاح القفل التلقائي بعد خمس دقائق.',
  ],
  '3.1.8': [
    'تم تحسين سلاسة السحب بين الصفحات.',
    'تمت إضافة تفاصيل التحديث في شاشة الإصدار.',
  ],
  '3.1.7': [
    'تم تحسين سلاسة السحب بين الصفحات.',
    'تمت إضافة تفاصيل التحديث في شاشة الإصدار.',
  ],
  '3.1.6': [
    'تم إصلاح السحب بين الصفحات؛ فالصفحة التي تظهر أثناء السحب هي نفسها التي ينتهي إليها، في الاتجاهين.',
  ],
};

class AboutPage extends StatelessWidget {
  final VoidCallback onVersionTap;
  const AboutPage({super.key, required this.onVersionTap});

  void _openWide(BuildContext context, String title, Widget body, {bool fit = false}) {
    showDialog<void>(context: context, builder: (ctx) {
      final h = MediaQuery.of(ctx).size.height;
      final w = MediaQuery.of(ctx).size.width;
      return Directionality(textDirection: TextDirection.rtl, child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: w - 24, maxHeight: h * 0.80),
          child: SizedBox(
            width: w - 24,
            child: Column(mainAxisSize: fit ? MainAxisSize.min : MainAxisSize.max, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(textDirection: TextDirection.rtl, children: [
                Expanded(child: Text(title, textAlign: TextAlign.right, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy))),
                InkWell(borderRadius: BorderRadius.circular(8), onTap: () => Navigator.pop(ctx), child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.close, size: 20, color: muted))),
              ]),
            ),
            Divider(height: 1, color: line),
            if (fit)
              Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 18), child: body))
            else
              Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), child: body)),
            Divider(height: 1, color: line),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: SizedBox(width: double.infinity, height: 46, child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('موافق', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              )),
            ),
            ]),
          ),
        ),
      ));
    });
  }

  Widget _aboutBody() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    brandWordmark(size: 18, align: TextAlign.center),
    const SizedBox(height: 4),
    Text('إدارة أذكى لمتجرك', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted)),
    const SizedBox(height: 14),
    Text(kAboutIntro1, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, height: 1.9, color: navy)),
    const SizedBox(height: 10),
    Text(kAboutIntro2, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, height: 1.9, color: navy)),
    const SizedBox(height: 18),
    Text('مميزات التطبيق', textAlign: TextAlign.right, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy)),
    const SizedBox(height: 8),
    ...kAboutFeatures.map((f) => Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 7, left: 8), child: Icon(Icons.circle, size: 5, color: sage)),
        Expanded(child: Text(f, textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, height: 1.7, color: navy))),
      ]),
    )),
    const SizedBox(height: 14),
    Text('رؤيتنا', textAlign: TextAlign.right, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy)),
    const SizedBox(height: 6),
    Text(kVision, textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, height: 1.9, color: navy)),
    const SizedBox(height: 18),
    Text(kAboutTagline, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sage)),
  ]);

  /// نص طويل بعناوين مرقمة: مسافات صغيرة، والبنود القصيرة في قايمة نضيفة.
  Widget _longText(String text) {
    final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
    final widgets = <Widget>[];
    for (final raw in lines) {
      final line = raw.trim();
      // سطر التوقيع بيتكتب تحت النص كعنصر لوحده زي صفحة «عن التطبيق»، مش جزء من النص
      if (line == 'MartIQ' || line.startsWith('Smart Management')) continue;
      final isHead = RegExp(r'^[0-9]+[.]\s').hasMatch(line);
      final isTitle = line == 'سياسة الخصوصية' || line == 'شروط الاستخدام';
      final isMeta = line.startsWith('آخر تحديث');
      if (isTitle) {
        widgets.add(Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(line, textAlign: TextAlign.right, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy))));
      } else if (isMeta) {
        widgets.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(line, textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, color: muted))));
      } else if (isHead) {
        widgets.add(Padding(padding: const EdgeInsets.only(top: 10, bottom: 3), child: Text(line, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy))));
      } else if (line.length <= 60 && !line.endsWith(':')) {
        // بند قصير → قايمة بنقطة
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 6, left: 7), child: Icon(Icons.circle, size: 4, color: sage)),
            Expanded(child: Text(line, textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, height: 1.6, color: navy))),
          ]),
        ));
      } else {
        widgets.add(Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(line, textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, height: 1.7, color: navy))));
      }
    }
    widgets.add(const SizedBox(height: 18));
    widgets.add(Text(kAboutTagline, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sage)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widgets);
  }

  Widget _body(String text, {String? empty}) => Text(
    text.trim().isEmpty ? (empty ?? 'النص غير متوفر بعد — سيرسل قريب.') : text,
    style: TextStyle(fontSize: 13, height: 1.85, color: navy),
  );

  Widget _kv(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      Text(label, style: TextStyle(fontSize: 12.5, color: muted)),
      const Spacer(),
      Text(value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: navy)),
    ]),
  );

  /// بند واحد من تفاصيل التحديث: نقطة صغيرة والنص بيلف لو طويل.
  Widget _releaseLine(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 6), child: Container(width: 5, height: 5, decoration: BoxDecoration(color: muted, shape: BoxShape.circle))),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.55, color: navy))),
    ]),
  );

  Widget _wideButton(BuildContext context, String label, IconData icon, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 19, color: navy),
      label: Align(alignment: Alignment.centerRight, child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: navy))),
      style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 50), alignment: Alignment.centerRight, side: BorderSide(color: line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    ),
  );

  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(centerTitle: true, title: const Text('حول التطبيق', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), children: [
        Center(child: Image.asset('assets/app_logo.png', width: 88, height: 88)),
        const SizedBox(height: 12),
        Center(child: brandWordmark(size: 22)),
        const SizedBox(height: 6),
        Center(child: Text('الإصدار $appVersion', style: TextStyle(fontSize: 12.5, color: muted))),
        const SizedBox(height: 26),
        _wideButton(context, 'عن التطبيق', Icons.info_outline, () => _openWide(context, 'عن التطبيق', _aboutBody())),
        _wideButton(context, 'سياسة الخصوصية', Icons.privacy_tip_outlined, () => _openWide(context, 'سياسة الخصوصية', kPrivacyPolicy.trim().isEmpty ? _body(kPrivacyPolicy) : _longText(kPrivacyPolicy))),
        _wideButton(context, 'شروط الاستخدام', Icons.description_outlined, () => _openWide(context, 'شروط الاستخدام', kTermsOfUse.trim().isEmpty ? _body(kTermsOfUse) : _longText(kTermsOfUse))),
        _wideButton(context, 'الإصدار', Icons.verified_outlined, () => _openWide(context, 'الإصدار', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 4),
          _kv('الإصدار', appVersion),
          Divider(height: 1, color: line),
          _kv('آخر تحديث', appBuildDate),
          if ((kReleaseNotes[appVersion] ?? const <String>[]).isNotEmpty) ...[
            Divider(height: 1, color: line),
            const SizedBox(height: 10),
            Text('تفاصيل التحديث', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(height: 6),
            for (final item in kReleaseNotes[appVersion]!) _releaseLine(item),
          ],
        ]), fit: true)),
      ]),
    ),
  );
}

const String setupSql = """alter table public.expenses add column if not exists paid boolean not null default false;
alter table public.customers add column if not exists paid boolean not null default false;
alter table public.suppliers add column if not exists paid boolean not null default false;
create table if not exists public.notifications (id uuid primary key default gen_random_uuid(), sender_id uuid, user_id uuid, title text not null, body text not null, created_at timestamptz not null default now());
create index if not exists notifications_created_idx on public.notifications (created_at desc);
alter table public.notifications enable row level security;
drop policy if exists notifications_visible_rows on public.notifications;
create policy notifications_visible_rows on public.notifications for select using (user_id is null or user_id = auth.uid() or public.is_admin());
drop policy if exists notifications_admin_insert on public.notifications;
create policy notifications_admin_insert on public.notifications for insert with check (public.is_admin());
drop policy if exists profiles_self_insert on public.profiles;
create policy profiles_self_insert on public.profiles for insert with check (auth.uid() = user_id);
update public.profiles set is_admin = true where user_id = (select user_id from public.profiles order by created_at asc limit 1);""";

class SetupPage extends StatelessWidget {
  SetupPage({super.key});
  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: Text('إعداد التطبيق')),
    body: ListView(padding: EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('خطوة واحدة في Supabase', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
        SizedBox(height: 8),
        Text('افتح Supabase ← SQL Editor ← New query، والصق النص أدناه، واضغط Run. بعد ذلك أغلق التطبيق من التطبيقات الحديثة وأعد فتحه.', style: TextStyle(fontSize: 12.5, height: 1.6, color: navy)),
        SizedBox(height: 12),
        Container(padding: EdgeInsets.all(10), decoration: BoxDecoration(color: fieldBg, borderRadius: BorderRadius.circular(10)), child: SelectableText(setupSql, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10.5, height: 1.5, fontFamily: 'monospace'))),
        SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: setupSql));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text('تم نسخ النص')));
          },
          icon: Icon(Icons.copy, size: 16),
          label: Text('نسخ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
        )),
      ]))),
    ]),
  ));
}

/// حذف الحساب: كلمة المرور بس، وبعدها الحذف الحقيقي.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});
  @override State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final pass = TextEditingController();
  bool busy = false, hide = true;
  String? error;
  bool wrong = false;

  @override void dispose() { pass.dispose(); super.dispose(); }

  Future<void> _delete() async {
    if (busy) return;
    if (passwordHasControlChars(pass.text)) { setState(() { error = 'كلمة المرور تحتوي على حرف غير مسموح'; wrong = false; }); return; }
    setState(() { busy = true; error = null; wrong = false; });
    try {
      await AccountStore.instance.deleteMyAccount(pass.text);
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on WrongPasswordException {
      if (mounted) setState(() { wrong = true; error = 'كلمة المرور غير صحيحة'; });
    } catch (e) {
      if (mounted) setState(() { wrong = false; error = friendlyError(e); });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('حذف حسابي')),
    body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 18, 22, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Container(width: 72, height: 72, decoration: BoxDecoration(color: dangerSoft, shape: BoxShape.circle), child: Icon(Icons.person_remove_outlined, color: danger, size: 34))),
      const SizedBox(height: 14),
      Text('حذف الحساب بشكل نهائي', textAlign: TextAlign.center, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: navy)),
      const SizedBox(height: 8),
      Text('اكتب كلمة المرور الخاصة بك لتأكيد أن الحساب لك. إن كانت صحيحة، سيحذف الحساب وكل بياناته بشكل نهائي.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted, height: 1.7)),
      const SizedBox(height: 22),
      TextField(
        controller: pass,
        obscureText: hide,
        textDirection: TextDirection.ltr,
        enabled: !busy,
        decoration: InputDecoration(
          labelText: 'كلمة المرور',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility_off : Icons.visibility)),
        ),
      ),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 8, right: 4), child: Row(children: [
        Icon(wrong ? Icons.lock_outline : Icons.error_outline, color: wrong ? danger : danger, size: 16),
        const SizedBox(width: 6),
        Expanded(child: Text(error!, style: TextStyle(color: danger, fontSize: 12.5, fontWeight: FontWeight.w600))),
      ])),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: busy ? null : _delete,
        style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger, minimumSize: const Size(0, 50)),
        child: busy ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onDanger)) : const Text('حذف حسابي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      ),
      const SizedBox(height: 10),
      TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text('رجوع', style: TextStyle(color: muted))),
    ]))),
  ));
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override State<NotificationsPage> createState() => _NotificationsPageState();
}

/// كاش الإشعارات على الجهاز: الصفحة والعداد بيقروا منه، فبيشتغلوا بدون نت.
class NotifCache {
  static Future<List<Map<String, dynamic>>> all({int limit = 500}) async {
    try {
      final rows = await ShopDb.instance.db.query('notif_cache', orderBy: 'created_at DESC', limit: limit);
      return rows.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      logIt('MartIQ notif cache read: $e');
      return [];
    }
  }

  static Future<void> save(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    try {
      final b = ShopDb.instance.db.batch();
      for (final r in rows) {
        b.insert('notif_cache', {
          'id': '${r['id']}',
          'title': '${r['title'] ?? ''}',
          'body': '${r['body'] ?? ''}',
          'created_at': '${r['created_at'] ?? ''}',
          'user_id': r['user_id'] == null ? null : '${r['user_id']}',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await b.commit(noResult: true);
    } catch (e) {
      logIt('MartIQ notif cache save: $e');
    }
  }

  /// مسح إشعارات الأدمن اللي مبقاش موجود على السيرفر. اللي أصله أدمن بس (user_id فاضي) بيتلمس.
  static Future<int> sweepAdmin(Set<String> keep) async {
    try {
      final rows = await ShopDb.instance.db.query('notif_cache', columns: ['id'], where: 'user_id IS NULL');
      final gone = rows.map((r) => '${r['id']}').where((id) => !keep.contains(id)).toList();
      if (gone.isEmpty) return 0;
      final b = ShopDb.instance.db.batch();
      for (final id in gone) {
        b.delete('notif_cache', where: 'id = ?', whereArgs: [id]);
      }
      await b.commit(noResult: true);
      return gone.length;
    } catch (e) {
      logIt('MartIQ notif cache sweep: $e');
      return 0;
    }
  }

  /// سحب كامل لكل الإشعارات (بيدور على الصفحات لحد الآخر).
  /// بترجع true بس لو السحب نجح وكامل؛ أي فشل أو نقص معناه مفيش أي مسح.
  static Future<bool> sync() async {
    const pageSize = 200;
    final all = <Map<String, dynamic>>[];
    var complete = false;
    try {
      for (var page = 0; page < 50; page++) {
        final from = page * pageSize;
        final data = await Supabase.instance.client
            .from('notifications')
            .select()
            .order('created_at', ascending: false)
            .order('id')
            .range(from, from + pageSize - 1);
        final list = (data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        all.addAll(list);
        if (list.length < pageSize) { complete = true; break; }
      }
    } catch (e) {
      logIt('MartIQ notifications sync: $e');
      return false;
    }
    if (!complete) return false; // مفيش تأكيد إن القايمة كاملة: مبنمسحش حاجة
    await save(all);
    await sweepAdmin(all.map((r) => '${r['id']}').toSet());
    return true;
  }
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  bool offline = false;
  bool sending = false;
  String? error;
  List<Map<String, dynamic>> local = [];
  final title = TextEditingController();
  final body = TextEditingController();

  @override void initState() { super.initState(); load(); }
  @override void dispose() { title.dispose(); body.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    local = await LocalAlerts.instance.items();
    await LocalAlerts.instance.markAllRead(); // شافها خلاص: مفيش عداد تاني عليها
    // ١) من الكاش على طول: الصفحة بتفتح وبتعرض اللي محفوظ على الجهاز حتى بدون نت
    final cached = await NotifCache.all();
    if (mounted) setState(() { rows = cached; loading = false; });
    // ٢) بعدين المزامنة. لو فشلت أو جت ناقصة: مفيش أي مسح، وبتبان حالة هادية مش خطأ
    final ok = await NotifCache.sync();
    final fresh = await NotifCache.all();
    if (!mounted) return;
    setState(() { rows = fresh; loading = false; offline = !ok; error = null; });
    if (ok) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(accountScopedKey('notif_seen_at'), fresh.isEmpty ? '' : '${fresh.first['created_at']}');
      } catch (e) {
        logIt('MartIQ notif seen: $e');
      }
    }
  }

  /// حذف إشعار واحد لكل المستخدمين — للأدمن بس.
  Future<void> _deleteNotification(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: const Text('حذف الإشعار'),
      content: const Text('سيحذف هذا الإشعار بشكل نهائي لكل المستخدمين. هل تريد المتابعة؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('احذف'))],
    ));
    if (ok != true) return;
    try {
      await Supabase.instance.client.from('notifications').delete().eq('id', '${r['id']}');
      if (!mounted) return;
      setState(() => rows = rows.where((x) => '${x['id']}' != '${r['id']}').toList());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم حذف الإشعار لكل المستخدمين')));
    } catch (e) {
      logIt('MartIQ notification delete: $e');
      if (mounted) setState(() => error = 'تعذر حذف الإشعار، حاول بعد قليل');
    }
  }

  /// حذف إشعاراتي: بيمسح إشعارات الجهاز بتاعت الحساب ده بس.
  /// إشعارات الأدمن العامة بتفضل زي ما هي (بتتحذف واحد واحد زي قبل كده).
  Future<void> _clearMine() async {
    try {
      final mine = await LocalAlerts.instance.items();
      if (!mounted) return;
      if (mine.isEmpty) {
        // مفيش حاجة تتحذف: رسالة حالة، مش رسالة نجاح
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 1), content: Text('لا توجد إشعارات')));
        return;
      }
      await LocalAlerts.instance.clearAll();
      if (!mounted) return;
      setState(() => local = []);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 1), content: Text('تم حذف إشعاراتك')));
    } catch (e) {
      logIt('MartIQ clear my notifications: $e');
      if (mounted) setState(() => error = 'تعذر حذف الإشعارات، حاول بعد قليل');
    }
  }

  Future<void> send() async {
    final t = title.text.trim();
    final b = body.text.trim();
    if (t.isEmpty || b.isEmpty) { setState(() => error = 'اكتب عنوان ونص الإشعار'); return; }
    setState(() { sending = true; error = null; });
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      await Supabase.instance.client.from('notifications').insert({'sender_id': uid, 'user_id': null, 'title': t, 'body': b});
      title.clear(); body.clear();
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم إرسال الإشعار لكل المستخدمين')));
    } catch (e) {
      logIt('MartIQ notification send: $e');
      if (mounted) setState(() => error = 'تعذر إرسال الإشعار، حاول بعد قليل');
    } finally { if (mounted) setState(() => sending = false); }
  }

  @override Widget build(BuildContext context) {
    final admin = AccountStore.instance.isAdmin;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: Text('الإشعارات'), actions: [
        IconButton(tooltip: 'تحديث', icon: Icon(Icons.refresh), onPressed: load),
        // حذف إشعاراتي أنا بس — لكل المستخدمين، وللأدمن كمان
        IconButton(tooltip: 'حذف إشعاراتي', icon: Icon(Icons.delete_sweep_outlined), onPressed: _clearMine),
      ]),
      body: RefreshIndicator(onRefresh: load, child: ListView(padding: EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
        // حالة الاتصال فوق القايمة كلها: سطر حالة، مش عنصر جوه الإشعارات
        if (offline) Padding(padding: const EdgeInsets.only(bottom: 12), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: softFill, borderRadius: BorderRadius.circular(10)), child: Row(children: [
          Icon(Icons.cloud_off_rounded, size: 16, color: muted), const SizedBox(width: 6),
          Expanded(child: Text('بدون اتصال: بتشوف آخر إشعارات محفوظة على الجهاز، وهتتحدث أول ما يرجع النت.', style: TextStyle(fontSize: 12, color: navy, height: 1.5))),
        ]))),
        if (admin) Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Icon(Icons.campaign_outlined, size: 18, color: sage), SizedBox(width: 8), Text('إرسال إشعار لكل المستخدمين', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5))]),
          SizedBox(height: 12),
          TextField(controller: title, decoration: InputDecoration(hintText: 'العنوان')),
          SizedBox(height: 8),
          TextField(controller: body, maxLines: 3, decoration: InputDecoration(hintText: 'نص الإشعار')),
          SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: sending ? null : send, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12)), child: Text(sending ? 'جاري الإرسال…' : 'إرسال', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)))),
        ]))),
        if (admin) SizedBox(height: 12),
        ...local.map((a) {
          final at = DateTime.tryParse('${a['at']}');
          final q = numOf(a['qty']);
          return Card(elevation: 0, color: card, margin: const EdgeInsets.only(bottom: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.inventory_2_outlined, size: 18, color: warnInk),
              const SizedBox(width: 6),
              Expanded(child: Text('المخزون على وشك النفاد', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14))),
              if (at != null) Text(DateFormat('yyyy/MM/dd HH:mm').format(at.toLocal()), style: TextStyle(fontSize: 11, color: muted)),
            ]),
            const SizedBox(height: 6),
            Text(q <= 0 ? '«${a['name']}» نفد تمامًا. يجب توريده من جديد.' : 'المتبقي ${money.format(q)} من «${a['name']}». اطلب المزيد قبل أن ينفد.', style: TextStyle(fontSize: 13, height: 1.5, color: navy)),
          ])));
        }),
        if (error != null) Padding(padding: EdgeInsets.only(bottom: 10), child: Container(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: danger.withValues(alpha: .1), borderRadius: BorderRadius.circular(10)), child: Text(error!, style: TextStyle(fontSize: 12.5, color: navy)))),
        if (loading && rows.isEmpty) Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
        else if (rows.isEmpty) Padding(padding: EdgeInsets.all(30), child: Center(child: Text(offline ? 'لا توجد إشعارات محفوظة على الجهاز' : 'لا توجد إشعارات بعد', style: TextStyle(color: muted))))
        else ...rows.map((r) {
          final created = DateTime.tryParse('${r['created_at']}');
          return Card(elevation: 0, color: card, margin: EdgeInsets.only(bottom: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), child: Padding(padding: EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${r['title']}', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14))), if (created != null) Text(DateFormat('yyyy/MM/dd HH:mm').format(created.toLocal()), style: TextStyle(color: muted, fontSize: 11)), if (admin) Padding(padding: const EdgeInsets.only(right: 6), child: InkWell(borderRadius: BorderRadius.circular(8), onTap: () => _deleteNotification(r), child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 17, color: danger))))]),
            SizedBox(height: 6),
            Text('${r['body']}', style: TextStyle(fontSize: 13, height: 1.5, color: navy)),
          ])));
        }),
      ])),
    ));
  }
}

/// حذف كل بيانات المحل (محلي + سحابة) مع الحفاظ على الحساب. مش بضغطة واحدة.
class WipeDataPage extends StatefulWidget {
  const WipeDataPage({super.key});
  @override State<WipeDataPage> createState() => _WipeDataPageState();
}

class _WipeDataPageState extends State<WipeDataPage> {
  final pass = TextEditingController();
  bool busy = false;
  bool done = false;
  String? error;
  int _step = 0;
  int _total = 0;
  String _stepLabel = '';
  double get _ratio => _total <= 0 ? 0 : (_step / _total).clamp(0.0, 1.0).toDouble();
  void _setStep(int step, String label) {
    if (!mounted) return;
    setState(() { _step = step; _stepLabel = label; });
  }
  /// جداول لسه فيها صفوف على السيرفر بعد الحذف (تحت حسابات تانية) — بتظهر كملاحظة، مش كمنع
  List<String>? cloudNote;

  @override void dispose() { pass.dispose(); super.dispose(); }

  bool get _canDelete => pass.text.trim().isNotEmpty && !busy && !done;

  Future<void> _wipe() async {
    if (!_canDelete) return;
    // خطوات التقدّم الحقيقية: مسح كل جدول محلي + حذف السحابة + التحقق من كل جدول سحابي
    setState(() {
      busy = true;
      error = null;
      _step = 0;
      _total = kSyncTables.length + 2 + 1 + kSyncTables.length;
      _stepLabel = 'جارٍ التحقق من كلمة المرور…';
    });
    // كلمة المرور بتتحقق من السيرفر الأول — مفيش حذف بكلمة غلط.
    // التحقق ده ما بيعملش جلسة جديدة: signInWithPassword كان بيسقط الجلسة الحالية
    // (قاعدة الجلسة الواحدة) فالمستخدم كان بيلاقي نفسه مسجّل خروج بعد المسح.
    try {
      final email = Supabase.instance.client.auth.currentUser?.email ?? '';
      if (email.isEmpty) throw Exception('no session');
      Object? check;
      try {
        check = await Supabase.instance.client
            .rpc('verify_my_password', params: {'p_password': pass.text})
            .timeout(const Duration(seconds: 20));
      } catch (e) {
        final m = '$e';
        final missing = m.contains('Could not find the function') || m.contains('does not exist') || m.contains('verify_my_password');
        if (!missing) rethrow;
        // سيرفر قديم من غير الدالة: نفس التحقق القديم، والجلسة بتتجدد ويفضل داخل
        logIt('MartIQ wipe: verify_my_password missing, falling back to sign-in');
        await Supabase.instance.client.auth
            .signInWithPassword(email: email, password: pass.text)
            .timeout(const Duration(seconds: 20));
        check = true;
      }
      if (check != true) throw Exception('wrong password');
    } catch (e) {
      logIt('MartIQ wipe password check: $e');
      if (mounted) {
        final raw = '$e';
        final srv = serverMessageOf(e);
        setState(() {
          busy = false;
          // رسالة السيرفر بتتعرض زي ما هي (مثلاً حد المحاولات) بدل «كلمة المرور غير صحيحة» دايمًا
          error = raw.contains('no session')
            ? 'يجب أن تكون مسجلًا للدخول عبر الإنترنت لتأكيد كلمة المرور. لم يُحذف شيء.'
            : srv.isNotEmpty
                ? '$srv لم يُحذف شيء.'
                : 'كلمة المرور غير صحيحة، ولم يحذف شيء.';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() { busy = true; error = null; });
    // ٠) وقف المزامنة والرفع، واستنى أي مزامنة شغالة تخلص قبل أي مسح
    SyncService.paused = true;
    await SyncService.stopForDbSwitch();
    // ١) امسح الجهاز الأول: الجداول والطابور وعلامات المزامنة.
    // كده مفيش أي صف محلي ممكن يترفع تاني بعد المسح.
    _setStep(0, 'جارٍ مسح بيانات الجهاز…');
    try {
      final wiped = await ShopDb.instance.wipeAllData(onProgress: (done, total, label) {
        _setStep(done, 'جارٍ مسح $label');
      });
      await ShopDb.instance.clearSyncMarkers();
      AccountStore.instance.bumpRevision();
      bumpDataRevision();
      refreshTick.value++;
      logIt('MartIQ wipe local counts: $wiped');
    } catch (e) {
      logIt('MartIQ wipe local: $e');
      SyncService.paused = false;
      final dbClosed = SyncService.isDatabaseClosed(e);
      if (mounted) {
        setState(() {
          busy = false;
          error = dbClosed
            ? 'كانت قاعدة البيانات مقفلة أثناء المسح، فلم يتغيّر أي شيء. اضغط «حذف البيانات» مرة أخرى.'
            : 'تعذر مسح بيانات الجهاز، ولم يتغير شيء. حاول مرة أخرى.';
        });
      }
      return;
    }
    // ٢) بعد ما الجهاز بقى فاضي: امسح السحابة
    _setStep(kSyncTables.length + 2, 'جارٍ حذف نسخة السحابة…');
    try {
      if (!cloudReady) throw Exception('offline');
      await Supabase.instance.client.rpc('profiles_delete_my_data').timeout(const Duration(seconds: 25));
    } catch (e) {
      logIt('MartIQ wipe cloud: $e');
      final msg = '$e';
      final missing = msg.contains('profiles_delete_my_data') || msg.contains('does not exist') || msg.contains('Could not find the function');
      // الحذف ما اكتملش: نرجّع البيانات من السحابة على طول — يا كله يا مفيش حاجة
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(accountScopedKey('pending_full_pull'), true);
      } catch (_) {}
      SyncService.paused = false;
      unawaited(SyncService.syncNow());
      if (mounted) {
        setState(() {
          busy = false;
          error = missing
            ? 'لم يكتمل الحذف (حذف السحابة غير مفعّل على الحساب). جاري إرجاع بياناتك من السحابة، ولم يُحذف أي شيءجة اتمسحت نهائيًا.'
            : (msg == 'Exception: offline'
                ? 'تحتاج اتصالًا بالإنترنت لحذف نسخة السحابة. جاري إرجاع بياناتك من السحابة، ولم يُحذف أي شيءنهائيًا.'
                : 'تعذر حذف نسخة السحابة. جاري إرجاع بياناتك من السحابة، ولم يُحذف أي شيء نهائيًا.');
        });
      }
      return;
    }
    // ٣) تأكيد أخير على السحابة: بنعدّ نفس جداول البيانات اللي الحذف بيمسحها وبس.
    final cloudLeft = <String>[];
    var verified = kSyncTables.length + 2 + 1;
    try {
      for (final tb in kSyncTables) {
        _setStep(verified, 'جارٍ التحقق من ${tableLabelAr(tb)}');
        final res = await Supabase.instance.client.from(tb).select('id').limit(1).timeout(const Duration(seconds: 12));
        if ((res as List).isNotEmpty) cloudLeft.add(tb);
        verified++;
        _setStep(verified, 'جارٍ التحقق من ${tableLabelAr(tb)}');
      }
    } catch (e) {
      logIt('MartIQ wipe cloud check: $e');
    }
    logIt('MartIQ wipe cloud leftover: ${cloudLeft.join(",")}');
    // ٤) خلص الحذف والمستخدم بيفضل داخل بحسابه: شاشة فاضية جاهزة للاستيراد
    SyncService.paused = false;
    if (mounted) {
      setState(() {
        _step = _total;
        _stepLabel = 'حُذفت بيانات المحل';
        busy = false;
        done = true;
        cloudNote = cloudLeft.isEmpty ? null : cloudLeft;
      });
    }
  }

  Widget _bullet(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 6, left: 6), child: Icon(Icons.circle, size: 6, color: danger)),
      Expanded(child: Text(t, style: TextStyle(fontSize: 13.5, height: 1.6, color: navy))),
    ]),
  );

  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('حذف بيانات المحل')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 20), children: [
        if (done) ...[
          Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)), child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(Icons.check_circle_outline, size: 42, color: sage),
            const SizedBox(height: 10),
            Text('تم حذف كل بيانات المحل', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(height: 8),
            Text('تم حذف المنتجات والمبيعات والمردودات والمصروفات وحسابات العملاء والموردين من الجهاز ومن السحابة. حسابك نفسه ما زال موجود.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.7, color: muted)),
            if (cloudNote != null) ...[
              const SizedBox(height: 10),
              Text('ملاحظة: توجد بيانات لم تُحذف بعد على الخادم من جهازك (${cloudNote!.length == 1 ? 'جدول واحد' : '${cloudNote!.length} جداول'}). اضغط «مزامنة الآن» من القائمة، وإن بقيت بعدها فأعد محاولة الحذف.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.6, color: danger)),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(context), style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 46)), child: const Text('تمام')),
          ]))),
        ] else if (busy) ...[
          Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)), child: Padding(padding: const EdgeInsets.fromLTRB(18, 24, 18, 20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: SizedBox(width: 136, height: 136, child: Stack(alignment: Alignment.center, children: [
              SizedBox(width: 136, height: 136, child: CircularProgressIndicator(value: _ratio, strokeWidth: 10, backgroundColor: line, valueColor: AlwaysStoppedAnimation<Color>(brandFill))),
              Text('${(_ratio * 100).round()}٪', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: navy)),
            ]))),
            const SizedBox(height: 18),
            Text(_stepLabel, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: navy)),
            const SizedBox(height: 6),
            Text('$_step من $_total خطوة', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted)),
            const SizedBox(height: 16),
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), decoration: BoxDecoration(color: brandFill.withValues(alpha: .09), borderRadius: BorderRadius.circular(10)), child: Text('لا يمكن إلغاء الحذف. تستمر العملية حتى ١٠٠٪ — أبقِ التطبيق مفتوحًا.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: navy))),
          ]))),
        ] else ...[
          Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: danger.withValues(alpha: .45))), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Icon(Icons.warning_amber_rounded, color: danger, size: 22), const SizedBox(width: 8), Expanded(child: Text('لا يمكن التراجع عن هذه الخطوة', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: danger)))]),
            const SizedBox(height: 12),
            Text('سيتم حذف كل شيء في المحل بشكل نهائي:', style: TextStyle(fontSize: 13.5, height: 1.6, color: navy)),
            const SizedBox(height: 8),
            _bullet('كل الأصناف والمخزون'),
            _bullet('كل المبيعات والمشتريات'),
            _bullet('كل المردودات'),
            _bullet('كل المصروفات'),
            _bullet('حسابات العملاء والموردين'),
            _bullet('تقارير المحل'),
            const SizedBox(height: 6),
            Text('الحساب نفسه يبقى كما هو، ويمكنك البدء من جديد. يتم الحذف من الجهاز ومن السحابة.', style: TextStyle(fontSize: 12.5, height: 1.7, color: muted)),
          ]))),
          const SizedBox(height: 12),
          Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('للتأكيد اكتب كلمة المرور الخاصة بحسابك', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: navy)),
            const SizedBox(height: 4),
            Text('لا يُحذف الحساب، بل البيانات فقط.', style: TextStyle(fontSize: 12, height: 1.6, color: muted)),
            const SizedBox(height: 10),
            TextField(controller: pass, obscureText: true, enabled: !busy, textInputAction: TextInputAction.done, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'كلمة المرور', prefixIcon: Icon(Icons.lock_outline))),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _canDelete ? _wipe : null,
              style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger, disabledBackgroundColor: danger.withValues(alpha: .35), disabledForegroundColor: onDanger, minimumSize: const Size(0, 50)),
              child: busy
                ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: onDanger))
                : const Text('حذف كل البيانات بشكل نهائي', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]))),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: danger.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)), child: Text(error!, style: TextStyle(fontSize: 12.5, height: 1.6, color: danger)))),
        ],
      ]),
    ),
  );
}

/// «الإعدادات» بقت مدخل لثلاث صفحات: الحساب، النسخ الاحتياطي، مظهر التطبيق.
/// كود الجهاز: حرفان لاتين كبيران بيبدا بيهم رقم الأوردر الجديد (AB-10001).
class SettingsPage extends StatelessWidget {
  final Future<void> Function() onBackup;
  final Future<void> Function() onRestore;
  final Future<void> Function() onSignOut;
  final Future<void> Function()? onDeleteAccount;
  const SettingsPage({super.key, required this.onBackup, required this.onRestore, required this.onSignOut, this.onDeleteAccount});

  Widget _entry(BuildContext context, IconData icon, String title, String subtitle, Widget page) => Card(
    elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: softFill, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 21, color: sage)),
      title: Text(title, style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
      subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle, style: TextStyle(color: muted, fontSize: 11.5))),
      trailing: Icon(Icons.chevron_left, color: muted),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
    ),
  );

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('الإعدادات')),
    body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
      _entry(context, Icons.person_outline, 'الحساب', 'الاسم، البريد الإلكتروني، كلمة المرور، الجلسات', AccountSettingsPage(onSignOut: onSignOut, onDeleteAccount: onDeleteAccount)),
      const SizedBox(height: 12),
      _entry(context, Icons.inventory_outlined, 'البيانات والاستعادة', 'نسخ واستعادة وحذف البيانات', BackupSettingsPage(onBackup: onBackup, onRestore: onRestore)),
      const SizedBox(height: 12),
      _entry(context, Icons.tune_outlined, 'التخصيص', 'مظهر التطبيق والعملة', const AppearanceSettingsPage()),
      const SizedBox(height: 12),
      const SizedBox(height: 12),
      _entry(context, Icons.sync_problem_outlined, 'عمليات لم تتزامن', 'عمليات تم رفضها أثناء المزامنة وتحتاج مراجعة', const UnsyncedPage()),
    ]),
  ));
}

/// صفحة النسخ الاحتياطي: نفس الزرين اللي كانوا في الإعدادات بالظبط.
/// تنزيل ملفات الأرشيف الشهرية من حساب المستخدم وضمها للبيانات المحلية.
class ArchiveImportPage extends StatefulWidget {
  const ArchiveImportPage({super.key});
  @override State<ArchiveImportPage> createState() => _ArchiveImportPageState();
}

class _ArchiveImportPageState extends State<ArchiveImportPage> {
  bool loading = true;
  bool busy = false;
  String error = '';
  double progress = 0;
  String status = '';
  List<String> months = const [];
  String result = '';

  @override void initState() { super.initState(); _load(); }

  /// قائمة الشهور المتاحة للمستخدم من bucket الأرشيف.
  Future<void> _load() async {
    setState(() { loading = true; error = ''; result = ''; });
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid == null) throw Exception('لازم تسجل الدخول الأول');
      final list = await client.storage.from('martiq-archive').list(path: uid);
      final found = <String>[];
      for (final f in list) {
        final n = f.name;
        if (n.endsWith('.json.gz')) found.add(n.substring(0, n.length - 8));
      }
      found.sort();
      if (mounted) setState(() { months = found; loading = false; });
    } catch (e) {
      logIt('MartIQ archive list: $e');
      if (mounted) setState(() { error = friendlyError(e); loading = false; });
    }
  }

  Future<void> _import() async {
    if (busy || months.isEmpty) return;
    setState(() { busy = true; progress = 0; status = 'تنزيل الملفات'; error = ''; result = ''; });
    final total = <String, int>{};
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid == null) throw Exception('لازم تسجل الدخول الأول');
      var i = 0;
      for (final period in months) {
        // الترتيب الأقدم للأحدث (months متّرتبة تصاعديًا)
        final bytes = await client.storage.from('martiq-archive').download('$uid/$period.json.gz');
        final text = utf8.decode(gzip.decode(bytes));
        final data = jsonDecode(text);
        if (data is! Map) throw Exception('ملف الأرشيف غير صالح أو غير متوافق');
        if (mounted) setState(() => status = 'ضم بيانات $period');
        final counts = await ShopDb.instance.importArchive(Map<String, dynamic>.from(data),
            onProgress: (p) { if (mounted) setState(() => progress = (i + p) / months.length); });
        counts.forEach((k, v) => total[k] = (total[k] ?? 0) + v);
        i++;
      }
      AccountStore.instance.bumpRevision();
      if (mounted) {
        setState(() {
          busy = false; progress = 1; status = 'تم';
          final parts = total.entries.where((e) => e.value > 0).map((e) => '${_arTable(e.key)}: ${e.value}').toList();
          result = parts.isEmpty ? 'لا توجد صفوف جديدة' : 'تم تنزيل ${months.length} ملف · ${parts.join(' · ')}';
        });
      }
    } catch (e) {
      logIt('MartIQ archive import: $e');
      if (mounted) setState(() { busy = false; error = friendlyError(e); });
    }
  }

  static String _arTable(String t) => switch (t) {
    'sales' => 'مبيعات',
    'stock_moves' => 'حركات مخزون',
    'returns' => 'مرتجعات',
    'expenses' => 'مصروفات',
    _ => t,
  };

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('تنزيل الأرشيف')),
    body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
      if (loading) const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator())),
      if (!loading && error.isNotEmpty) Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(error, style: TextStyle(color: navy, fontSize: 13.5, height: 1.7)),
        const SizedBox(height: 10),
        FilledButton(onPressed: _load, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand), child: const Text('أعد المحاولة')),
      ]))),
      if (!loading && error.isEmpty && months.isEmpty) Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.all(14), child: Text('لا توجد ملفات أرشيف على حسابك حتى الآن.', style: TextStyle(color: navy, fontSize: 13.5, height: 1.7)))),
      if (!loading && months.isNotEmpty) Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('متاح ${months.length} ملف', style: TextStyle(color: navy, fontSize: 14.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(months.join(' · '), style: TextStyle(color: muted, fontSize: 12, height: 1.6)),
        const SizedBox(height: 12),
        if (busy) Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LinearProgressIndicator(value: progress <= 0 ? null : progress, backgroundColor: softFill, color: sage),
          const SizedBox(height: 8),
          Text(status, style: TextStyle(color: muted, fontSize: 12)),
        ]) else FilledButton(onPressed: _import, style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand), child: const Text('نزّل وضم')),
        if (result.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
          Icon(Icons.check_circle, color: sage, size: 18), const SizedBox(width: 6),
          Expanded(child: Text(result, style: TextStyle(color: navy, fontSize: 12.5, height: 1.6))),
        ])),
      ]))),
      const SizedBox(height: 12),
      Text('يحتوي الأرشيف على الأشهر الأقدم من ٩٠ يومًا. بياناتك الحالية على الجهاز لا تتأثر، والصفوف المكررة تُحدَّث ولا تتكرر.', style: TextStyle(color: muted, fontSize: 11.5, height: 1.7)),
    ]),
  ));
}

class BackupSettingsPage extends StatelessWidget {
  final Future<void> Function() onBackup;
  final Future<void> Function() onRestore;
  const BackupSettingsPage({super.key, required this.onBackup, required this.onRestore});
  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('البيانات والاستعادة')),
    body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(Icons.save_alt, color: sage),
        title: Text('نسخ', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text('حفظ نسخة احتياطية من المنتجات والمبيعات والمشتريات في ملف', style: TextStyle(color: muted, fontSize: 11.5))),
        trailing: Icon(Icons.chevron_left, color: muted),
        onTap: onBackup,
      )),
      const SizedBox(height: 12),
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(Icons.restore, color: sage),
        title: Text('استعادة', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text('استبدال البيانات الحالية من ملف سابق', style: TextStyle(color: muted, fontSize: 11.5))),
        trailing: Icon(Icons.chevron_left, color: muted),
        onTap: onRestore,
      )),
      const SizedBox(height: 12),
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(Icons.cleaning_services_outlined, color: sage),
        title: Text('تنظيف الأصناف القديمة', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text('حذف الأصناف التي لا يتكوّن كودها من ٤ أرقام مع حركات المخزون الخاصة بها، بعد نسخة احتياطية', style: TextStyle(color: muted, fontSize: 11.5))),
        trailing: Icon(Icons.chevron_left, color: muted),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OldCodesCleanupPage())),
      )),
      const SizedBox(height: 12),
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(Icons.cloud_upload_outlined, color: sage),
        title: Text('إعادة رفع كل البيانات للسحابة', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text('يرفع كل ما على الجهاز من جديد — يفيد لو المزامنة قالت «رفع 0» والسحابة فاضية', style: TextStyle(color: muted, fontSize: 11.5))),
        trailing: Icon(Icons.chevron_left, color: muted),
        onTap: () async {
          final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
            backgroundColor: card,
            titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
            contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.7),
            title: const Text('إعادة رفع كل البيانات'),
            content: const Text('سيُرفع كل الصفوف الموجودة على الجهاز إلى السحابة من جديد، وتحتاج اتصالًا بالإنترنت. البيانات على الجهاز مش هتتغير.', style: TextStyle(fontSize: 13.5, height: 1.7)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand), child: const Text('ابدأ الرفع')),
            ],
          ));
          if (ok != true) return;
          final n = await DeltaSync.instance.forceFullUpload();
          final err = await SyncService.syncNow();
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 4),
            content: Text(err == null ? 'تم رفع $n صف من الجهاز' : err.split('\n').first),
          ));
        },
      )),
      const SizedBox(height: 12),
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(Icons.cloud_download_outlined, color: sage),
        title: Text('تنزيل الأرشيف', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text('تنزيل بيانات الشهور القديمة من حسابك وضمها للتطبيق', style: TextStyle(color: muted, fontSize: 11.5))),
        trailing: Icon(Icons.chevron_left, color: muted),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ArchiveImportPage())),
      )),
      const SizedBox(height: 12),
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(Icons.delete_forever, color: danger),
        title: Text('حذف بيانات المحل', style: TextStyle(color: danger, fontWeight: FontWeight.w800, fontSize: 14.5)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 2), child: Text('مسح بيانات المحل من الجهاز ومن السحابة، والحساب يفضل كما هو', style: TextStyle(color: muted, fontSize: 11.5))),
        trailing: Icon(Icons.chevron_left, color: muted),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WipeDataPage())),
      )),
    ]),
  ));
}

/// تنظيف مرة واحدة: يمسح الأصناف اللي كودها مش ٤ أرقام وحركات المخزون بتاعتها،
/// بعد نسخة احتياطية كاملة، وبعدها كل خانات الكود بتبقى ٤ أرقام.
class OldCodesCleanupPage extends StatefulWidget {
  const OldCodesCleanupPage({super.key});
  @override State<OldCodesCleanupPage> createState() => _OldCodesCleanupPageState();
}

class _OldCodesCleanupPageState extends State<OldCodesCleanupPage> {
  bool loading = true;
  bool busy = false;
  String error = '';
  String backupName = '';
  File? backupFile;
  int products = 0, moves = 0;
  int doneProducts = 0, doneMoves = 0;
  bool done = false;

  @override void initState() { super.initState(); _load(); }

  /// الصفحة بتشتغل على ملف الحساب الحالي بس — مش على ملف حساب تاني مفتوح
  bool get _dbBelongsHere {
    final key = AccountStore.instance.sessionKey.trim().toLowerCase();
    return key.isNotEmpty && ShopDb.instance.ownerKey == key;
  }

  Future<void> _load() async {
    if (!_dbBelongsHere) {
      if (mounted) setState(() { loading = false; error = 'البيانات المعروضة لا تنتمي إلى الحساب الحالي. سجّل الدخول من جديد.'; });
      return;
    }
    try {
      final c = await ShopDb.instance.oldCodeCounts();
      if (mounted) setState(() { products = c['products'] ?? 0; moves = c['moves'] ?? 0; loading = false; });
    } catch (e) {
      logIt('MartIQ cleanup counts: $e');
      if (mounted) setState(() { loading = false; error = 'تعذر قراءة الأرقام، حاول مرة أخرى.'; });
    }
  }

  Future<void> _run() async {
    if (busy) return;
    if (!_dbBelongsHere) {
      setState(() => error = 'البيانات المعروضة لا تنتمي إلى الحساب الحالي. سجّل الدخول من جديد.');
      return;
    }
    if (AccountStore.instance.inviteBlocked) {
      setState(() => error = 'فعّل حسابك للمتابعة');
      return;
    }
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: const Text('تأكيد التنظيف'),
      content: Text('سيُحذف $products صنف و$moves حركة مخزون. ستُعمل نسخة احتياطية كاملة أولًا. هل تريد المتابعة؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('نفّذ'))],
    ));
    if (ok != true) return;
    setState(() { busy = true; error = ''; });
    // ١) النسخة الاحتياطية الأول — من غيرها مفيش حذف
    try {
      final data = await ShopDb.instance.makeBackup(shopName: AccountStore.instance.account?.shopName ?? 'MartIQ');
      final dir = await getApplicationDocumentsDirectory();
      final name = 'MartIQ_backup_before_cleanup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';
      final file = File(p.join(dir.path, name));
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
      if (!await file.exists() || await file.length() == 0) throw Exception('empty backup');
      backupFile = file;
      backupName = name;
      // المشاركة قبل الحذف: النسخة تطلع بره التطبيق مش في مستنداته بس
      try {
        await Share.shareXFiles([XFile(file.path)],
            text: 'نسخة احتياطية من بيانات MartIQ قبل تنظيف الأكواد القديمة');
      } catch (e) {
        logIt('MartIQ cleanup backup share: $e');
      }
    } catch (e) {
      logIt('MartIQ cleanup backup: $e');
      if (mounted) setState(() { busy = false; error = 'تعذر عمل النسخة الاحتياطية، ولم يتم حذف أي شيء.'; });
      return;
    }
    // ٢) الحذف
    try {
      final res = await ShopDb.instance.deleteOldCodeRows();
      await setCodes4Only(true);
      SyncService.syncNow();
      if (mounted) setState(() {
        busy = false; done = true;
        doneProducts = res['products'] ?? 0;
        doneMoves = res['moves'] ?? 0;
      });
    } catch (e) {
      logIt('MartIQ cleanup delete: $e');
      if (mounted) setState(() { busy = false; error = 'تم إنشاء النسخة الاحتياطية، لكن الحذف لم يكتمل. أعد المحاولة.'; });
    }
  }

  Widget _line(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: TextStyle(fontSize: 13, height: 1.7, color: navy)));

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('تنظيف الأكواد القديمة')),
    body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
      if (loading) const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator())),
      if (!loading && done) Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Icon(Icons.check_circle_outline, size: 40, color: sage),
        const SizedBox(height: 8),
        Text('تم التنظيف', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy)),
        const SizedBox(height: 8),
        Text('تم حذف $doneProducts صنف و$doneMoves حركة مخزون. من الآن كل الأكواد ٤ أرقام.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.7, color: muted)),
        const SizedBox(height: 10),
        Text('النسخة الاحتياطية: $backupName', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.6, color: muted)),
        const SizedBox(height: 12),
        if (backupFile != null) FilledButton(onPressed: () => Share.shareXFiles([XFile(backupFile!.path)], text: 'نسخة احتياطية من بيانات MartIQ قبل التنظيف'), style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand, minimumSize: const Size(0, 46)), child: const Text('مشاركة النسخة الاحتياطية')),
      ]))),
      if (!loading && !done) ...[
        Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ما سيحدث', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy)),
          const SizedBox(height: 10),
          _line('• تُعمل نسخة احتياطية كاملة أولًا، وإن لم تُعمل فلن يكتمل الحذف.'),
          _line('• تُحذف الأصناف التي كودها ليس ٤ أرقام، ومعها حركات المخزون الخاصة بها.'),
          _line('• يتم الحذف من الجهاز ومن السحابة، ولا يمكن التراجع عنه.'),
          _line('• المبيعات والمردودات لا تتأثر — أرقامها محفوظة كما هي.'),
          _line('• بعد ذلك كل خانات الكود تقبل ٤ أرقام فقط.'),
          const SizedBox(height: 10),
          Text('أصناف: $products · حركات مخزون: $moves', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: danger)),
        ]))),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: busy ? null : _run,
          style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger, minimumSize: const Size(0, 50)),
          child: busy ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: onDanger)) : const Text('ابدأ التنظيف', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: danger.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)), child: Text(error, style: TextStyle(fontSize: 12.5, height: 1.6, color: danger)))),
      ],
    ]),
  ));
}

/// صفحة المظهر: نفس التبديل اللي كان موجود، بالكلام اللي المستخدم قاله.
/// صفحة العملة: كارت لكل عملة، الاسم الكامل والرمز، والمختارة عليها علامة صح.
class CurrencyPage extends StatelessWidget {
  const CurrencyPage({super.key});
  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تغيير العملة')),
      body: ValueListenableBuilder<String>(
        valueListenable: currencySymbol,
        builder: (_, current, __) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
          itemCount: kCurrencies.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final c = kCurrencies[i];
            final selected = c[0] == current;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setCurrencySymbol(c[0]),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: selected ? sage.withValues(alpha: .12) : card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: selected ? sage : lineColor, width: selected ? 1.4 : 1),
                ),
                child: Row(children: [
                  Expanded(child: Text(c[1], style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: navy))),
                  Text(c[0], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: selected ? sage : muted)),
                  const SizedBox(width: 10),
                  Icon(selected ? Icons.check_circle : Icons.circle_outlined, size: 20, color: selected ? sage : muted),
                ]),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class AppearanceSettingsPage extends StatefulWidget {
  const AppearanceSettingsPage({super.key});
  @override State<AppearanceSettingsPage> createState() => _AppearanceSettingsPageState();
}

class _AppearanceSettingsPageState extends State<AppearanceSettingsPage> {
  ThemeMode mode = ThemeMode.system;
  @override void initState() { super.initState(); mode = appThemeMode.value; appThemeMode.addListener(_tick); }
  @override void dispose() { appThemeMode.removeListener(_tick); super.dispose(); }
  void _tick() { if (mounted) setState(() => mode = appThemeMode.value); }

  Future<void> _set(ThemeMode value) async {
    setState(() => mode = value);
    appThemeMode.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('theme_mode'), themeModeValue(value));
    } catch (e) {
      logIt('MartIQ theme mode: $e');
    }
  }

  Widget _option(String label, ThemeMode value, IconData icon) {
    final selected = mode == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _set(value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(color: selected ? brandFill : fieldBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: selected ? brandFill : lineColor)),
          child: Row(children: [
            Icon(icon, size: 19, color: selected ? onBrand : navy),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: selected ? onBrand : navy))),
            if (selected) Icon(Icons.check_circle, size: 19, color: onBrand),
          ]),
        ),
      ),
    );
  }

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('التخصيص')),
    body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 20), children: [
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [
          Icon(Icons.palette_outlined, size: 18, color: sage),
          const SizedBox(width: 8),
          Text('مظهر التطبيق', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy)),
        ])),
        _option('الوضع العادي', ThemeMode.light, Icons.light_mode_outlined),
        _option('الوضع المظلم', ThemeMode.dark, Icons.dark_mode_outlined),
        _option('تلقائي', ThemeMode.system, Icons.brightness_auto_outlined),
      ]))),
      const SizedBox(height: 12),
      Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.payments_outlined, size: 18, color: sage),
          const SizedBox(width: 8),
          Text('تغيير العملة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy)),
        ]),
        const SizedBox(height: 8),
        Text('تغيير رمز العملة في الشاشات فقط. الأرقام والبيانات لا تتغير.', style: TextStyle(fontSize: 11, color: muted, height: 1.5)),
        const SizedBox(height: 10),
        ValueListenableBuilder<String>(
          valueListenable: currencySymbol,
          builder: (_, current, __) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CurrencyPage())),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(color: fieldBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: lineColor)),
              child: Row(children: [
                Expanded(child: Text('$current — ${currencyName(current)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: navy))),
                Icon(Icons.chevron_left, size: 20, color: muted),
              ]),
            ),
          ),
        ),
      ]))),
    ]),
  ));
}

class AccountSettingsPage extends StatefulWidget {
  final Future<void> Function() onSignOut;
  final Future<void> Function()? onDeleteAccount;
  const AccountSettingsPage({super.key, required this.onSignOut, this.onDeleteAccount});
  @override State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final shop = TextEditingController();
  final pass = TextEditingController();
  final pass2 = TextEditingController();
  final oldPass = TextEditingController();
  bool busyShop = false;
  bool busyPass = false;
  String? note;
  String noteScope = '';
  bool showShopName = false;

  /// عدّاد كود التفعيل بيتحسب من تاريخ الانتهاء المخزّن على السيرفر،
  /// فبنجدده كل دقيقة عشان الصفحة المفتوحة ما تفضلش على رقم قديم.
  Timer? _inviteTick;

  @override void initState() {
    super.initState();
    shop.text = AccountStore.instance.account?.shopName ?? '';
    showShopName = shopNameInBar.value;
    _load();
    _inviteTick = Timer.periodic(const Duration(minutes: 1), (_) { if (mounted) setState(() {}); });
    AccountStore.instance.recheckInvite();
  }

  @override void dispose() {
    _inviteTick?.cancel();
    shop.dispose(); pass.dispose(); pass2.dispose(); oldPass.dispose();
    super.dispose();
  }

  bool busySessions = false;

  Future<void> _endSessions({required bool keepThis}) async {
    if (!mounted) return;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6),
      title: Text(keepThis ? 'إنهاء الجلسات الأخرى' : 'تسجيل الخروج من كل الأجهزة'),
      content: Text(keepThis
        ? 'سيبقى هذا الجهاز مسجل كما هو، وأي جهاز آخر مسجل على الحساب سيتم تسجيل خروجه.'
        : 'سيتم تسجيل الخروج من كل الأجهزة المسجلة على الحساب، بما فيها هذا الجهاز.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('نفذ')),
      ],
    ));
    if (ok != true) return;
    setState(() => busySessions = true);
    try {
      if (!cloudReady) throw Exception('محتاج إنترنت');
      await Supabase.instance.client.auth.signOut(scope: keepThis ? SignOutScope.others : SignOutScope.global).timeout(const Duration(seconds: 20));
      if (!keepThis) {
        await widget.onSignOut();
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      } else if (mounted) {
        _ok('تم إنهاء الجلسات الأخرى');
      }
    } catch (e) {
      logIt('MartIQ sessions: $e');
      if (mounted) _msg('لا يمكن تنفيذ الطلب الآن، تحقق من الاتصال وحاول مرة أخرى', 'password');
    } finally {
      if (mounted) setState(() => busySessions = false);
    }
  }



  void _msg(String t, String scope) { if (mounted) setState(() { note = t; noteScope = scope; }); }
  void _ok(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t, style: TextStyle(color: onBrand, fontWeight: FontWeight.w700)),
      backgroundColor: sage,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 1),
    ));
  }

  Widget _noteBox(String scope) {
    if (note == null || noteScope != scope) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 8), child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), decoration: BoxDecoration(color: softFill, borderRadius: BorderRadius.circular(10)), child: Text(note!, style: TextStyle(fontSize: 12.5, color: navy, fontWeight: FontWeight.w600))));
  }

  String get _email {
    final live = cloudReady ? (Supabase.instance.client.auth.currentUser?.email ?? '') : '';
    if (live.isNotEmpty) return live;
    return AccountStore.instance.account?.username ?? '-';
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getBool(accountScopedKey('show_shop_name')) ?? false;
      final m = themeModeFrom(prefs.getString(accountScopedKey('theme_mode')) ?? 'system');
      appThemeMode.value = m;
      if (mounted) setState(() { showShopName = v; shopNameInBar.value = v; });
    } catch (_) {}
  }


  Future<void> _saveShop() async {
    final v = shop.text.trim();
    if (v.isEmpty) { _msg('اكتب اسم المحل', 'shop'); return; }
    setState(() { busyShop = true; note = null; });
    try {
      await AccountStore.instance.updateShopName(v).timeout(const Duration(seconds: 12));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(accountScopedKey('shop_name'), v);
      shopNameValue.value = v;
      await AccountStore.instance.pushPrefs(shopName: v).timeout(const Duration(seconds: 12));
      _msg('تم حفظ اسم المحل', 'shop');
      _ok('تم حفظ اسم المحل بنجاح');
    } catch (e) {
      logIt('MartIQ shop name: $e');
      _msg(friendlyError(e), 'shop');
    } finally { if (mounted) setState(() => busyShop = false); }
  }

  /// تغيير كلمة المرور في طلب واحد على /auth/v1/user، ومعاه current_password.
  /// بيرجع {ok:true} أو {ok:false, status, code, msg} — ومفيش أي لوج لكلمة المرور.
  Future<Map<String, dynamic>> _putPassword(String current, String next) async {
    final token = Supabase.instance.client.auth.currentSession?.accessToken ?? '';
    if (token.isEmpty) return {'ok': false, 'status': '401', 'code': 'no_session', 'msg': ''};
    final http = HttpClient();
    try {
      final req = await http.putUrl(Uri.parse('$supabaseUrl/auth/v1/user')).timeout(const Duration(seconds: 20));
      req.headers.set('apikey', supabaseAnonKey);
      req.headers.set('Authorization', 'Bearer $token');
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'password': next, 'current_password': current}));
      final res = await req.close().timeout(const Duration(seconds: 20));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode < 400) return {'ok': true, 'status': '${res.statusCode}'};
      var code = '', msg = '';
      try {
        final m = jsonDecode(body) as Map;
        code = '${m['error_code'] ?? ''}';
        msg = '${m['msg'] ?? m['error_description'] ?? m['message'] ?? ''}';
      } catch (_) {}
      return {'ok': false, 'status': '${res.statusCode}', 'code': code, 'msg': msg};
    } finally {
      http.close(force: true);
    }
  }

  Future<void> _changePassword() async {
    final cur = oldPass.text;
    final a = pass.text, b = pass2.text;
    if (passwordHasControlChars(cur) || passwordHasControlChars(a) || passwordHasControlChars(b)) { _msg('كلمة المرور تحتوي على حرف غير مسموح', 'password'); return; }
    if (cur.isEmpty) { _msg('اكتب كلمة المرور الحالية', 'password'); return; }
    final policy = passwordPolicyError(a);
    if (policy != null) { _msg(policy, 'password'); return; }
    if (a != b) { _msg('كلمتا المرور غير متطابقتين', 'password'); return; }
    if (a == cur) { _msg('كلمة المرور الجديدة لازم تكون مختلفة عن الحالية', 'password'); return; }
    if (!cloudReady) { _msg('تحتاج اتصال بالإنترنت لتغيير كلمة المرور', 'password'); return; }
    setState(() { busyPass = true; note = null; });
    try {
      // طلب واحد فيه كلمة المرور الحالية والجديدة: السيرفر بيتحقق من الحالية بنفسه
      final res = await _putPassword(cur, a);
      if (res['ok'] != true) {
        // القرار على error_code من السيرفر مش على رقم الحالة
        final code = '${res['code'] ?? ''}';
        final msg = '${res['msg'] ?? ''}'.toLowerCase();
        final status = '${res['status'] ?? ''}';
        if (code == 'current_password_required') {
          _msg('كلمة المرور الحالية مطلوبة', 'password');
        } else if (code == 'current_password_invalid') {
          _msg('كلمة المرور الحالية غلط', 'password');
        } else if (code == 'same_password') {
          _msg('كلمة المرور الجديدة لازم تكون مختلفة عن الحالية', 'password');
        } else if (code == 'weak_password' || msg.contains('weak') || msg.contains('password should')) {
          _msg('كلمة المرور الجديدة ضعيفة، اختار واحدة أقوى', 'password');
        } else if (code == 'no_session' || status == '401') {
          _msg('تحتاج إلى تسجيل الدخول مرة أخرى', 'password');
        } else if (msg.contains('same password')) {
          _msg('كلمة المرور الجديدة لازم تكون مختلفة عن الحالية', 'password');
        } else {
          _msg('لا يمكن تغيير كلمة المرور الآن، حاول مرة أخرى', 'password');
        }
        return;
      }
      oldPass.clear(); pass.clear(); pass2.clear();
      // الجلسات القديمة بتتلغي من السيرفر، فبنطلع محلي ونطلب دخول بكلمة المرور الجديدة
      AccountStore.instance.sessionNotice = 'تم تغيير كلمة المرور. يُرجى تسجيل الدخول بكلمة المرور الجديدة.';
      await AccountStore.instance.signOut();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      // مفيش أي بيانات من كلمة المرور في اللوج، ولا حتى نص الخطأ
      logIt('MartIQ password change failed');
      _msg('لا يمكن تغيير كلمة المرور الآن، تحقق من الاتصال وحاول مرة أخرى', 'password');
    } finally { if (mounted) setState(() => busyPass = false); }
  }

  Future<void> _setBarFlag(bool v) async {
    setState(() => showShopName = v);
    shopNameInBar.value = v;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(accountScopedKey('show_shop_name'), v);
    } catch (e) {
      logIt('MartIQ show shop name: $e');
    }
    await AccountStore.instance.pushPrefs(showInBar: v);
  }

  /// سطر الأيام الفاضلة تحت كود التفعيل — تنازلي حقيقي من تاريخ الانتهاء المخزّن على السيرفر.
  String _inviteDaysLabel() {
    final st = AccountStore.instance;
    final exp = st.inviteExpiresAt ?? st.inviteValidUntil;
    if (exp != null && !DateTime.now().isBefore(exp.toLocal())) {
      return 'انتهى الكود يوم ${DateFormat('yyyy/MM/dd').format(exp.toLocal())}';
    }
    if (st.inviteBlocked) return 'الحساب محتاج كود تفعيل جديد';
    if (st.inviteValidUntil == null) return 'لا يوجد كود تفعيل مفعل بعد';
    final d = st.inviteDaysLeft;
    if (d <= 0) return 'الكود انتهى';
    if (d == 1) return 'المتبقي يوم واحد';
    if (d == 2) return 'المتبقي يومين';
    if (d <= 10) return 'المتبقي $d أيام';
    return 'المتبقي $d يوم';
  }

  /// نفس لون الأزرار الأساسي بس أفتح درجة — للزرارين الكبار في الصفحة.
  Color get _acctButtonFill => Color.lerp(brandFill, Colors.white, 0.18) ?? brandFill;

  /// نفس شكل حقول باقي التطبيق (مليانة، حواف مدورة، نفس الارتفاع).
  InputDecoration _acctDeco(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 12),
    filled: true,
    fillColor: fieldBg,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
  );

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t, style: TextStyle(color: muted, fontSize: 12)));

  Widget _head(String title, IconData icon) => Row(children: [Icon(icon, size: 18, color: sage), const SizedBox(width: 8), Text(title, style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 14.5))]);

  Widget _itemTitle(String t) => Padding(padding: const EdgeInsets.only(bottom: 8, top: 4), child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted)));

  @override Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    appBar: AppBar(title: const Text('الحساب')),
    body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
      // كل قسم كارت لوحده بعرض الصفحة، بنفس شكل كروت الجداول
      if (!AccountStore.instance.adminVisible)
      Card(
        elevation: 0, color: card, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _head('كود التفعيل', Icons.confirmation_number_outlined),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(color: fieldBg, borderRadius: BorderRadius.circular(10)),
            child: Text(
              AccountStore.instance.inviteCode.isEmpty ? '—' : AccountStore.instance.inviteCode,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 2, color: navy),
            ),
          ),
          const SizedBox(height: 8),
          Text(_inviteDaysLabel(), style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600)),
        ])),
      ),
      if (!AccountStore.instance.adminVisible) const SizedBox(height: 12),
      Card(
        elevation: 0, color: card, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _head('حسابي', Icons.person_outline),
          const SizedBox(height: 10),
          Text('الاسم', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted)),
          const SizedBox(height: 12),
          TextField(controller: shop, decoration: _acctDeco('اسم المحل')),
          const SizedBox(height: 10),
          Text('البريد الإلكتروني', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted)),
          const SizedBox(height: 6),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), decoration: BoxDecoration(color: fieldBg, borderRadius: BorderRadius.circular(10)), child: Row(children: [
            Icon(Icons.mail_outline, size: 16, color: muted),
            const SizedBox(width: 8),
            Expanded(child: Text(_email, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: navy))),
            if (AccountStore.instance.isAdmin) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: sage.withValues(alpha: .18), borderRadius: BorderRadius.circular(20)), child: Text('أدمن', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: sage))),
          ])),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Row(children: [
              Icon(Icons.storefront_outlined, size: 16, color: muted),
              const SizedBox(width: 6),
              Expanded(child: Text('إظهار الاسم في الشريط العلوي', style: TextStyle(fontSize: 12, color: navy))),
            ])),
            Switch(value: showShopName, onChanged: _setBarFlag),
          ]),
          const SizedBox(height: 6),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: busyShop ? null : _saveShop, style: FilledButton.styleFrom(backgroundColor: _acctButtonFill, foregroundColor: onBrand, minimumSize: const Size(0, 46), disabledBackgroundColor: _acctButtonFill.withValues(alpha: .55), disabledForegroundColor: onBrand), child: const Text('حفظ الاسم', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)))),
          _noteBox('shop'),
        ])),
      ),
      const SizedBox(height: 12),
      Card(
        elevation: 0, color: card, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _head('تغيير كلمة المرور', Icons.lock_outline),
          const SizedBox(height: 4),
          Text(passwordPolicyHint, style: TextStyle(fontSize: 11, color: muted, height: 1.3)),
          const SizedBox(height: 12),
          TextField(controller: oldPass, obscureText: true, decoration: _acctDeco('كلمة المرور الحالية')),
          const SizedBox(height: 8),
          TextField(controller: pass, obscureText: true, maxLength: 16, decoration: _acctDeco('كلمة المرور الجديدة').copyWith(counterText: '')),
          const SizedBox(height: 8),
          TextField(controller: pass2, obscureText: true, maxLength: 16, decoration: _acctDeco('كلمة المرور الجديدة مرة أخرى').copyWith(counterText: '')),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: busyPass ? null : _changePassword, style: FilledButton.styleFrom(backgroundColor: _acctButtonFill, foregroundColor: onBrand, minimumSize: const Size(0, 46), disabledBackgroundColor: _acctButtonFill.withValues(alpha: .55), disabledForegroundColor: onBrand), child: const Text('تغيير كلمة المرور', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)))),
          _noteBox('password'),
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecoveryPage(initialEmail: _email))),
            icon: const Icon(Icons.lock_reset, size: 18),
            label: const Text('نسيت كلمة المرور', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          )),
        ])),
      ),
      const SizedBox(height: 12),
      // تعديل رمز القفل: مباشرة تحت كارت كلمة المرور
      Card(
        elevation: 0, color: card, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          leading: Icon(Icons.pin_outlined, color: sage),
          title: Text('تعديل رمز القفل', style: TextStyle(fontWeight: FontWeight.w700, color: navy, fontSize: 14)),
          trailing: Icon(Icons.chevron_left, color: muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PinSettingsPage())),
        ),
      ),
      if (!AccountStore.instance.adminVisible) ...[
        const SizedBox(height: 12),
        Card(
          elevation: 0, color: card, margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
          child: ListTile(
            leading: Icon(Icons.person_remove_outlined, color: danger),
            title: Text('حذف الحساب', style: TextStyle(fontWeight: FontWeight.w700, color: danger)),
            subtitle: Text('حذف الحساب وكل بياناته بشكل نهائي', style: TextStyle(fontSize: 11.5, color: muted)),
            onTap: widget.onDeleteAccount == null ? null : () async { await widget.onDeleteAccount!.call(); },
          ),
        ),
      ],
      const SizedBox(height: 12),
      Card(
        elevation: 0, color: card, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: lineColor)),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _head('الجلسات', Icons.devices_outlined),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busySessions ? null : () => _endSessions(keepThis: true),
            icon: const Icon(Icons.phonelink_erase, size: 18),
            label: const Text('إنهاء الجلسات الأخرى', style: TextStyle(fontWeight: FontWeight.w700)),
            // اللون صريح: الافتراضي بياخد primary، وفي الوضع الغامق بيطلع كحلي على غامق مش باين
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: navy, side: BorderSide(color: navy.withValues(alpha: .45))),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: busySessions ? null : () => _endSessions(keepThis: false),
            icon: Icon(Icons.logout, size: 18, color: danger),
            label: Text('تسجيل الخروج من كل الأجهزة', style: TextStyle(fontWeight: FontWeight.w700, color: danger)),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), side: BorderSide(color: danger.withValues(alpha: .5))),
          ),
        ])),
      ),
    ])),
  ));
}

/// صفحة «المخزون»: (١) جدول «مصدري» أول ٥ صفوف، (٢) بار قيمة المخزون، (٣) جدول المخزون.
/// البار وهيدر الجدول ثابتين (sticky) وانت بتنزل. كلها من SQLite — مفيش أي طلب شبكة.
class StockPage extends StatefulWidget {
  const StockPage({super.key});
  @override State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  /// 0 = المخزون (المنتجات) • 1 = كود المنتج (مصدري)
  int mode = 0;
  List<Map<String, Object?>> products = [];
  List<Map<String, Object?>> sources = [];
  Map<String, String> barcodesByCode = {};
  int srcShown = 300;
  bool loading = true;
  final srcBarcode = TextEditingController(), srcCode = TextEditingController(), srcName = TextEditingController();
  final searchCode = TextEditingController(), searchName = TextEditingController();
  final GlobalKey _searchBarKey = GlobalKey();

  /// بنقيس شريط البحث بعد الرسم ونبلّغ الرئيسية بارتفاعه، فزرار الحاسبة يقف فوقه بالظبط.
  void _publishBottomInset() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final h = mode == 0 ? (_searchBarKey.currentContext?.size?.height ?? 0) : 0.0;
      if ((bottomBarInset.value - h).abs() > 0.5) bottomBarInset.value = h;
    });
  }

  @override void initState() {
    super.initState();
    dataRevision.addListener(_onData);
    refreshTick.addListener(_onData);
    // السحب من السحابة بينتهي بـbumpRevision: من غيره الصفحة بتفضل على بيانات قديمة
    // لحد ما يحصل تعديل محلي.
    AccountStore.instance.revision.addListener(_onData);
    refresh();
  }

  void _onData() { if (mounted) refresh(); }

  @override void dispose() {
    dataRevision.removeListener(_onData);
    refreshTick.removeListener(_onData);
    AccountStore.instance.revision.removeListener(_onData);
    srcCode.dispose(); srcName.dispose(); searchCode.dispose(); searchName.dispose(); super.dispose();
  }

  Future<void> refresh() async {
    try {
      final p = await ShopDb.instance.products();
      final sc = await ShopDb.instance.sourceProducts();
      final bm = await ShopDb.instance.barcodeMapByCode();
      if (mounted) setState(() { products = p; sources = sc; barcodesByCode = bm; loading = false; });
    } catch (e) {
      logIt('MartIQ stock refresh: $e');
      if (mounted) setState(() => loading = false);
    }
  }

  void _toast(String m) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(m))); }

  /// زر «امسح» اللي جوه الخانة.
  Widget _scanChip(VoidCallback onTap, {bool compact = false, bool tiny = false}) => IconButton(
    tooltip: 'مسح باركود',
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
    icon: Icon(Icons.qr_code_scanner, size: 17, color: sage),
    onPressed: onTap,
  );

  /// بيفتح شاشة المسح ويرجع الباركود (أو null).
  Future<String?> _scanBarcode() async {
    try {
      final r = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScanPage()));
      return (r == null || r.trim().isEmpty) ? null : r.trim();
    } catch (e) {
      logIt('MartIQ scan open: $e');
      return null;
    }
  }

  /// مسح من خانة «بحث بالكود»: بيملّي الخانة بالكود ويفلتر فورًا.
  Future<void> _scanForSearch() async {
    final b = await _scanBarcode();
    if (b == null || !mounted) return;
    final hit = await ShopDb.instance.productByBarcode(b);
    if (!mounted) return;
    setState(() => searchCode.text = hit != null ? '${hit['code']}' : b);
  }

  /// الكود المولّد بيتعبى لوحده أول ما الباركود يتكتب أو يتسكان (لو الخانة فاضية).
  Future<void> _fillGeneratedCode() async {
    if (srcCode.text.trim().isNotEmpty) return;
    try {
      final c = await ShopDb.instance.nextSourceCode();
      if (mounted) setState(() => srcCode.text = c);
    } catch (_) {}
  }

  /// مسح في تاب «أكواد الأصناف»: الباركود بيتحط في خانته، والكود المولّد بيتعبى لوحده.
  Future<void> _scanForSource() async {
    final b = await _scanBarcode();
    if (b == null || !mounted) return;
    final owner = await ShopDb.instance.barcodeOwner(b);
    if (!mounted) return;
    if (owner != null && owner.isNotEmpty) {
      final src = await ShopDb.instance.findSourceProduct(owner);
      if (!mounted) return;
      final nm = '${src?['product_name'] ?? ''}'.trim();
      setState(() {
        srcBarcode.text = b;
        srcCode.text = owner;
        if (nm.isNotEmpty) srcName.text = nm;
      });
      _toast(nm.isEmpty ? 'الباركود مرتبط بالكود $owner — اكتب اسم المنتج' : 'الباركود مرتبط بالكود $owner — $nm');
      return;
    }
    setState(() => srcBarcode.text = b);
    _toast('باركود جديد — الكود المولّد ${srcCode.text}');
  }

  /// باركود جديد من شاشة إضافة صنف: توليد كود وربطه، وفتح تاب «أكواد الأصناف» بالكود جاهز.
  Future<void> _registerNewBarcode(String b) async {
    try {
      final newCode = await ShopDb.instance.nextSourceCode();
      await ShopDb.instance.saveBarcode(b, newCode);
      if (!mounted) return;
      setState(() { srcBarcode.text = b; srcCode.text = newCode; mode = 1; });
      _toast('تم توليد الكود $newCode — اكتب اسم المنتج واحفظ');
    } catch (e) { _toast(friendlyError(e)); }
  }

  Future<void> _addSource() async {
    final name = srcName.text.trim();
    final code = srcCode.text.trim();
    final barcode = ShopDb.normBarcode(srcBarcode.text);
    if (name.isEmpty) { _toast('اكتب اسم المنتج'); return; }
    if (barcode.isEmpty) { _toast('الباركود مطلوب — اكتبه أو امسحه بالكاميرا'); return; }
    if (code.isEmpty) { _toast('انتهت الأكواد المتاحة (٩٩٩٩) — احذف كودًا قديمًا ليُولَّد كود جديد'); return; }
    if (barcode.length < 6 || barcode.length > 32) { _toast('الباركود لازم يكون من ٦ إلى ٣٢ رقم'); return; }
    try {
      if (barcode.isNotEmpty) {
        final owner = await ShopDb.instance.barcodeOwner(barcode);
        if (owner != null && owner.isNotEmpty && owner != code) {
          final src = await ShopDb.instance.findSourceProduct(owner);
          final nm = '${src?['product_name'] ?? ''}'.trim();
          _toast(nm.isEmpty ? 'الباركود مسجّل للكود $owner' : 'الباركود مسجّل لـ «$nm»');
          return;
        }
      }
      await ShopDb.instance.saveSourceProduct(code, name);
      if (barcode.isNotEmpty) {
        try { await ShopDb.instance.saveBarcode(barcode, code); } catch (e) { logIt('MartIQ src barcode save: $e'); }
      }
      srcBarcode.clear(); srcName.clear(); srcCode.clear();
      await refresh();
      SyncService.syncNow();
      _toast('اتحفظ المنتج');
    } catch (e) { _toast(friendlyError(e)); }
  }

  /// مسح كود مصدر: تأكيد الأول، ومن غير ما نعرض الكود نفسه في السؤال.
  Future<void> _deleteSource(String code, String name) async {
    final label = name.trim();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: const Text('مسح كود المصدر'),
      content: Text(label.isEmpty ? 'هل تريد مسح كود المصدر؟' : 'هل تريد مسح كود المصدر الخاص بـ«$label»؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('امسح'))],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.deleteSourceProduct(code);
      await refresh();
      SyncService.syncNow();
      _toast('تم حذف الكود');
    } catch (e) { _toast(friendlyError(e)); }
  }

  /// البحث في «مصدري» — نفس الدالة اللي السكان هيستخدمها بعدين.
  Future<void> _lookupSource(String code) async {
    final hit = await ShopDb.instance.findSourceProduct(code);
    if (!mounted) return;
    if (hit == null) { _toast('هذا الكود غير موجود في أكواد الأصناف'); return; }
    _toast('${hit['product_name']}');
  }

  Future<void> _editProduct(Map<String, Object?> r) async {
    final n = TextEditingController(text: '${r['name']}');
    final q = TextEditingController(text: money.format(numOf(r['quantity'])));
    final c = TextEditingController(text: money.format(numOf(r['avg_cost'])));
    final pr = TextEditingController(text: money.format(numOf(r['sale_price'])));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800),
      title: Text('تعديل ${r['code']}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: n, decoration: const InputDecoration(labelText: 'الصنف')),
        const SizedBox(height: 8),
        TextField(controller: q, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'الكمية')),
        const SizedBox(height: 8),
        TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'متوسط التكلفة')),
        const SizedBox(height: 8),
        TextField(controller: pr, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'سعر البيع')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: const Text('حفظ'))],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.updateProduct(code: '${r['code']}', name: n.text, qty: double.tryParse(q.text.trim()) ?? numOf(r['quantity']), avgCost: double.tryParse(c.text.trim()) ?? numOf(r['avg_cost']), salePrice: double.tryParse(pr.text.trim()) ?? numOf(r['sale_price']));
      await refresh();
      SyncService.syncNow();
      _toast('تم تعديل المنتج');
    } catch (e) { _toast(friendlyError(e)); }
  }

  Future<void> _deleteProduct(String code, String name) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800),
      title: const Text('حذف منتج'),
      content: Text('هل أنت متأكد من حذف «$name»؟', style: const TextStyle(height: 1.5)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لا')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('نعم، احذف'))],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.deleteProduct(code);
      await refresh();
      SyncService.syncNow();
      _toast('تم حذف المنتج');
    } catch (e) { _toast(friendlyError(e)); }
  }

  /// زرارين بيل فوق: المخزون / كود المنتج.
  Widget _thinTabs() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: pillTabs(const [['stock', 'المخزون'], ['code', 'كود المنتج']], mode == 0 ? 'stock' : 'code', (k) => setState(() => mode = k == 'stock' ? 0 : 1)),
  );

  Widget _sourceSection() => Container(
    margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineColor)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: softFill, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
        child: Row(children: [
          Icon(Icons.qr_code_2, size: 18, color: navy),
          const SizedBox(width: 8),
          Text('أكواد الأصناف', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: navy)),
          const Spacer(),
          Text('${sources.length} كود', style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: srcBarcode,
            keyboardType: TextInputType.text,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            onChanged: (_) { setState(() {}); unawaited(_fillGeneratedCode()); },
            decoration: InputDecoration(
              hintText: 'الباركود',
              hintStyle: const TextStyle(fontSize: 12),
              isDense: true, filled: true, fillColor: fieldBg,
              suffixIcon: IconButton(tooltip: 'مسح باركود', padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 30, minHeight: 30), icon: Icon(Icons.qr_code_scanner, size: 18, color: sage), onPressed: _scanForSource),
              suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: srcName,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              hintText: 'اسم المنتج',
              hintStyle: const TextStyle(fontSize: 12),
              isDense: true, filled: true, fillColor: fieldBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(
              controller: srcCode,
              readOnly: true,
              canRequestFocus: false,
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: muted),
              decoration: InputDecoration(
                hintText: 'الكود المولّد',
                hintStyle: const TextStyle(fontSize: 12),
                isDense: true, filled: true, fillColor: softFill,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            )),
            const SizedBox(width: 8),
            SizedBox(height: 46, child: FilledButton(
              onPressed: _addSource,
              style: FilledButton.styleFrom(minimumSize: const Size(96, 46), padding: const EdgeInsets.symmetric(horizontal: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('حفظ', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            )),
          ]),
        ]),
      ),
      if (sources.isEmpty)
        Padding(padding: const EdgeInsets.all(14), child: Text('لا توجد أكواد بعد. اكتب كود المصدر واسم الصنف أعلاه.', style: TextStyle(fontSize: 12, color: muted)))
      else ...[
        Container(
          padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
          decoration: BoxDecoration(color: softFill, border: Border(top: BorderSide(color: line))),
          child: Row(children: [
            SizedBox(width: 104, child: Text('الباركود', style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
            const SizedBox(width: 12),
            SizedBox(width: 58, child: Text('الكود المولّد', style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
            const SizedBox(width: 12),
            Expanded(child: Text('اسم الصنف', style: TextStyle(fontSize: kTableHeaderSize, fontWeight: FontWeight.w800, color: navy))),
            const SizedBox(width: 30),
          ]),
        ),
        // الأكواد كلها متاحة: بنعرض دفعة ونزودها بالزر — مفيش سقف على البيانات
        ...sources.take(srcShown).map((r) => Container(
          padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
          child: Row(children: [
            SizedBox(width: 104, child: Text((barcodesByCode['${r['source_code']}'] ?? '—'), textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: navy))),
            Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 6), color: line),
            SizedBox(width: 58, child: Text('${r['source_code']}', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: sage))),
            Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 6), color: line),
            Expanded(child: Text('${r['product_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: navy))),
            SizedBox(width: 30, child: InkWell(onTap: () => _deleteSource('${r['source_code']}', '${r['product_name']}'), child: Icon(Icons.delete_outline, size: 17, color: danger))),
          ]),
        )),
        if (sources.length > srcShown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Center(child: TextButton(
              onPressed: () => setState(() => srcShown += 300),
              child: Text('عرض المزيد (${sources.length - srcShown} متبقي)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            )),
          ),
      ],
    ]),
  );

  @override Widget build(BuildContext context) {
    _publishBottomInset();
    final stockValue = products.fold<double>(0, (v, r) => v + numOf(r['quantity']) * numOf(r['avg_cost']));
    final codeQuery = searchCode.text.trim().toLowerCase();
    final nameQuery = searchName.text.trim();
    // البحث بالكود مطابقة كود زي ما هو، والبحث بالاسم تقريبي (٥٠٪ تشابه أو أكتر)
    // ومرتب بالأقرب أولًا — بيشتغل مع العربي والإنجليزي والأرقام والأخطاء الإملائية.
    var filtered = products.where((r) {
      final c = codeQuery.isEmpty || '${r['code']}'.toLowerCase().contains(codeQuery);
      final n = nameQuery.isEmpty || _nameMatches('${r['name']}', nameQuery);
      return c && n;
    }).toList();
    if (nameQuery.isNotEmpty) {
      final scored = filtered.map((r) => MapEntry(_nameScore('${r['name']}', nameQuery), r)).toList()
        ..sort((a, b) {
          final byScore = b.key.compareTo(a.key);
          if (byScore != 0) return byScore;
          return '${a.value['code']}'.compareTo('${b.value['code']}');
        });
      filtered = scored.map((e) => e.value).toList();
    }
    return Column(children: [
      _thinTabs(),
      Expanded(child: mode == 1
        ? ListView(key: const PageStorageKey('code-scroll'), padding: const EdgeInsets.only(bottom: kFabClear), children: [_sourceSection(), const SizedBox(height: 20)])
        // مساحة تحت الجدول بارتفاع زرار الحاسبة عشان الزرار ما يغطي أي صف
        // مفيش أي مسافة ثابتة بين آخر صف وشريط البحث: الجدول بيوصل للشريط على طول
        : CustomScrollView(key: const PageStorageKey('stock-scroll'), physics: const AlwaysScrollableScrollPhysics(), slivers: [
        SliverToBoxAdapter(child: InventoryPage(section: 'add', embedded: true, onNewBarcode: _registerNewBarcode)),
        SliverPersistentHeader(pinned: true, delegate: _PinnedBar(height: 54, child: Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: brandFill, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(Icons.inventory_2_outlined, size: 18, color: onBrand),
            const SizedBox(width: 8),
            Text('قيمة المخزون بالتكلفة', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: onBrand)),
            const Spacer(),
            Text('${money.format(stockValue)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: onBrand)),
          ]),
        ))),
        SliverPersistentHeader(pinned: true, delegate: _PinnedBar(height: 40, child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: softFill, borderRadius: const BorderRadius.vertical(top: Radius.circular(16)), border: Border(top: BorderSide(color: lineColor), left: BorderSide(color: lineColor), right: BorderSide(color: lineColor))),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            tCell('الكود', flex: 3, head: true, ltr: true, fit: true),
            tCell('الصنف', flex: 5, head: true, fit: true),
            tCell('الكمية', flex: 3, head: true, align: TextAlign.center, fit: true),
            tCell('التكلفة', flex: 3, head: true, align: TextAlign.center, fit: true),
            tCell('البيع', flex: 3, head: true, align: TextAlign.center, fit: true),
            const SizedBox(width: 56),
          ]),
        ))),
        if (loading)
          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())))
        else if (filtered.isEmpty)
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('لا توجد منتجات بعد.', style: TextStyle(color: muted)))))
        else
          SliverList(delegate: SliverChildBuilderDelegate((c, i) {
            final r = filtered[i];
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: card, border: Border(top: BorderSide(color: line), left: BorderSide(color: lineColor), right: BorderSide(color: lineColor))),
              child: Row(children: [
                // الأرقام بتصغر بدل ما تتقطع، والاسم بيلف على سطرين
                tCell('${r['code']}', flex: 3, ltr: true, weight: FontWeight.w700, fit: true),
                Expanded(flex: 5, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Text('${r['name']}', maxLines: 2, softWrap: true, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.25, color: navy)))),
                tCell(money.format(numOf(r['quantity'])), flex: 3, color: muted, align: TextAlign.center, fit: true),
                tCell(money.format(numOf(r['avg_cost'])), flex: 3, color: muted, align: TextAlign.center, fit: true),
                tCell(money.format(numOf(r['sale_price'])), flex: 3, align: TextAlign.center, fit: true),
                SizedBox(width: 26, child: InkWell(onTap: () => _editProduct(r), child: Icon(Icons.edit_outlined, size: 17, color: const Color(0xFF547C91)))),
                SizedBox(width: 26, child: InkWell(onTap: () => _deleteProduct('${r['code']}', '${r['name']}'), child: Icon(Icons.delete_outline, size: 17, color: danger))),
              ]),
            );
          }, childCount: filtered.length)),
        SliverToBoxAdapter(child: Container(height: 12, margin: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: card, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)), border: Border(bottom: BorderSide(color: lineColor), left: BorderSide(color: lineColor), right: BorderSide(color: lineColor))))),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
      ])),
      if (mode == 0) Container(
        key: _searchBarKey,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: card, border: Border(top: BorderSide(color: line))),
        child: Row(children: [
          Expanded(child: TextField(
            controller: searchCode,
            keyboardType: TextInputType.number,
            // الكود أرقام بس، وأربعة أرقام على الأكثر
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'بحث بالكود',
              // زر المسح + زر التفريغ جوه الخانة زي باقي خانات الكود
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                if (searchCode.text.isNotEmpty) IconButton(tooltip: 'مسح', icon: const Icon(Icons.close, size: 18), onPressed: () => setState(searchCode.clear)),
                _scanChip(_scanForSearch),
              ]),
            ),
          )),
          const SizedBox(width: 8),
          Expanded(child: TextField(
            controller: searchName,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'بحث بالاسم',
              suffixIcon: searchName.text.isEmpty ? null : IconButton(tooltip: 'مسح', icon: const Icon(Icons.close, size: 18), onPressed: () => setState(searchName.clear)),
            ),
          )),
        ]),
      ),
    ]);
  }
}

/// هيدر ثابت (sticky) للـslivers.
class _PinnedBar extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  const _PinnedBar({required this.height, required this.child});
  @override double get minExtent => height;
  @override double get maxExtent => height;
  @override Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox(height: height, child: child);
  @override bool shouldRebuild(covariant _PinnedBar oldDelegate) => oldDelegate.height != height || oldDelegate.child != child;
}

double saleTotalOf(double unitPrice, String qtyText) {
  final typed = double.tryParse(qtyText.trim());
  final qty = (typed == null || typed <= 0) ? 1.0 : typed;
  return round2(unitPrice * qty);
}

class InventoryPage extends StatefulWidget {
  /// 'all' = القديم (إضافة + بيع + سجل + إدارة)، 'sell' = بيع + سجل المبيعات، 'add' = إضافة منتج بس.
  final String section;
  /// جوه صفحة تانية: كولوم مش لستة.
  final bool embedded;
  const InventoryPage({super.key, this.section = 'all', this.embedded = false, this.onNewBarcode});

  /// لما الباركود يبقى جديد خالص: بيسلّمه لشاشة المخزون عشان تولّد كود رباعي وتفتح تاب «كود المنتج».
  final Future<void> Function(String barcode)? onNewBarcode;
  @override State<InventoryPage> createState() => _InventoryPageState();
}
String _normalizeSearchText(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
    .replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا')
    .replaceAll('ى', 'ي').trim();

int _editDistance(String a, String b) {
  final previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    var diagonal = previous[0];
    previous[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final above = previous[j];
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      previous[j] = [previous[j] + 1, previous[j - 1] + 1, diagonal + cost].reduce((x, y) => x < y ? x : y);
      diagonal = above;
    }
  }
  return previous[b.length];
}

/// نسبة تشابه 0..1 بين اسم المنتج واللي المستخدم كتبه.
/// لو الاسم فيه اللي اتكتب بالظبط = 1، غير كده أقرب جزء من الاسم بمسافة تحرير.
double _nameScore(String productName, String query) {
  final name = _normalizeSearchText(productName);
  final q = _normalizeSearchText(query);
  if (q.isEmpty || name.isEmpty) return 0;
  if (name.contains(q)) return 1;
  final chars = name.runes.toList();
  final qLen = q.runes.length;
  var best = 0.0;
  for (var len = max(1, qLen - 2); len <= qLen + 2; len++) {
    for (var start = 0; start + len <= chars.length; start++) {
      final window = String.fromCharCodes(chars.sublist(start, start + len));
      final d = _editDistance(window, q);
      final score = 1 - d / (len > qLen ? len : qLen);
      if (score > best) best = score;
    }
  }
  return best;
}

bool _nameMatches(String productName, String query) {
  final name = _normalizeSearchText(productName);
  final q = _normalizeSearchText(query);
  if (q.isEmpty) return true;
  if (name.contains(q)) return true;
  // كل كلمة في البحث لازم تلاقي مكانها في الاسم (جزئي أو تقريبي) — بيغطي ترتيب الكلمات
  final words = q.split(RegExp(r'\s+')).where((w) => w.length >= 2).toList();
  if (words.length > 1) {
    for (final w in words) {
      if (!_fuzzyContains(name, w)) return false;
    }
    return true;
  }
  return _fuzzyContains(name, q);
}

/// تشابه ٥٠٪ أو أكتر بين الكلمة وجزء من الاسم (بيتحمل حرف زيادة أو ناقص أو غلط).
bool _fuzzyContains(String name, String q) {
  if (name.contains(q)) return true;
  final chars = name.runes.toList();
  final qLen = q.runes.length;
  if (chars.isEmpty || qLen == 0) return false;
  final minLength = max(1, qLen - 2);
  final maxLength = qLen + 2;
  for (var start = 0; start < chars.length; start++) {
    for (var length = minLength; length <= maxLength && start + length <= chars.length; length++) {
      final part = String.fromCharCodes(chars.sublist(start, start + length));
      final distance = _editDistance(q, part);
      final similarity = 1 - distance / (q.length > part.length ? q.length : part.length);
      if (similarity >= 0.5) return true;
    }
  }
  return false;
}

/// نسخة عامة للاختبارات: هل اسم الصنف يطابق نص البحث التقريبي؟
bool nameMatchesFor(String productName, String query) => _nameMatches(productName, query);

class _InventoryPageState extends State<InventoryPage> {
  List<Map<String,Object?>> rows = [];
  List<Map<String,Object?>> dashboardSales = [];
  bool showMoreCharts = false;
  final code = TextEditingController(), name = TextEditingController(), qty = TextEditingController(), cost = TextEditingController(), price = TextEditingController(), searchCode = TextEditingController(), searchName = TextEditingController(), saleCode = TextEditingController(), saleName = TextEditingController(), saleQty = TextEditingController(), salePrice = TextEditingController();
  final _nodes = <FocusNode>[FocusNode(), FocusNode(), FocusNode(), FocusNode(), FocusNode()];
  int focusIdx = -1;
  List<Map<String, Object?>> salesRows = [];
  int salesShown = kPageFirst;

  String? _exactSaleCode() {
    final q = saleCode.text.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final r in rows) {
      if ('${r['code']}'.toLowerCase() == q) return '${r['code']}';
    }
    return null;
  }

  List<Map<String, Object?>> _saleCandidates(String query) {
    final q = query.trim();
    if (q.isEmpty) return [];
    final lower = q.toLowerCase();
    final scored = <MapEntry<double, Map<String, Object?>>>[];
    for (final r in rows) {
      final codeHit = '${r['code']}'.toLowerCase().contains(lower);
      final score = _nameScore('${r['name']}', q);
      if (codeHit) {
        scored.add(MapEntry(2.0, r));
      } else if (score >= 0.75) {
        scored.add(MapEntry(score, r));
      }
    }
    scored.sort((a, b) => b.key.compareTo(a.key));
    return scored.map((e) => e.value).toList();
  }


  @override void initState() {
    super.initState();
    for (var i = 0; i < _nodes.length; i++) {
      _nodes[i].addListener(() { if (mounted) setState(() => focusIdx = _nodes.indexWhere((n) => n.hasFocus)); });
    }
    AccountStore.instance.revision.addListener(_onRevision);
    dataRevision.addListener(_onDataChanged);
    refreshTick.addListener(_onDataChanged);
    SyncService.startServerStockWatch();
    refresh();
  }
  /// ملف قاعدة البيانات لازم يكون ملف الحساب المسجل دخوله بالظبط قبل أي قراءة.
  bool get _dbBelongsHere {
    final key = AccountStore.instance.sessionKey.trim().toLowerCase();
    return key.isNotEmpty && ShopDb.instance.ownerKey == key;
  }

  Future<void> refresh() async {
    if (!_dbBelongsHere) {
      // الحساب لسه بيتغير: منقريش ولا نعرض أي حاجة من ملف تاني
      if (mounted && (rows.isNotEmpty || dashboardSales.isNotEmpty)) {
        setState(() { rows = []; dashboardSales = []; });
      }
      return;
    }
    for (var attempt = 0; attempt < 8; attempt++) {
      if (!_dbBelongsHere) return;
      try {
        final r = await ShopDb.instance.products();
        final s = await ShopDb.instance.sales(days: 30);
        final log = await ShopDb.instance.salesLog();
        if (!_dbBelongsHere) return; // اتغير الحساب أثناء القراءة — منعرضش النتيجة
        if (mounted) setState(() { rows = r; dashboardSales = s; salesRows = log; });
        return;
      } catch (e) {
        // قاعدة بيانات الحساب لسه بتفتح — بنستنى شوية ونجرب تاني
        logIt('MartIQ home refresh $attempt: $e');
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }
  }

  void _onRevision() { refresh(); }
  void _onDataChanged() { if (mounted) refresh(); }

  /// اسم الصنف من «مصدري» لما الكود يتكتب — محلي ولحظي، ومبيكتبش فوق اسم كتبه المستخدم بنفسه.
  bool _nameAuto = false;
  String _saleItemName = '';
  /// سعر البيع المعروض في شاشة البيع: جاي من المخزون ومقفول.
  String _lockedPrice = '';
  String _codeErr = '', _saleCodeErr = '';

  /// بيتنادى مع كل كتابة في خانة الكود — صنف جديد بيقبل ٤ أرقام كحد أقصى.
  void _checkCode(TextEditingController c, void Function(String) set, {bool newCode = false}) {
    final v = c.text.trim();
    final strict = newCode || codes4Only.value;
    set(v.isEmpty || (strict ? newCodeOk(v) : codeIsDigits(v)) ? '' : (strict ? newCodeMsg : codeDigitsMsg));
  }
  Future<void> _fillNameFromSource(String raw) async {
    final typed = raw.trim();
    if (typed.isEmpty) {
      if (_nameAuto && mounted) setState(() { name.clear(); _nameAuto = false; });
      return;
    }
    final hit = await ShopDb.instance.findSourceProduct(typed);
    if (!mounted) return;
    final auto = '${hit?['product_name'] ?? ''}'.trim();
    if (auto.isEmpty) return; // مش موجود في المصدر: مفيش رسالة ولا تغيير
    final current = name.text.trim();
    if (current.isEmpty || _nameAuto) setState(() { name.text = auto; _nameAuto = true; });
  }
  Future<void> _showSaleName(String raw) async {
    final typed = raw.trim();
    if (typed.isEmpty) { if (_saleItemName.isNotEmpty && mounted) setState(() => _saleItemName = ''); return; }
    final hit = await ShopDb.instance.findSourceProduct(typed);
    if (!mounted) return;
    final n = '${hit?['product_name'] ?? ''}'.trim();
    if (n != _saleItemName) setState(() => _saleItemName = n);
  }

  /// أول ما يدوس على خانة الكمية: الرقم القديم بيتحدد كله، فأي كتابة تبدله مش تتحط جنبه.
  void _selectAllQty() {
    final t = saleQty.text;
    if (t.isEmpty) return;
    saleQty.selection = TextSelection(baseOffset: 0, extentOffset: t.length);
  }

  /// السعر بيتحدد من المخزون: بيتعرض في الخانة ومقفول، ومفيش تعديل سعر من شاشة البيع.
  /// الخانة بتعرض الإجمالي = سعر بيع الصنف × الكمية، وبتتحدث مع أي تغيير في الكمية.
  Future<void> _lockSalePrice(String code) async {
    final c = code.trim().toLowerCase();
    Map<String, Object?>? hit;
    if (c.isNotEmpty) {
      for (final r in rows) {
        if ('${r['code']}'.toLowerCase() == c) { hit = r; break; }
      }
      // القائمة المحلية ممكن تكون لسه ما اتحمّلتش: بنسأل الداتابيز على طول
      if (hit == null) hit = await ShopDb.instance.productByCode(c);
      if (!mounted) return;
    }
    if (hit == null) {
      if (salePrice.text.isEmpty) return;
      setState(() { _lockedPrice = ''; salePrice.text = ''; });
      return;
    }
    final unit = numOf(hit['sale_price']);
    // أول ما يتحدد منتج: الكمية تتعبى ١ تلقائي (لو الخانة فاضية)
    if (saleQty.text.trim().isEmpty) saleQty.text = '1';
    final total = saleTotalOf(unit, saleQty.text);
    final label = '${money.format(total)} $curSym';
    if (label == salePrice.text) return;
    setState(() { _lockedPrice = money.format(total); salePrice.text = label; });
  }

  /// كود اتكتب: بنجيب اسم الصنف ونعرضه في خانة الاسم، وبنقفل السعر من المخزون.
  Future<void> _onSaleCodeChanged(String v) async {
    setState(() => _checkCode(saleCode, (e) => _saleCodeErr = e));
    if (codeIsDigits(v) || v.trim().isEmpty) await _showSaleName(v);
    if (saleName.text != _saleItemName) saleName.text = _saleItemName;
    await _lockSalePrice(v);
  }

  /// اسم اتكتب: لو طابق صنف واحد بس بنحط كوده في خانة الكود.
  void _onSaleNameChanged(String v) {
    final q = v.trim();
    if (q.isEmpty) return;
    final matches = _saleCandidates(q);
    if (matches.length != 1) return;
    final c = '${matches.first['code']}';
    if (saleCode.text == c) return;
    saleCode.text = c;
    _saleItemName = '${matches.first['name']}';
    unawaited(_lockSalePrice(c));
  }

  Future<void> _showDeleted() async {
    final gone = await ShopDb.instance.deletedProducts();
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6),
      title: const Text('أصناف محذوفة'),
      content: SizedBox(
        width: double.maxFinite,
        child: gone.isEmpty
          ? Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('لا توجد أصناف محذوفة.', style: TextStyle(color: muted, fontSize: 13)))
          : ListView.separated(
              shrinkWrap: true,
              itemCount: gone.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: line),
              itemBuilder: (c, i) {
                final r = gone[i];
                return ListTile(
                  dense: true,
                  title: Text('${r['name']}', style: TextStyle(fontWeight: FontWeight.w700, color: navy)),
                  subtitle: Text('الكود ${r['code']} • الكمية ${money.format(numOf(r['quantity']))}', style: TextStyle(fontSize: 11.5, color: muted)),
                  trailing: TextButton(
                    onPressed: () async {
                      try {
                        await ShopDb.instance.restoreProduct('${r['code']}');
                        await refresh();
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text('رجعنا ${r['name']}')));
                        }
                      } catch (e) {
                        logIt('MartIQ restore product: $e');
                      }
                    },
                    child: const Text('استرجاع'),
                  ),
                );
              },
            ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
    ));
  }
  @override void dispose() { AccountStore.instance.revision.removeListener(_onRevision); dataRevision.removeListener(_onDataChanged); refreshTick.removeListener(_onDataChanged); code.dispose(); name.dispose(); qty.dispose(); cost.dispose(); price.dispose(); searchCode.dispose(); searchName.dispose(); saleCode.dispose(); saleName.dispose(); saleQty.dispose(); salePrice.dispose(); for (final n in _nodes) { n.dispose(); } super.dispose(); }
  Future<void> lookupCode(String value) async {
    if (value.trim().isEmpty) return;
    final item = await ShopDb.instance.productByCode(value);
    if (item != null && mounted) { name.text = '${item['name']}'; price.text = numOf(item['sale_price']).toString(); setState(() {}); }
  }
  /// بيتأكد إن الكتابة حصلت بالفعل قبل ما يقول «تمت الإضافة».
  Future<bool> _addedFor(String sku, double expected) async {
    try {
      final row = await ShopDb.instance.productByCode(sku);
      if (row == null) return false;
      return numOf(row['quantity']) + 0.001 >= expected;
    } catch (e) {
      logIt('MartIQ add verify: $e');
      return false;
    }
  }

  void _addedOk(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(msg)));
  }

  void _addedFail() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('لم تسجل الكمية. حاول مرة أخرى، وإن تكرر الأمر فأخبرنا.')));
    }
  }

  Future<void> save() async {
    final typedName = name.text.trim();
    final typedCode = code.text.trim();
    final addQty = double.tryParse(qty.text.trim());
    final addCost = double.tryParse(cost.text.trim());
    final addPrice = double.tryParse(price.text.trim());
    if (typedCode.isEmpty || typedName.isEmpty) {
      _addedFail(); return;
    }
    if (!newCodeOk(typedCode)) {
      setState(() => _codeErr = newCodeMsg);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text(newCodeMsg)));
      return;
    }
    if (addQty == null || addQty <= 0 || addCost == null || addPrice == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('راجع الكمية والشراء والبيع')));
      return;
    }
    try {
      var sku = typedCode;
      var nameToWrite = typedName;
      var before = 0.0;
      final clash = rows.where((r) =>
          '${r['code']}'.trim().toLowerCase() != typedCode.toLowerCase() &&
          nameKey('${r['name']}') == nameKey(typedName)).toList();
      if (clash.isNotEmpty) {
        final existing = clash.first;
        if (!mounted) return;
        final choice = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
          backgroundColor: card,
          titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800),
          contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6),
          title: const Text('يوجد صنف بالاسم نفسه'),
          content: Text('لديك صنف اسمه «${existing['name']}» بالكود ${existing['code']}.\nهل تريد إضافة الكمية إلى هذا الصنف، أم تسجيله كصنف جديد بكود جديد؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'new'), child: const Text('صنف جديد')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'merge'), child: Text('ضيف على ${existing['code']}')),
          ],
        ));
        if (choice == null) return; // قفل النافذة = مفيش إضافة، ومفيش رسالة نجاح
        if (choice == 'merge') {
          sku = '${existing['code']}';
          nameToWrite = '${existing['name']}';
          before = numOf(existing['quantity']);
        }
      } else {
        final same = rows.where((r) => '${r['code']}'.trim().toLowerCase() == typedCode.toLowerCase()).toList();
        if (same.isNotEmpty && nameKey('${same.first['name']}') != nameKey(typedName)) {
          // الكود مكتوب بإيد والمستخدم شايف إنه بيضيف صنف جديد: بنقول لمين الكود ونقترح فاضي
          final free = await ShopDb.instance.nextSourceCode();
          if (!mounted) return;
          final useFree = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
            backgroundColor: card,
            titleTextStyle: TextStyle(color: navy, fontSize: 16.5, fontWeight: FontWeight.w800),
            contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.7),
            title: const Text('الكود محجوز'),
            content: Text('الكود $typedCode محجوز لـ «${same.first['name']}». أول كود فاضي $free — تحب تستخدمه؟'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('اكتب كودًا آخر')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kHomeActionColor, foregroundColor: Colors.white), child: Text('استخدم $free')),
            ],
          ));
          if (useFree == true && mounted) setState(() { code.text = free; _codeErr = ''; });
          return;
        }
        if (same.isNotEmpty) before = numOf(same.first['quantity']);
      }
      await ShopDb.instance.upsertStock(code: sku, name: nameToWrite, qty: addQty, purchaseCost: addCost, salePrice: addPrice);
      final ok = await _addedFor(sku, before + addQty);
      if (!ok) { _addedFail(); return; }
      // الباركود اللي اتقرأ بيتسجل مع الصنف اللي اتضاف
      if (_pendingBarcode.isNotEmpty) {
        try {
          await ShopDb.instance.saveBarcode(_pendingBarcode, sku);
          _pendingBarcode = '';
        } catch (e) { logIt('MartIQ barcode save: $e'); }
      }
      code.clear(); name.clear(); qty.clear(); cost.clear(); price.clear();
      _nameAuto = false;
      await refresh();
      SyncService.syncNow();
      _addedOk('تمت إضافة $sku للمخزون');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    }
  }

  Future<void> _sell() async {
    try {
      final q = double.parse(saleQty.text.trim().isEmpty ? '1' : saleQty.text.trim());
      final typed = saleCode.text.trim();
      if (typed.isEmpty) throw Exception('اكتب كود المنتج أو اسمه');
      if (!codeIsDigits(typed)) {
        setState(() => _saleCodeErr = codeDigitsMsg);
        throw Exception(codeDigitsMsg);
      }
      setState(() => _saleCodeErr = '');
      var target = _exactSaleCode();
      if (target == null) {
        final matches = _saleCandidates(typed);
        if (matches.isEmpty) throw Exception('لا يوجد منتج بهذا الكود أو الاسم');
        if (matches.length == 1) {
          target = '${matches.first['code']}';
        } else {
          final picked = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(backgroundColor: card,
            title: const Text('يوجد أكثر من منتج بهذا الاسم'),
            children: matches.take(8).map((r) => SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, '${r['code']}'),
              child: Text('${r['name']} — ${r['code']} (متاح ${money.format(numOf(r['quantity']))})', style: const TextStyle(fontSize: 13)),
            )).toList(),
          ));
          if (picked == null) return;
          target = picked;
        }
      }
      // السعر من المخزون مش من الشاشة: بنبعت null عشان السجل ياخد سعر بيع الصنف
      Map<String, Object?>? targetRow;
      for (final r in rows) { if ('${r['code']}' == target) { targetRow = r; break; } }
      if (numOf(targetRow?['sale_price']) <= 0) throw Exception('الصنف ملوش سعر بيع. عدّل السعر من المخزون الأول');
      await ShopDb.instance.recordSale(target, q);
      saleCode.clear(); saleQty.clear(); salePrice.clear(); _lockedPrice = '';
      await refresh();
      SyncService.syncNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم تسجيل البيع وتحديث المخزون')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    }
  }

  Future<void> _editProduct(Map<String, Object?> r) async {
    final nameC = TextEditingController(text: '${r['name']}');
    final qtyC = TextEditingController(text: money.format(numOf(r['quantity'])));
    final costC = TextEditingController(text: money.format(numOf(r['avg_cost'])));
    final priceC = TextEditingController(text: money.format(numOf(r['sale_price'])));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('تعديل ${r['code']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: nameC, decoration: const InputDecoration(labelText: 'اسم الصنف')),
        const SizedBox(height: 8),
        TextField(controller: qtyC, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))], decoration: const InputDecoration(labelText: 'الكمية')),
        const SizedBox(height: 8),
        TextField(controller: costC, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))], decoration: InputDecoration(labelText: 'متوسط التكلفة')),
        SizedBox(height: 8),
        TextField(controller: priceC, keyboardType: TextInputType.numberWithOptions(decimal: true), inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))], decoration: InputDecoration(labelText: 'سعر البيع')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kConfirmFill, foregroundColor: Colors.white), child: Text('حفظ')),
      ],
    ));
    if (ok != true) { nameC.dispose(); qtyC.dispose(); costC.dispose(); priceC.dispose(); return; }
    try {
      final q = double.tryParse(qtyC.text.trim());
      final c = double.tryParse(costC.text.trim());
      final pr = double.tryParse(priceC.text.trim());
      if (q == null || c == null || pr == null) throw Exception('راجع الكمية والأسعار');
      await ShopDb.instance.updateProduct(code: '${r['code']}', name: nameC.text, qty: q, avgCost: c, salePrice: pr);
      await refresh();
      SyncService.syncNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم تعديل المنتج')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    } finally {
      nameC.dispose(); qtyC.dispose(); costC.dispose(); priceC.dispose();
    }
  }

  Future<void> _deleteProduct(String productCode, String productName) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(backgroundColor: card, titleTextStyle: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w800), contentTextStyle: TextStyle(color: navy, fontSize: 14, height: 1.6), 
      title: Text('حذف منتج'),
      content: Text('هل أنت متأكد من حذف «$productName»؟ سيحذف ذلك من السحابة أيضًا.', style: TextStyle(height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('لا')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger), child: const Text('نعم، احذف')),
      ],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.deleteProduct(productCode);
      await refresh();
      SyncService.syncNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم حذف المنتج')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    }
  }

  @override Widget build(BuildContext context) {
    final codeQuery = searchCode.text.trim().toLowerCase();
    final nameQuery = searchName.text.trim();
    final filtered = rows.where((r) {
      final codeMatch = codeQuery.isEmpty || '${r['code']}'.toLowerCase().contains(codeQuery);
      final nameMatch = nameQuery.isEmpty || _nameMatches('${r['name']}', nameQuery);
      return codeMatch && nameMatch;
    }).toList();
    final stockValue = rows.fold<double>(0, (v,r) => v + numOf(r['quantity']) * numOf(r['avg_cost']));
    final soldByName = <String,double>{};
    final profitByName = <String,double>{};
    final avgNow = avgCostByCode(rows);
    for (final sale in dashboardSales) {
      final label = '${sale['product_name']}';
      soldByName[label] = (soldByName[label] ?? 0) + numOf(sale['qty']);
      profitByName[label] = (profitByName[label] ?? 0) + (saleProfitOf(sale, avgNow) ?? 0);
    }
    final topSold = soldByName.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
    final topProfit = profitByName.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
    final lowStock = rows.where((r)=>numOf(r['quantity']) > 0 && numOf(r['quantity']) <= 5).length;
    final totalUnits = rows.fold<double>(0,(v,r)=>v+numOf(r['quantity']));
    // بلوك الإضافة والبيع بيسكرول مع الصفحة — مفيش تثبيت فوق المحتوى
    if (widget.embedded) {
      return Directionality(textDirection: TextDirection.rtl, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: _sectionChildren()));
    }
    return Directionality(textDirection: TextDirection.rtl, child: ListView(key: const PageStorageKey('home-scroll'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: kFabClear), children: _sectionChildren()));
  }

  /// نفس الكروت ونفس الدوال — اللي بيتغير بس أنهي كارت يظهر في أنهي صفحة.
  List<Widget> _sectionChildren() {
    Widget box(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(12, 2, 12, 6), child: Card(elevation: 0, color: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 8), child: child)));
    switch (widget.section) {
      case 'add':
        return [box(_addBar())];
      case 'sell':
        return [box(_saleBar()), _salesLog()];
      default:
        return [
          box(Column(children: [_addBar(), const SizedBox(height: 4), _saleBar()])),
          _salesLog(),
          ManagementPage(embedded: true),
        ];
    }
  }

  /// خانة التاريخ في سجل المبيعات: يوم بس — الترتيب في الخلفية بالوقت الكامل.
  String _saleDay(Object? raw) {
    final dt = DateTime.tryParse('${raw ?? ''}');
    if (dt == null) return '-';
    return DateFormat('dd/MM/yyyy').format(dt.toLocal());
  }

  String _lastUpdateLabel(Object? raw) {
    final dt = DateTime.tryParse('${raw ?? ''}');
    if (dt == null) return '-';
    return DateFormat('yyyy/MM/dd').format(dt.toLocal());
  }

  Widget _saleField(TextEditingController c, String hint, {bool number = false, ValueChanged<String>? onChanged}) => TextField(
    controller: c,
    onChanged: onChanged,
    style: TextStyle(fontSize: 13),
    keyboardType: number ? TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
    inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
    decoration: InputDecoration(hintText: hint, hintStyle: TextStyle(fontSize: 12), filled: true, fillColor: fieldBg, isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
  );

  /// أيقونة سكان شكلية — ديكور بس، مش مربوطة بأي وظيفة ولا كاميرا.
  Widget _scanIcon() => Padding(padding: const EdgeInsets.only(left: 8, right: 2), child: Icon(Icons.qr_code_scanner, size: 17, color: muted));

  Widget _barField(TextEditingController c, String hint, {bool number = false, bool scan = false, bool max4 = false, ValueChanged<String>? onChanged, String? errorText, VoidCallback? onScan}) => TextField(
    controller: c,
    onChanged: onChanged,
    style: const TextStyle(fontSize: 13.5),
    keyboardType: number ? TextInputType.numberWithOptions(decimal: true) : (max4 ? TextInputType.number : TextInputType.text),
    inputFormatters: codeFieldFormatters(number: number, max4: max4),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12),
      errorText: errorText,
      errorStyle: TextStyle(fontSize: 10.5, color: danger),
      filled: true,
      fillColor: fieldBg,
      isDense: true,
      prefixIcon: scan ? _scanIcon() : null,
      prefixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      suffixIcon: onScan == null ? null : _scanChip(onScan, compact: true),
      suffixIconConstraints: onScan == null ? null : const BoxConstraints(minWidth: 32, minHeight: 32),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    ),
  );

/// إجمالي البيع = سعر بيع الصنف × الكمية. الكمية الفاضية أو الصفر بتتحسب ١.
  /// زر «امسح» اللي جوه الخانة: مساحة ثابتة فمايزحش الكلام.
  Widget _scanChip(VoidCallback onTap, {bool compact = false, bool tiny = false}) => IconButton(
    tooltip: 'مسح باركود',
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
    icon: Icon(Icons.qr_code_scanner, size: 17, color: sage),
    onPressed: onTap,
  );

  /// خانة في كارت البيع/المرتجع: نفس شكل الصورة اللي بعتها المستخدم.
  Widget _cardField(TextEditingController c, String hint, {IconData? icon, bool number = false, bool max4 = false, String? errorText, ValueChanged<String>? onChanged, VoidCallback? onScan, bool readOnly = false, String? prefixText, VoidCallback? onTap}) => TextField(
    controller: c,
    readOnly: readOnly,
    canRequestFocus: !readOnly,
    onTap: onTap,
    onChanged: onChanged,
    style: const TextStyle(fontSize: 13.5),
    keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : (max4 ? TextInputType.number : TextInputType.text),
    inputFormatters: codeFieldFormatters(number: number, max4: max4),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13, color: muted),
      errorText: errorText,
      prefixText: prefixText,
      prefixStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: muted),
      errorStyle: TextStyle(fontSize: 10.5, color: danger),
      filled: true,
      fillColor: readOnly ? softFill : fieldBg,
      isDense: true,
      prefixIcon: icon == null ? null : Icon(icon, size: 19, color: muted),
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      suffixIcon: onScan == null ? null : _scanChip(onScan),
      suffixIconConstraints: onScan == null ? null : const BoxConstraints(minWidth: 32, minHeight: 32),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: sage, width: 1.2)),
    ),
  );

  /// كارت البيع: كارت واحد — كود الصنف، اسم الصنف، الكمية والسعر جنب بعض، وزرار بيع بعرض الكارت.
  Widget _saleBar() => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.0, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _cardField(saleCode, 'كود الصنف', max4: true, errorText: _saleCodeErr.isEmpty ? null : _saleCodeErr, onChanged: _onSaleCodeChanged, onScan: _scanForSale),
    const SizedBox(height: 10),
    _cardField(saleName, 'اسم الصنف', icon: Icons.inventory_2_outlined, onChanged: _onSaleNameChanged),
    const SizedBox(height: 10),
    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_lockedPrice.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 5, right: 2), child: Text('الكمية :', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: muted))),
        _cardField(saleQty, 'الكمية', number: true, onTap: _selectAllQty, onChanged: (_) => unawaited(_lockSalePrice(saleCode.text))),
      ])),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (salePrice.text.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 5, right: 2), child: Text('السعر :', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: muted))),
        _cardField(salePrice, 'السعر', readOnly: true),
      ])),
    ]),
    const SizedBox(height: 14),
    SizedBox(height: 48, child: FilledButton(
      onPressed: _sell,
      style: FilledButton.styleFrom(backgroundColor: kHomeActionColor, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      child: const Text('بيع', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
    )),
  ]));

  /// الباركود اللي اتقرأ ومستني يتسجل مع الصنف الجديد.
  String _pendingBarcode = '';

  /// بيفتح شاشة المسح ويرجع الباركود (أو null).
  Future<String?> _scanBarcode() async {
    try {
      final r = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScanPage()));
      return (r == null || r.trim().isEmpty) ? null : r.trim();
    } catch (e) {
      logIt('MartIQ scan open: $e');
      return null;
    }
  }

  /// مسح من كارت البيع: لو الباركود معروف بيفتح الصنف بكوده، ولو مش معروف بيسأل يضيفه.
  Future<void> _scanForSale() async {
    final b = await _scanBarcode();
    if (b == null || !mounted) return;
    final p = await ShopDb.instance.productByBarcode(b);
    if (!mounted) return;
    if (p != null) {
      final c = '${p['code']}';
      setState(() { saleCode.text = c; saleName.text = '${p['name']}'; _saleItemName = '${p['name']}'; _saleCodeErr = ''; });
      await _onSaleCodeChanged(c);
      return;
    }
    final add = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.7),
      title: const Text('الصنف غير مسجّل'),
      content: Text('الباركود $b غير مرتبط بأي صنف في المخزون. هل تريد إضافته الآن؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: kHomeActionColor, foregroundColor: Colors.white), child: const Text('إضافة صنف')),
      ],
    ));
    if (add == true && mounted) {
      setState(() => _pendingBarcode = b);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: Duration(seconds: 2), content: Text('تم تسجيل الباركود — أكمل الاسم والسعر في «إضافة صنف»')));
    }
  }

  /// مسح من بار الإضافة: باركود معروف بيملّي كود الصنف واسمه (يعني بنزوّد عليه)،
  /// وباركود جديد بيتسجل مع الصنف اللي هيتضاف.
  Future<void> _scanForAdd() async {
    final b = await _scanBarcode();
    if (b == null || !mounted) return;
    final hit = await ShopDb.instance.productByBarcode(b);
    if (!mounted) return;
    if (hit != null) {
      final c = '${hit['code']}';
      setState(() {
        code.text = c;
        name.text = '${hit['name']}';
        _nameAuto = false;
        _pendingBarcode = b;
        _codeErr = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text('الباركود مرتبط بـ «${hit['name']}» وستُضاف الكمية إليه')));
      return;
    }
    final owner = await ShopDb.instance.barcodeOwner(b);
    if (!mounted) return;
    if (owner != null && owner.isNotEmpty) {
      // الباركود متسجل في المترجم: بنجيب الكود الرباعي واسم الصنف منه ونملّي الخانات
      final src = await ShopDb.instance.findSourceProduct(owner);
      if (!mounted) return;
      final nm = '${src?['product_name'] ?? ''}'.trim();
      setState(() {
        code.text = owner;
        if (nm.isNotEmpty) name.text = nm;
        _nameAuto = false;
        _pendingBarcode = b;
        _codeErr = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text(nm.isEmpty ? 'الكود $owner — اكتب اسم الصنف' : 'تم جلب «$nm» بالكود $owner')));
      return;
    }
    // باركود جديد تمامًا: شاشة المخزون هي اللي بتولّد له كود رباعي وتفتح تاب «كود المنتج»
    if (widget.onNewBarcode == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text('الباركود $b غير مسجَّل — سجّله من تبويب «كود المنتج»')));
      return;
    }
    await widget.onNewBarcode!(b);
  }

  /// بار إضافة المخزون: بلوك من سطرين — (الكود بأيقونة سكان ديكور + الصنف)، ثم (الكمية + الشراء + البيع + إضافة).
  Widget _addBar() => Padding(
    padding: const EdgeInsets.only(top: 10),
    // نفس سبب كارت المبيعات: خط الموبايل المكبر بيضيق الحقول فالعنوان بيتقطع
    child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.0, child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.add_box_outlined, color: Color(0xFF547C91), size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text('إضافة صنف', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy))),
        ]),
        if (_pendingBarcode.isNotEmpty) Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(Icons.qr_code_2, size: 16, color: sage),
            const SizedBox(width: 6),
            Expanded(child: Text(_pendingBarcode, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: navy, letterSpacing: .6))),
            InkWell(onTap: () => setState(() => _pendingBarcode = ''), child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.close, size: 15, color: muted))),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(flex: 4, child: _barField(code, 'الكود', max4: true, onScan: _scanForAdd, errorText: _codeErr.isEmpty ? null : _codeErr, onChanged: (v) { setState(() => _checkCode(code, (e) => _codeErr = e, newCode: true)); if (codeIsDigits(v) || v.trim().isEmpty) _fillNameFromSource(v); })),
          const SizedBox(width: 6),
          Expanded(flex: 6, child: _barField(name, 'الصنف', onChanged: (_) => _nameAuto = false)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(flex: 3, child: _barField(qty, 'الكمية', number: true)),
          const SizedBox(width: 6),
          Expanded(flex: 4, child: _barField(cost, 'سعر الشراء', number: true)),
          const SizedBox(width: 6),
          Expanded(flex: 4, child: _barField(price, 'سعر البيع', number: true)),
        ]),
        const SizedBox(height: 10),
        SizedBox(height: 47, child: FilledButton(onPressed: save, style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('إضافة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)))),
      ]),
    )),
  );

  /// حذف عملية بيع: تأكيد، وبعدها الصف بيتشال والكمية ترجع للمخزون في transaction واحدة.
  /// تصفير كل المبيعات: تأكيد واحد واضح، وحذف ناعم بيتزامن مع السحابة.
  Future<void> _clearSales() async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: const Text('تصفير المبيعات'),
      content: const Text('ستحذف كل عمليات البيع من القائمة ومن السحابة، ولن يتغير المخزون. إن كانت هناك مرتجعات مبيعات مسجلة فيجب تصفيرها قبل ذلك. هل تريد المتابعة؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('نعم، صفر')),
      ],
    ));
    if (ok != true) return;
    try {
      final n = await ShopDb.instance.clearSales();
      await refresh();
      SyncService.syncNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(n == 0 ? 'لا توجد مبيعات للتصفير' : 'تم تصفير المبيعات')));
    } catch (e) {
      logIt('MartIQ clear sales: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    }
  }

  /// إعادة بيعة اترفضت لأن المخزون خلص على جهاز تاني.
  Future<void> _retryRejectedSale(Map<String, Object?> r) async {
    try {
      await ShopDb.instance.recordSale('${r['code']}', numOf(r['qty']), customPrice: r['unit_price'] == null ? null : numOf(r['unit_price']));
      await ShopDb.instance.dropRejectedSale((r['id'] as num).toInt());
      await refresh();
      SyncService.syncNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم تسجيل عملية البيع من جديد')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    }
  }

  Future<void> _deleteSale(Map<String, Object?> r) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: card,
      titleTextStyle: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
      contentTextStyle: TextStyle(color: navy, fontSize: 13.5, height: 1.6),
      title: const Text('حذف عملية بيع'),
      content: Text('سنحذف العملية «${r['product_name']}» وتعاد الكمية ${money.format(numOf(r['qty']))} إلى المخزون. هل تريد المتابعة؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: danger, foregroundColor: onDanger), child: const Text('احذف'))],
    ));
    if (ok != true) return;
    try {
      await ShopDb.instance.deleteSale((r['id'] as num).toInt());
      await refresh();
      SyncService.syncNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(duration: const Duration(seconds: 1), content: Text('تم حذف العملية وعادت الكمية إلى المخزون')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 1), content: Text(friendlyError(e))));
    }
  }

  /// سجل المبيعات: بار ملخص + جدول (أول ١٠ صفوف + عرض المزيد) + حذف في آخر كل صف.
  Widget _salesLog() => SalesLogCard(
        sales: salesRows,
        products: rows,
        shown: salesShown,
        onMore: () => setState(() => salesShown = pagedMore(salesShown, salesRows.length)),
        onLess: () => setState(() => salesShown = pagedLess(salesShown)),
        onDelete: _deleteSale,
        onRetry: _retryRejectedSale,
      );


  /// تاريخ العملية: يوم/شهر/سنة + الساعة:الدقيقة (وقت محلي).
  String _saleStamp(Object? raw) {
    final d = DateTime.tryParse('${raw ?? ''}');
    return d == null ? '' : DateFormat('dd/MM/yyyy HH:mm').format(d.toLocal());
  }

  Widget _miniDashboardCard(String title, String value, String subtitle, IconData icon, Color accent, List<double> samples) {
    final maxValue = samples.isEmpty ? 1.0 : samples.fold<double>(0,(a,b)=>a>b?a:b);
    return Container(
      height: 112,
      padding: EdgeInsets.all(10),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: line), boxShadow: [BoxShadow(color: navy.withOpacity(.035), blurRadius: 10, offset: Offset(0,3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, size: 17, color: accent), SizedBox(width: 5), Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted, fontWeight: FontWeight.w600))) ]),
        SizedBox(height: 7),
        Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy))),
        Row(children: [Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, color: muted))), SizedBox(width: 5), ...List.generate(3,(i){final v=i<samples.length?samples[i]:0.0; return Container(width: 5, height: 7 + (maxValue<=0?0:(v/maxValue)*13), margin: const EdgeInsets.only(left: 3), decoration: BoxDecoration(color: accent.withOpacity(.35 + i*.2), borderRadius: BorderRadius.circular(4)));})]),
      ]),
    );
  }
}

class _ChartValue { final String label; final double value; final String unit; const _ChartValue(this.label,this.value,this.unit); }

/// كارت سجل المبيعات: ستة أعمدة (الأوردر، الصنف، الكمية، سعر البيع، الإيراد، الربح).
class SalesLogCard extends StatelessWidget {
  final List<Map<String, Object?>> sales;
  final List<Map<String, Object?>> products;
  final int shown;
  final VoidCallback onMore;
  final VoidCallback onLess;
  final void Function(Map<String, Object?>) onDelete;
  final void Function(Map<String, Object?>) onRetry;
  const SalesLogCard({super.key, required this.sales, required this.products, required this.shown, required this.onMore, required this.onLess, required this.onDelete, required this.onRetry});

  static String _dayLabel(Object? raw) {
    final d = DateTime.tryParse('${raw ?? ''}');
    return d == null ? '' : DateFormat('dd/MM/yyyy HH:mm').format(d.toLocal());
  }

  /// عمود التاريخ في الجدول: يوم/شهر/سنة بس (الوقت الكامل في «تفاصيل»)
  static String _dateOnly(Object? raw) {
    final d = DateTime.tryParse('${raw ?? ''}');
    return d == null ? '' : DateFormat('yyyy/MM/dd').format(d.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    // الإيراد = الكمية × سعر البيع، والربح = الكمية × (سعر البيع − متوسط التكلفة في المخزون)
    final avgByCode = <String, double>{ for (final p in products) '${p['code']}': numOf(p['avg_cost']) };
    double? saleRevenue(Map<String, Object?> r) {
      if (r['revenue'] != null) return numOf(r['revenue']);
      if (r['unit_price'] == null) return null;
      return numOf(r['qty']) * numOf(r['unit_price']);
    }

    double? saleProfit(Map<String, Object?> r) {
      if (r['unit_price'] == null) return null;
      final code = '${r['code']}';
      // متوسط التكلفة من صف الصنف في المخزون (نفس اللي شاشة المخزون بتعرضه)،
      // ولو الصنف تم حذف نرجع للتكلفة المحفوظة على البيعة
      final avg = avgByCode.containsKey(code) ? avgByCode[code] : (r['unit_cost'] == null ? null : numOf(r['unit_cost']));
      if (avg == null) return null;
      return numOf(r['qty']) * (numOf(r['unit_price']) - avg);
    }

    bool isRejected(Map<String, Object?> r) => ((r['rejected'] as int?) ?? 0) == 1;
    final liveRows = sales.where((r) => !isRejected(r)).toList();
    final totalRevenue = liveRows.fold<double>(0, (v, r) => v + (saleRevenue(r) ?? 0));
    final totalProfit = liveRows.fold<double>(0, (v, r) => v + (saleProfit(r) ?? 0));
    final noCost = liveRows.where((r) => saleProfit(r) == null).length;
    final visible = sales.take(shown).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: lineColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: softFill, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.receipt_long_outlined, size: 18, color: navy),
              const SizedBox(width: 8),
              Text('المبيعات', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: navy)),
            ]),
            const SizedBox(height: 6),
            // Wrap بدل سطرين مقصوصين: على خط مكبر الإجمالي بينزل سطر تاني بدل ما يتقطع
            Wrap(spacing: 14, runSpacing: 2, children: [
              Text('إجمالي الإيراد ${money.format(totalRevenue)}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: navy)),
              Text('إجمالي الربح ${money.format(totalProfit)}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: sage)),
            ]),
          ]),
        ),
        if (sales.isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text('لا توجد عمليات بيع مسجلة بعد.', style: TextStyle(fontSize: 12.5, color: muted)))
        else ...[
          // جدول بأعمدة ثابتة: الصنف | الكمية | القيمة | التاريخ | أزرار
          LayoutBuilder(builder: (context, box) {
            final sc = textScaleOf(context);
            // كل الأعمدة راجعة بعرض مريح: الصنف (سطرين والتاريخ تحته) ثم رقم
            // الأوردر والكود والكمية والقيمة والإيراد والربح والأزرار.
            // لو الأعمدة مش بتوسع على عرض الشاشة الجدول بيتمرر أفقي، ومفيش عمود بيتشال.
            // عرض الأعمدة مضبوط إن الجدول كله يقعد جوه الكارت من غير أي قص
            // رقم الأوردر نزل تحت اسم الصنف، فالأعمدة كلها بقت واسعة ومفيش قص
            final nameW = 88 * sc, codeW = 30 * sc, qtyW = 28 * sc;
            final revW = 62 * sc, profitW = 54 * sc, actW = 44 * sc;
            final baseW = (nameW + codeW + qtyW + revW + profitW + actW) + 16;
            final slack = box.maxWidth - baseW;
            final nameColW = slack > 0 ? nameW + slack : nameW;
            final totalW = slack > 0 ? box.maxWidth : baseW;
            Widget head(String txt, double w, {TextAlign align = TextAlign.center}) => SizedBox(
              width: w,
              child: Text(txt, textAlign: align, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 9.5 * sc, fontWeight: FontWeight.w800, color: navy)),
            );
            Widget numCell(String txt, double w, {Color? color}) => SizedBox(
              width: w,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(txt, textAlign: TextAlign.center, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 10 * sc, fontWeight: FontWeight.w700, color: color ?? navy))),
            );
            void details(Map<String, Object?> r) {
              final rev = saleRevenue(r);
              final profit = saleProfit(r);
              showDialog<void>(context: context, builder: (ctx) => AlertDialog(
                backgroundColor: card,
                title: Text('تفاصيل البيعة', style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
                content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الصنف: ${r['product_name'] ?? '-'}', style: TextStyle(color: navy, fontSize: 13)),
                  Text('الكود: ${r['code'] ?? '-'}', style: TextStyle(color: navy, fontSize: 13)),
                  Text('الكمية: ${money.format(numOf(r['qty']))}', style: TextStyle(color: navy, fontSize: 13)),
                  Text('القيمة: ${rev == null ? '—' : money.format(rev)}', style: TextStyle(color: navy, fontSize: 13)),
                  Text('الربح: ${profit == null ? '—' : money.format(profit)}', style: TextStyle(color: navy, fontSize: 13)),
                  Text('التاريخ: ${_dayLabel(r['created_at'])}', style: TextStyle(color: navy, fontSize: 13)),
                ]),
                actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('تمام'))],
              ));
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: totalW,
                child: Column(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    color: softFill,
                    child: Row(children: [
                      head('الصنف', nameColW, align: TextAlign.right),
                      head('الكود', codeW),
                      head('الكمية', qtyW),
                      head('الإيراد', revW),
                      head('الربح', profitW),
                      head('', actW),
                    ]),
                  ),
                  for (var i = 0; i < visible.length; i++)
                    Builder(builder: (context) {
                      final r = visible[i];
                      final rev = saleRevenue(r);
                      final profit = saleProfit(r);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: line)),
                          color: i.isOdd ? softFill.withValues(alpha: .45) : null,
                        ),
                        child: Row(children: [
                          SizedBox(width: nameColW, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text('${r['product_name']}', maxLines: 2, softWrap: true, style: TextStyle(fontSize: 11 * sc, height: 1.25, color: navy)),
                            const SizedBox(height: 1),
                            Text('${r['order_no'] ?? '—'} · ${_dateOnly(r['created_at'])}', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9 * sc, color: isRejected(r) ? danger : muted)),
                          ])),
                          numCell('${r['code'] ?? ''}', codeW),
                          numCell(money.format(numOf(r['qty'])), qtyW),
                          numCell(rev == null ? '—' : money.format(rev), revW),
                          numCell(profit == null ? '—' : money.format(profit), profitW),
                          SizedBox(width: actW, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => details(r), child: Icon(Icons.info_outline, size: 15 * sc, color: muted)),
                            SizedBox(width: 10 * sc),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => isRejected(r) ? onRetry(r) : onDelete(r),
                              child: Icon(isRejected(r) ? Icons.refresh : Icons.delete_outline, size: 15 * sc, color: isRejected(r) ? sage : danger),
                            ),
                          ])),
                        ]),
                      );
                    }),
                ]),
              ),
            );
          }),
          if (noCost > 0)
            Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), child: Text('$noCost عملية دون تكلفة معروفة، وغير محسوبة في الربح', style: TextStyle(fontSize: 10.5, color: muted))),
          pagerControls(total: sales.length, shown: shown, onMore: onMore, onLess: onLess),
        ],
      ]),
    );
  }
}
/// بداية الأسبوع الميلادي (الأحد) لليوم اللي فيه التاريخ ده، من ١٢:٠٠ ص.
DateTime calendarWeekStart(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday % 7));

/// بداية الشهر الميلادي (أول يوم فيه) من ١٢:٠٠ ص.
DateTime calendarMonthStart(DateTime d) => DateTime(d.year, d.month, 1);

/// المصروفات المدفوعة اللي تاريخ دفعها داخل الفترة.
/// تاريخ الدفع هو `due_date` (خانة «تاريخ الدفع»)، والصفوف القديمة اللي ملهاش تاريخ
/// بتتحسب بتاريخ تسجيلها `created_at`. المصروف غير المدفوع مش بيتخصم خالص.
double paidExpensesIn(List<Map<String, Object?>> rows, DateTime from, DateTime to) {
  var total = 0.0;
  for (final r in rows) {
    if (((r['paid'] as int?) ?? 0) != 1) continue;
    if (((r['deleted'] as int?) ?? 0) == 1) continue;
    final raw = '${r['due_date'] ?? ''}'.trim();
    final dt = DateTime.tryParse(raw.isNotEmpty ? raw : '${r['created_at'] ?? ''}')?.toLocal();
    if (dt == null) continue;
    if (!dt.isBefore(from) && dt.isBefore(to)) total += numOf(r['amount']);
  }
  return total;
}

class AnalyticsPage extends StatefulWidget { const AnalyticsPage({super.key}); @override State<AnalyticsPage> createState() => _AnalyticsPageState(); }

/// ألوان لوحة التحليلات — من الموك أب المعتمد.
// ألوان لوحة التحليلات: نفس الموك أب في الفاتح، وبتتبع لوحة الوضع المظلم في الداكن.
bool get _dashDark => activePalette.value == darkPalette;
Color get _dashBg => _dashDark ? bg : const Color(0xFFF4F6F5);
Color get _dashCard => _dashDark ? card : const Color(0xFFFFFFFF);
Color get _dashHead => _dashDark ? softFill : const Color(0xFFE9EEF1);
Color get _dashNavy => _dashDark ? navy : _dashBarText;
Color get _dashSlate => _dashDark ? muted : _dashAxis;
Color get _dashBrand => _dashDark ? brandBlue : const Color(0xFF2E86CD);
Color get _dashPill => _dashDark ? fieldBg : const Color(0xFFDFE5E3);
// خطوط الشارت ونصوصه
Color get _dashGrid => _dashDark ? line : const Color(0xFFE6EBE9);
Color get _dashAxis => _dashDark ? muted : const Color(0xFF537C90);
Color get _dashZeroLine => _dashDark ? line : const Color(0xFFC9D3D0);
Color get _dashBarText => _dashDark ? navy : const Color(0xFF1F3449);
// خلفية مربعات الأيقونات الصغيرة في الكروت
Color get _dashIconBg => _dashDark ? const Color(0xFF2C4A64) : const Color(0xFF1F3449);

class _AnalyticsPageState extends State<AnalyticsPage> {
  String period = 'month';
  DateTime? customFrom, customTo;
  List<Map<String, Object?>> products = [], sales = [], expenses = [], returns = [];
  bool loading = true;

  @override void initState() {
    super.initState();
    refreshTick.addListener(_reload);
    dataRevision.addListener(_reload);
    // التحليلات بتقرا من الداتابيز المحلية: لازم تتحدث بعد السحب كمان
    AccountStore.instance.revision.addListener(_reload);
    _load();
  }
  @override void dispose() {
    refreshTick.removeListener(_reload);
    dataRevision.removeListener(_reload);
    AccountStore.instance.revision.removeListener(_reload);
    super.dispose();
  }
  void _reload() { if (mounted) _load(); }

  Future<void> _load() async {
    try {
      final db = ShopDb.instance.db;
      final p = await ShopDb.instance.products();
      final s = await db.query('sales', where: 'deleted = 0', orderBy: 'created_at ASC');
      final e = await db.query('expenses', where: 'deleted = 0', orderBy: 'created_at ASC');
      final r = await db.query('returns', where: 'deleted = 0', orderBy: 'created_at ASC');
      if (mounted) setState(() { products = p; sales = s; expenses = e; returns = r; loading = false; });
    } catch (err) {
      logIt('MartIQ analytics load: $err');
      if (mounted) setState(() => loading = false);
    }
  }

  DateTime get _today { final n = DateTime.now(); return DateTime(n.year, n.month, n.day); }

  /// حدود الفترة ميلادية: اليوم الحالي، الأسبوع من الأحد للسبت، الشهر من أوله لآخره.
  DateTime get _from {
    switch (period) {
      case 'day': return _today;
      case 'week': return calendarWeekStart(_today);
      case 'custom': final f = customFrom ?? calendarMonthStart(_today); return DateTime(f.year, f.month, f.day);
      default: return calendarMonthStart(_today);
    }
  }

  DateTime get _to {
    switch (period) {
      case 'day': return _today.add(const Duration(days: 1));
      case 'week': return calendarWeekStart(_today).add(const Duration(days: 7));
      case 'custom': final t = customTo ?? _today; return DateTime(t.year, t.month, t.day).add(const Duration(days: 1));
      default: return DateTime(_today.year, _today.month + 1, 1);
    }
  }

  /// الفترة السابقة على نفس المنطق الميلادي: الأسبوع اللي فات، الشهر اللي فات، اليوم اللي فات.
  DateTime get _prevFrom {
    switch (period) {
      case 'day': return _today.subtract(const Duration(days: 1));
      case 'week': return calendarWeekStart(_today).subtract(const Duration(days: 7));
      case 'custom': return _from.subtract(Duration(days: _days));
      default: return DateTime(_today.year, _today.month - 1, 1);
    }
  }

  int get _days { final d = _to.difference(_from).inDays; return d < 1 ? 1 : d; }

  List<Map<String, Object?>> _inRange(List<Map<String, Object?>> rows, DateTime from, DateTime to) {
    final out = <Map<String, Object?>>[];
    for (final r in rows) {
      final dt = DateTime.tryParse('${r['created_at']}');
      if (dt == null) continue;
      final local = dt.toLocal();
      if (!local.isBefore(from) && local.isBefore(to)) out.add(r);
    }
    return out;
  }

  double _revenue(List<Map<String, Object?>> rows, List<Map<String, Object?>> rets) =>
      rows.fold<double>(0, (v, r) => v + saleRevenueOf(r)) - rets.fold<double>(0, (v, r) => v + numOf(r['amount']));

  double _gross(List<Map<String, Object?>> rows, List<Map<String, Object?>> rets, Map<String, double> avg) =>
      rows.fold<double>(0, (v, r) => v + (saleProfitOf(r, avg) ?? 0)) + rets.fold<double>(0, (v, r) => v + numOf(r['profit_delta']));

  double _expenses(List<Map<String, Object?>> rows) => rows.fold<double>(0, (v, r) => v + numOf(r['amount']));

  String _pct(double cur, double prev) {
    // الفترة السابقة قريبة من الصفر: النسبة مش ذات معنى، بنعرض شرطة
    if (prev.abs() < 1) return '—';
    final v = (cur - prev) / prev.abs() * 100;
    if (v.abs() > 999) return '—';
    return '${v.abs().toStringAsFixed(1)}%';
  }

  List<double> _daily(List<Map<String, Object?>> rows, DateTime from, DateTime to, List<Map<String, Object?>> rets) {
    final n = to.difference(from).inDays;
    final out = List<double>.filled(n < 1 ? 1 : n, 0);
    for (final r in rows) {
      final dt = DateTime.tryParse('${r['created_at']}')?.toLocal();
      if (dt == null) continue;
      final i = dt.difference(from).inDays;
      if (i >= 0 && i < out.length) out[i] += saleRevenueOf(r);
    }
    for (final r in rets) {
      final dt = DateTime.tryParse('${r['created_at']}')?.toLocal();
      if (dt == null) continue;
      final i = dt.difference(from).inDays;
      if (i >= 0 && i < out.length) out[i] -= numOf(r['amount']);
    }
    return out;
  }

  List<String> _axisLabels(DateTime from, int count) {
    if (count <= 1) return [DateFormat('d/M').format(from)];
    final picks = <String>[];
    for (var i = 0; i < 5; i++) {
      final idx = (count - 1) * i ~/ 4;
      picks.add(DateFormat('d/M').format(from.add(Duration(days: idx))));
    }
    return picks;
  }

  List<double> _weeklyProfit(List<Map<String, Object?>> rows, List<Map<String, Object?>> rets, List<Map<String, Object?>> allExpenses, Map<String, double> avg, DateTime from, DateTime to) {
    final buckets = 4;
    final total = to.difference(from).inDays.toDouble();
    final out = List<double>.filled(buckets, 0);
    int? bucketOf(DateTime dt) {
      final idx = ((dt.difference(from).inMinutes / (total * 24 * 60)) * buckets).floor().clamp(0, buckets - 1);
      return idx;
    }
    void add(Map<String, Object?> r, double v) {
      final dt = DateTime.tryParse('${r['created_at']}')?.toLocal();
      if (dt == null) return;
      out[bucketOf(dt)!] += v;
    }
    for (final r in rows) add(r, saleProfitOf(r, avg) ?? 0);
    for (final r in rets) add(r, numOf(r['profit_delta']));
    // المصروفات بنفس قاعدة صافي الربح: المدفوع بس، وبتاريخ الدفع (وإلا تاريخ التسجيل)
    for (final r in allExpenses) {
      if (((r['paid'] as int?) ?? 0) != 1) continue;
      if (((r['deleted'] as int?) ?? 0) == 1) continue;
      final raw = '${r['due_date'] ?? ''}'.trim();
      final dt = DateTime.tryParse(raw.isNotEmpty ? raw : '${r['created_at'] ?? ''}')?.toLocal();
      if (dt == null) continue;
      out[bucketOf(dt)!] += -numOf(r['amount']);
    }
    return out;
  }

  void _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: DateTimeRange(start: _from, end: _to.subtract(const Duration(days: 1))),
      builder: (ctx, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox()),
    );
    if (picked == null) return;
    setState(() { period = 'custom'; customFrom = picked.start; customTo = picked.end; });
  }

  Widget _filterBar() {
    final items = <List<String>>[
      ['day', 'اليوم'],
      ['week', 'هذا الأسبوع'],
      ['month', 'هذا الشهر'],
      ['custom', 'مخصص'],
    ];
    return Row(children: [
      if (period == 'custom')
        Expanded(child: Padding(padding: EdgeInsets.only(left: 8), child: Text('${DateFormat('d/M/yyyy').format(_from)} - ${DateFormat('d/M/yyyy').format(_to.subtract(Duration(days: 1)))}', style: TextStyle(fontSize: 11.5, color: _dashSlate)))),
      for (final it in items) ...[
        Expanded(child: GestureDetector(
          onTap: () => it[0] == 'custom' ? _pickCustom() : setState(() => period = it[0]),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: period == it[0] ? kChipSelected : _dashCard,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: period == it[0] ? kChipSelected : Colors.transparent),
            ),
            child: Text(it[1], textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: period == it[0] ? Colors.white : _dashNavy)),
          ),
        )),
      ],
    ]);
  }

  Widget _card({required Widget child, EdgeInsets? padding}) => Container(
    padding: padding,
    decoration: BoxDecoration(color: _dashCard, borderRadius: BorderRadius.circular(26), boxShadow: const [BoxShadow(color: Color(0x0D1F3449), blurRadius: 14, offset: Offset(0, 4))]),
    child: child,
  );

  Widget _cardHead(String title, IconData icon, {String? pill}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(color: _dashHead, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    child: Row(children: [
      Container(width: 28, height: 28, decoration: BoxDecoration(color: _dashIconBg, borderRadius: BorderRadius.circular(9)), child: Icon(icon, size: 15, color: Colors.white)),
      const SizedBox(width: 8),
      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _dashNavy))),
      if (pill != null) Container(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: _dashCard, borderRadius: BorderRadius.circular(20)), child: Text(pill, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _dashNavy))),
    ]),
  );

  Widget _kpi(String label, String value, String sub, String badge, bool up, IconData icon, {bool points = false}) => _card(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
    child: Stack(children: [
      Positioned(top: 0, left: 0, child: Container(width: 26, height: 26, decoration: BoxDecoration(color: _dashHead, borderRadius: BorderRadius.circular(8)), child: Icon(icon, size: 14, color: _dashSlate))),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 16),
        Text(label, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.2, color: _dashSlate, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _dashNavy))),
        const SizedBox(height: 6),
        Center(child: Builder(builder: (_) {
          // المظلم: ألوان التطبيق بدرجات هادية (استيل/نيفي مطفي) — الفاتح زي ما هو
          final bg = _dashDark ? (up ? const Color(0xFF1E3A33) : const Color(0xFF32262A)) : (up ? const Color(0xFFE3F0E9) : const Color(0xFFFBE6E4));
          final fg = _dashDark ? (up ? const Color(0xFF7FAF9C) : const Color(0xFFC79A9A)) : (up ? const Color(0xFF2E7D5B) : const Color(0xFFB3261E));
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(badge, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: fg)),
              const SizedBox(width: 2),
              Icon(up ? Icons.arrow_upward : Icons.arrow_downward, size: 9, color: fg),
            ]),
          );
        })),
        const SizedBox(height: 4),
        Text(sub, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 8.5, color: _dashSlate)),
      ]),
    ]),
  );

  Widget _salesCard(List<double> cur, List<double> prev, List<String> labels, int days, {double? chartHeight, TextStyle? labelStyle}) {
    final chart = CustomPaint(painter: _LineTrendPainter(current: cur, previous: prev, labels: labels, navy: _dashNavy, slate: _dashSlate, labelStyle: labelStyle));
    return _card(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _cardHead('المبيعات على الفترة', Icons.show_chart, pill: '$days يوم'),
        Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(height: chartHeight ?? 150, child: chart)),
      ]),
    );
  }

  Widget _topCard(List<Map<String, Object?>> top, double totalRev, {bool expand = false}) => _card(
    padding: EdgeInsets.zero,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _cardHead('أعلى 5 أصناف', Icons.sell_outlined, pill: totalRev <= 0 ? '0% من المبيعات' : '${((top.fold<double>(0, (v, e) => v + numOf(e['rev'])) / totalRev) * 100).toStringAsFixed(1)}% من المبيعات'),
      if (expand) Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 12), child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i < top.length; i++) ...[
          Row(children: [
            Container(width: 18, height: 18, alignment: Alignment.center, decoration: BoxDecoration(color: _dashHead, borderRadius: BorderRadius.circular(6)), child: Text('${i + 1}', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: _dashNavy))),
            const SizedBox(width: 7),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${top[i]['name']}', maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w700, color: _dashNavy)),
              Text('${money.format(numOf(top[i]['qty']))} قطعة', style: TextStyle(fontSize: 9.5, color: _dashSlate)),
            ])),
            const SizedBox(width: 8),
            SizedBox(width: 86, child: Text('${money.format(numOf(top[i]['rev']))} $curSym', textAlign: TextAlign.left, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _dashNavy))),
          ]),
          const SizedBox(height: 5),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: numOf(top.first['rev']) <= 0 ? 0 : (numOf(top[i]['rev']) / numOf(top.first['rev'])).clamp(0.0, 1.0), minHeight: 4, backgroundColor: _dashPill, valueColor: AlwaysStoppedAnimation<Color>(_dashSlate))),
          const SizedBox(height: 8),
        ],
        if (top.isEmpty) Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('لا توجد مبيعات في هذه الفترة', style: TextStyle(fontSize: 11.5, color: _dashSlate))),
      ]))) else Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 12), child: Column(children: [
        for (var i = 0; i < top.length; i++) ...[
          Row(children: [
            Container(width: 18, height: 18, alignment: Alignment.center, decoration: BoxDecoration(color: _dashHead, borderRadius: BorderRadius.circular(6)), child: Text('${i + 1}', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: _dashNavy))),
            const SizedBox(width: 7),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${top[i]['name']}', maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w700, color: _dashNavy)),
              Text('${money.format(numOf(top[i]['qty']))} قطعة', style: TextStyle(fontSize: 9.5, color: _dashSlate)),
            ])),
            const SizedBox(width: 8),
            SizedBox(width: 86, child: Text('${money.format(numOf(top[i]['rev']))} $curSym', textAlign: TextAlign.left, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _dashNavy))),
          ]),
          const SizedBox(height: 5),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: numOf(top.first['rev']) <= 0 ? 0 : (numOf(top[i]['rev']) / numOf(top.first['rev'])).clamp(0.0, 1.0), minHeight: 4, backgroundColor: _dashPill, valueColor: AlwaysStoppedAnimation<Color>(_dashSlate))),
          const SizedBox(height: 8),
        ],
        if (top.isEmpty) Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('لا توجد مبيعات في هذه الفترة', style: TextStyle(fontSize: 11.5, color: _dashSlate))),
      ])),
    ]),
  );

  /// تفصيل صافي الربح: إيراد، تكلفة البضاعة، إجمالي الربح، المصروفات المدفوعة، صافي الربح.
  /// نفس الحساب المستخدم في كل شاشات التقارير: `paidExpensesIn` لمصروفات الشهر المدفوعة.
  Widget _breakdownCard(double revenue, double cogs, double gross, double expensesPaid, double net) {
    Widget row(String label, String value, {bool strong = false, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: strong ? _dashNavy : _dashSlate, fontWeight: strong ? FontWeight.w800 : FontWeight.w600))),
        Text(value, style: TextStyle(fontSize: strong ? 13 : 12.5, fontWeight: strong ? FontWeight.w800 : FontWeight.w700, color: color ?? _dashNavy)),
      ]),
    );
    return _card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _cardHead('تفصيل الربح', Icons.receipt_long, pill: '${money.format(net)} $curSym'),
        const SizedBox(height: 4),
        row('الإيراد', '${money.format(revenue)} $curSym'),
        Divider(height: 1, color: _dashPill),
        row('تكلفة البضاعة', '${money.format(cogs)} $curSym'),
        Divider(height: 1, color: _dashPill),
        row('إجمالي الربح', '${money.format(gross)} $curSym'),
        Divider(height: 1, color: _dashPill),
        row('المصروفات المدفوعة', '${money.format(expensesPaid)} $curSym'),
        Divider(height: 1, color: _dashPill),
        row('صافي الربح', '${money.format(net)} $curSym', strong: true, color: net < 0 ? const Color(0xFFB3261E) : _dashNavy),
      ]),
    );
  }

  Widget _profitCard(List<double> weekly, double avg, double totalProfit, double expensesTotal, double revenueTotal, {double? chartHeight, TextStyle? labelStyle}) {
    final chart = CustomPaint(painter: _BarsTrendPainter(values: weekly, average: avg, slate: _dashSlate, navy: _dashNavy, pill: _dashPill, labelStyle: labelStyle));
    return _card(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _cardHead('اتجاه الربح', Icons.bar_chart, pill: '${money.format(totalProfit)} $curSym'),
        Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 8), child: SizedBox(height: chartHeight ?? 150, child: chart)),
        Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 10), child: Text('المصروفات ${money.format(expensesTotal)} $curSym من المبيعات (${revenueTotal <= 0 ? 0 : (expensesTotal / revenueTotal * 100).toStringAsFixed(1)}%)', textAlign: TextAlign.center, style: TextStyle(fontSize: 9.5, color: _dashSlate))),
      ]),
    );
  }


  static const List<String> _arDays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  String _dayName(DateTime d) => _arDays[(d.weekday - 1).clamp(0, 6)];

  /// إحصائيات فترة كاملة + الفترة السابقة اللي قبلها بنفس الطول.
  Map<String, Object?> _stats(DateTime from, DateTime to, Map<String, double> avg) {
    final days = to.difference(from).inDays;
    final span = days < 1 ? 1 : days;
    // الفترة السابقة بنفس المنطق الميلادي: اليوم اللي فات، الأسبوع اللي فات، الشهر اللي فات
    final prevFrom = span == 1
      ? from.subtract(const Duration(days: 1))
      : (span == 7 ? from.subtract(const Duration(days: 7)) : DateTime(from.year, from.month - 1, 1));
    final cur = _inRange(sales, from, to);
    final curRet = _inRange(returns, from, to).where((r) => '${r['kind']}' == 'sale').toList();
    final exp = _inRange(expenses, from, to);
    final prev = _inRange(sales, prevFrom, from);
    final prevRet = _inRange(returns, prevFrom, from).where((r) => '${r['kind']}' == 'sale').toList();
    final prevExp = _inRange(expenses, prevFrom, from);
    final revenue = _revenue(cur, curRet);
    final expPaid = paidExpensesIn(expenses, from, to);
    final prevExpPaid = paidExpensesIn(expenses, prevFrom, from);
    final gross = _gross(cur, curRet, avg);
    final net = gross - expPaid;
    final prevRevenue = _revenue(prev, prevRet);
    final prevNet = _gross(prev, prevRet, avg) - prevExpPaid;
    final byDay = <DateTime, double>{};
    final byProduct = <String, double>{};
    for (final r in cur) {
      final dt = DateTime.tryParse('${r['created_at']}')?.toLocal();
      if (dt != null) {
        final d = DateTime(dt.year, dt.month, dt.day);
        byDay[d] = (byDay[d] ?? 0) + saleRevenueOf(r);
      }
      final n = '${r['product_name']}';
      byProduct[n] = (byProduct[n] ?? 0) + saleRevenueOf(r);
    }
    DateTime? bestDay;
    var bestVal = 0.0;
    for (final e in byDay.entries) { if (e.value > bestVal) { bestVal = e.value; bestDay = e.key; } }
    String bestProduct = '—';
    var bestProductVal = 0.0;
    for (final e in byProduct.entries) { if (e.value > bestProductVal) { bestProductVal = e.value; bestProduct = e.key; } }
    return {
      'revenue': revenue, 'net': net, 'invoices': cur.length,
      'cogs': revenue - gross, 'gross': gross, 'expensesPaid': expPaid,
      'margin': revenue <= 0 ? 0.0 : net / revenue * 100,
      'prevRevenue': prevRevenue, 'prevNet': prevNet, 'prevInvoices': prev.length,
      'expenses': expPaid, 'bestDay': bestDay, 'bestDayValue': bestVal,
      'bestProduct': bestProduct, 'bestProductValue': bestProductVal,
      'avgInvoice': cur.isEmpty ? 0.0 : revenue / cur.length,
    };
  }

  String _summary(Map<String, Object?> s) {
    final bestDay = s['bestDay'] as DateTime?;
    final prevNet = numOf(s['prevNet']);
    final net = numOf(s['net']);
    final parts = <String>[];
    if (bestDay != null && numOf(s['bestDayValue']) > 0) {
      parts.add('أعلى مبيعات يوم ${_dayName(bestDay)} ${DateFormat('d/M').format(bestDay)} بقيمة ${money.format(numOf(s['bestDayValue']))} $curSym');
    }
    if (prevNet.abs() >= 1) {
      final up = net >= prevNet;
      parts.add('صافي الربح ${up ? 'زاد' : 'قل'} ${_pct(net, prevNet)} عن الفترة السابقة');
    } else if (net != 0) {
      parts.add('صافي الربح ${money.format(net)} $curSym');
    }
    if (parts.isEmpty) return 'لا توجد حركة كافية في هذه الفترة بعد.';
    return '${parts.join('، ')}.';
  }

  String _reportText(String label, DateTime from, DateTime to, Map<String, double> avg) {
    final s = _stats(from, to, avg);
    final b = StringBuffer()
      ..writeln('تقرير $label — ${DateFormat('d/M/yyyy').format(from)} إلى ${DateFormat('d/M/yyyy').format(to.subtract(const Duration(days: 1)))}')
      ..writeln('إجمالي المبيعات: ${money.format(numOf(s['revenue']))} $curSym')
      ..writeln('صافي الربح: ${money.format(numOf(s['net']))} $curSym')
      ..writeln('هامش الربح: ${numOf(s['margin']).toStringAsFixed(1)}%')
      ..writeln('عدد العمليات: ${money.format(numOf(s['invoices']))}')
      ..writeln('متوسط الفاتورة: ${money.format(numOf(s['avgInvoice']))} $curSym')
      ..writeln('إجمالي المصروفات: ${money.format(numOf(s['expenses']))} $curSym')
      ..writeln('أعلى صنف: ${s['bestProduct']} (${money.format(numOf(s['bestProductValue']))} $curSym)')
      ..writeln(_summary(s));
    return b.toString();
  }

  Widget _insightCard(String label, DateTime from, DateTime to, Map<String, double> avg) {
    final s = _stats(from, to, avg);
    final revenue = numOf(s['revenue']);
    final net = numOf(s['net']);
    return _card(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) {
          final byCode = <String, Map<String, Object?>>{};
          for (final row in _inRange(sales, from, to)) {
            final c = '${row['code']}';
            final e = byCode.putIfAbsent(c, () => {'name': '${row['product_name']}', 'rev': 0.0});
            e['rev'] = numOf(e['rev']) + saleRevenueOf(row);
          }
          final top = byCode.values.toList()..sort((a, b) => numOf(b['rev']).compareTo(numOf(a['rev'])));
          final best = s['bestDay'] as DateTime?;
          return _PeriodReportPage(
            label: label, from: from, to: to, stats: s, summary: _summary(s),
            rangeLine: label == 'اليوم'
              ? 'اليوم ${DateFormat('d/M/yyyy').format(from)}'
              : (label == 'الأسبوع'
                ? 'من ${DateFormat('d/M/yyyy').format(from)} إلى ${DateFormat('d/M/yyyy').format(to.subtract(const Duration(days: 1)))}'
                : 'من يوم ${DateFormat('d/M/yyyy').format(from)} إلى ${DateFormat('d/M/yyyy').format(to.subtract(const Duration(days: 1)))}'),
            shareText: _reportText(label, from, to, avg),
            pctRevenue: _pct(revenue, numOf(s['prevRevenue'])), pctNet: _pct(net, numOf(s['prevNet'])),
            bestDay: best == null ? '—' : '${_dayName(best)} ${DateFormat('d/M').format(best)} (${money.format(numOf(s['bestDayValue']))} $curSym)',
            top: top.take(5).toList(),
          );
        })),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: _dashPill, borderRadius: BorderRadius.circular(20)), child: Text('تقرير $label', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _dashNavy))),
              const Spacer(),
              Text('${DateFormat('d/M').format(from)} - ${DateFormat('d/M').format(to.subtract(Duration(days: 1)))}', style: TextStyle(fontSize: 10.5, color: _dashSlate)),
              const SizedBox(width: 4),
              Icon(Icons.chevron_left, size: 16, color: _dashSlate),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _miniStat('إجمالي المبيعات', '${money.format(revenue)} $curSym')),
              Expanded(child: _miniStat('صافي الربح', '${money.format(net)} $curSym', color: net < 0 ? const Color(0xFFB3261E) : _dashNavy)),
              Expanded(child: _miniStat('عدد العمليات', money.format(numOf(s['invoices'])))),
            ]),
            const SizedBox(height: 10),
            Container(padding: EdgeInsets.all(10), decoration: BoxDecoration(color: _dashHead, borderRadius: BorderRadius.circular(14)), child: Text(_summary(s), style: TextStyle(fontSize: 11, height: 1.6, color: _dashNavy))),
          ]),
        ),
      ),
    );
  }

  Widget _miniStat(String k, String v, {Color? color}) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
    Text(k, style: TextStyle(fontSize: 10, color: _dashSlate)),
    const SizedBox(height: 3),
    Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color ?? _dashNavy)),
  ]);

  List<Widget> _reportCards(Map<String, double> avg) {
    final today = _today;
    return [
      _insightCard('اليوم', today, today.add(const Duration(days: 1)), avg),
      const SizedBox(height: 12),
      _insightCard('الأسبوع', today.subtract(const Duration(days: 6)), today.add(const Duration(days: 1)), avg),
      const SizedBox(height: 12),
      _insightCard('الشهر', today.subtract(const Duration(days: 29)), today.add(const Duration(days: 1)), avg),
    ];
  }

  @override Widget build(BuildContext context) {
    if (loading) return Container(color: _dashBg, child: const Center(child: CircularProgressIndicator()));
    final avg = avgCostByCode(products);
    final from = _from, to = _to;
    final cur = _inRange(sales, from, to);
    final curRet = _inRange(returns, from, to).where((r) => '${r['kind']}' == 'sale').toList();
    final curExp = _inRange(expenses, from, to);
    final prevTo = from;
    final prevFrom = _prevFrom;
    final prev = _inRange(sales, prevFrom, prevTo);
    final prevRet = _inRange(returns, prevFrom, prevTo).where((r) => '${r['kind']}' == 'sale').toList();
    final prevExp = _inRange(expenses, prevFrom, prevTo);

    final revenue = _revenue(cur, curRet);
    final prevRevenue = _revenue(prev, prevRet);
    final gross = _gross(cur, curRet, avg);
    final expPaid = paidExpensesIn(expenses, from, to);
    final net = gross - expPaid;
    final prevNet = _gross(prev, prevRet, avg) - paidExpensesIn(expenses, prevFrom, prevTo);
    final invoices = cur.length;
    final prevInvoices = prev.length;
    final margin = revenue <= 0 ? 0.0 : net / revenue * 100;
    final prevMargin = prevRevenue <= 0 ? 0.0 : prevNet / prevRevenue * 100;

    final daily = _daily(cur, from, to, curRet);
    final prevDaily = _daily(prev, prevFrom, prevTo, prevRet);
    final labels = _axisLabels(from, _days);

    final byCode = <String, Map<String, Object?>>{};
    for (final s in cur) {
      final c = '${s['code']}';
      final e = byCode.putIfAbsent(c, () => {'name': '${s['product_name']}', 'qty': 0.0, 'rev': 0.0});
      e['qty'] = numOf(e['qty']) + numOf(s['qty']);
      e['rev'] = numOf(e['rev']) + saleRevenueOf(s);
    }
    final top = byCode.values.toList()..sort((a, b) => numOf(b['rev']).compareTo(numOf(a['rev'])));
    final top5 = top.take(5).toList();

    final weekly = _weeklyProfit(cur, curRet, expenses, avg, from, to);
    final weeklyAvg = weekly.isEmpty ? 0.0 : weekly.fold<double>(0, (a, b) => a + b) / weekly.length;

    final noData = sales.isEmpty && expenses.isEmpty && products.isEmpty;
    if (noData) {
      return Container(color: _dashBg, child: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('لا توجد أرقام متاحة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _dashNavy)),
        const SizedBox(height: 8),
        Text('سجّل مبيعات أو مصروفات أولًا، ثم اضغط «تحليل».', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.6, color: _dashSlate)),
      ]))));
    }

    final kpis = <Widget>[
      _kpi('إجمالي المبيعات', '${money.format(revenue)} $curSym', 'من الفترة السابقة', _pct(revenue, prevRevenue), revenue >= prevRevenue, Icons.point_of_sale_outlined),
      _kpi('صافي الربح', '${money.format(net)} $curSym', 'من الفترة السابقة', _pct(net, prevNet), net >= prevNet, Icons.savings_outlined),
      _kpi('عدد الفواتير', money.format(invoices.toDouble()), 'من الفترة السابقة', _pct(invoices.toDouble(), prevInvoices.toDouble()), invoices >= prevInvoices, Icons.receipt_long_outlined),
      _kpi('هامش الربح', '${margin.toStringAsFixed(1)}%', 'من الفترة السابقة', '${(margin - prevMargin).abs().toStringAsFixed(1)} نقطة', margin >= prevMargin, Icons.percent, points: true),
    ];

    final axisStyle = DefaultTextStyle.of(context).style;
    return Container(
      color: _dashBg,
      child: LayoutBuilder(builder: (ctx, c) {
        final landscape = c.maxWidth > c.maxHeight;
        if (landscape) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
            child: Column(children: [
              Row(children: [
                Expanded(child: _filterBar()),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _InsightReportsPage(avg: avg, cards: _reportCards(avg)))),
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11), decoration: BoxDecoration(color: _dashCard, borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFFE3E8E6))), child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.assessment_outlined, size: 15, color: _dashNavy),
                    const SizedBox(width: 6),
                    Text('التقارير', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _dashNavy)),
                  ])),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [for (final k in kpis) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: k))]),
              const SizedBox(height: 10),
              IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(flex: 5, child: _salesCard(daily, prevDaily, labels, _days, chartHeight: 230, labelStyle: axisStyle)),
                const SizedBox(width: 8),
                Expanded(flex: 4, child: _profitCard(weekly, weeklyAvg, net, expPaid, revenue, chartHeight: 230, labelStyle: axisStyle)),
                const SizedBox(width: 8),
                Expanded(flex: 4, child: _topCard(top5, revenue, expand: true)),
              ])),
            ]),
          );
        }
        return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, kFabClear), children: [
          _filterBar(),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: kpis[0]), const SizedBox(width: 8), Expanded(child: kpis[1])]),
          const SizedBox(height: 8),
          Row(children: [Expanded(child: kpis[2]), const SizedBox(width: 8), Expanded(child: kpis[3])]),
          const SizedBox(height: 12),
          _breakdownCard(revenue, revenue - gross, gross, expPaid, net),
          const SizedBox(height: 12),
          _salesCard(daily, prevDaily, labels, _days, labelStyle: axisStyle),
          const SizedBox(height: 12),
          _topCard(top5, revenue),
          const SizedBox(height: 12),
          _profitCard(weekly, weeklyAvg, net, expPaid, revenue, labelStyle: axisStyle),
          const SizedBox(height: 18),
          Row(children: [Icon(Icons.assessment_outlined, size: 18, color: _dashNavy), SizedBox(width: 6), Text('التقارير', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _dashNavy))]),
          const SizedBox(height: 10),
          ..._reportCards(avg),
        ]));
      }),
    );
  }
}

/// صفحة تقرير فترة واحدة: كل الأرقام + المقارنة + أفضل يوم + أعلى الأصناف + مشاركة.
class _PeriodReportPage extends StatelessWidget {
  const _PeriodReportPage({required this.label, required this.from, required this.to, required this.stats, required this.summary, required this.shareText, required this.pctRevenue, required this.pctNet, required this.bestDay, required this.top, required this.rangeLine});
  final String label;
  final String rangeLine;
  final DateTime from, to;
  final Map<String, Object?> stats;
  final String summary, shareText, pctRevenue, pctNet, bestDay;
  final List<Map<String, Object?>> top;

  @override Widget build(BuildContext context) {
    final revenue = numOf(stats['revenue']);
    final net = numOf(stats['net']);
    Widget line(String k, String v, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(child: Text(k, style: TextStyle(fontSize: 12.5, color: _dashSlate))),
        Text(v, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color ?? _dashNavy)),
      ]),
    );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _dashBg,
        appBar: AppBar(
          title: Text('تقرير $label'),
          backgroundColor: _dashBg,
          foregroundColor: _dashNavy,
          elevation: 0,
          actions: [IconButton(onPressed: () => Share.share(shareText), icon: const Icon(Icons.ios_share, size: 20))],
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 20), children: [
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: _dashCard, borderRadius: BorderRadius.circular(26)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(rangeLine, style: TextStyle(fontSize: 11.5, color: _dashSlate)),
            const SizedBox(height: 10),
            line('إجمالي المبيعات', '${money.format(revenue)} $curSym'),
            line('صافي الربح', '${money.format(net)} $curSym', color: net < 0 ? const Color(0xFFB3261E) : _dashNavy),
            line('هامش الربح', '${numOf(stats['margin']).toStringAsFixed(1)}%'),
            line('عدد العمليات', money.format(numOf(stats['invoices']))),
            line('متوسط الفاتورة', '${money.format(numOf(stats['avgInvoice']))} $curSym'),
            line('إجمالي المصروفات', '${money.format(numOf(stats['expenses']))} $curSym'),
            line('مقارنة المبيعات بالفترة السابقة', pctRevenue),
            line('مقارنة الربح بالفترة السابقة', pctNet),
            const Divider(height: 20),
            line('أفضل يوم', bestDay),
            line('أعلى صنف', '${stats['bestProduct']}'),
          ])),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: _dashCard, borderRadius: BorderRadius.circular(26)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('أعلى 5 أصناف', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _dashNavy)),
            const SizedBox(height: 8),
            if (top.isEmpty) Text('لا توجد مبيعات في هذه الفترة', style: TextStyle(fontSize: 11.5, color: _dashSlate)),
            for (var i = 0; i < top.length; i++) Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Text('${i + 1}. ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _dashNavy)),
                Expanded(child: Text('${top[i]['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: _dashNavy))),
                Text('${money.format(numOf(top[i]['rev']))} $curSym', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _dashNavy)),
              ]),
            ),
          ])),
          const SizedBox(height: 12),
          Container(padding: EdgeInsets.all(14), decoration: BoxDecoration(color: _dashHead, borderRadius: BorderRadius.circular(20)), child: Text(summary, style: TextStyle(fontSize: 12, height: 1.7, color: _dashNavy))),
        ]),
      ),
    );
  }
}

/// صفحة التقارير في الوضع الأفقي: تفتح من زر، مش جزء من شاشة الداشبورد.
class _InsightReportsPage extends StatelessWidget {
  const _InsightReportsPage({required this.avg, required this.cards});
  final Map<String, double> avg;
  final List<Widget> cards;
  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _dashBg,
      appBar: AppBar(title: const Text('التقارير'), backgroundColor: _dashBg, foregroundColor: _dashNavy, elevation: 0),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 20), children: cards),
    ),
  );
}

/// رسم خط المبيعات: الخط الحالي متصل، والفترة السابقة متقطع، مع شبكة وأرقام.
class _LineTrendPainter extends CustomPainter {
  _LineTrendPainter({required this.current, required this.previous, required this.labels, required this.navy, required this.slate, this.labelStyle});
  final List<double> current, previous;
  final List<String> labels;
  final Color navy, slate;
  final TextStyle? labelStyle;

  @override void paint(Canvas canvas, Size size) {
    const leftPad = 34.0, bottomPad = 18.0, topPad = 6.0;
    final w = size.width - leftPad, h = size.height - bottomPad - topPad;
    if (w <= 0 || h <= 0) return;
    var maxV = 0.0;
    for (final v in [...current, ...previous]) { if (v > maxV) maxV = v; }
    if (maxV <= 0) maxV = 1;
    final grid = Paint()..color = _dashGrid..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + h - (h * i / 3);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + w, y), grid);
      final tp = TextPainter(text: TextSpan(text: _short(maxV * i / 3), style: (labelStyle ?? const TextStyle()).copyWith(fontSize: 8, color: _dashAxis)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    List<Offset> pts(List<double> vals) {
      if (vals.isEmpty) return const [];
      final n = vals.length;
      return [for (var i = 0; i < n; i++) Offset(leftPad + (n == 1 ? w / 2 : w * i / (n - 1)), topPad + h - (vals[i].clamp(0, maxV) / maxV) * h)];
    }
    final prevPts = pts(previous);
    final dash = Paint()..color = slate.withValues(alpha: .55)..strokeWidth = 1.4..style = PaintingStyle.stroke;
    if (prevPts.length > 1) {
      final path = Path()..moveTo(prevPts.first.dx, prevPts.first.dy);
      for (final p in prevPts.skip(1)) { path.lineTo(p.dx, p.dy); }
      _dashed(canvas, path, dash);
    }
    final curPts = pts(current);
    if (curPts.length > 1) {
      final line = Path()..moveTo(curPts.first.dx, curPts.first.dy);
      for (final p in curPts.skip(1)) { line.lineTo(p.dx, p.dy); }
      final fill = Path.from(line)..lineTo(curPts.last.dx, topPad + h)..lineTo(curPts.first.dx, topPad + h)..close();
      canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [navy.withValues(alpha: .10), navy.withValues(alpha: .01)]).createShader(Rect.fromLTWH(leftPad, topPad, w, h)));
      canvas.drawPath(line, Paint()..color = navy..strokeWidth = 2..style = PaintingStyle.stroke);
    }
    final axisStyle = (labelStyle ?? const TextStyle()).copyWith(fontSize: 8, color: _dashAxis);
    for (var i = 0; i < labels.length; i++) {
      final tp = TextPainter(text: TextSpan(text: labels[i], style: axisStyle), textDirection: TextDirection.rtl)..layout();
      final x = (leftPad + w * i / (labels.length - 1)) - tp.width / 2;
      tp.paint(canvas, Offset(x.clamp(leftPad, leftPad + w - tp.width), size.height - tp.height));
    }
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final end = (d + 5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += 9;
      }
    }
  }

  String _short(double v) => NumberFormat('#,##0').format(v);

  @override bool shouldRepaint(covariant _LineTrendPainter old) => old.current != current || old.previous != previous;
}

/// رسم أعمدة اتجاه الربح مع خط متوسط متقطع.
class _BarsTrendPainter extends CustomPainter {
  _BarsTrendPainter({required this.values, required this.average, required this.slate, required this.navy, required this.pill, this.labelStyle});
  final List<double> values;
  final double average;
  final Color slate, navy, pill;
  final TextStyle? labelStyle;

  @override void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const leftPad = 34.0, bottomPad = 16.0, topPad = 8.0;
    final w = size.width - leftPad, h = size.height - bottomPad - topPad;
    if (w <= 0 || h <= 0) return;
    var maxV = 0.0, minV = 0.0;
    for (final v in values) { if (v > maxV) maxV = v; if (v < minV) minV = v; }
    if (average > maxV) maxV = average;
    if (maxV <= 0 && minV == 0) maxV = 1;
    final span = (maxV - minV) == 0 ? 1.0 : (maxV - minV);
    double yOf(double v) => topPad + h - ((v - minV) / span) * h;
    final grid = Paint()..color = _dashGrid..strokeWidth = 1;
    for (final gv in <double>[maxV, (maxV + minV) / 2, minV]) {
      final y = yOf(gv);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + w, y), grid);
      final tp = TextPainter(text: TextSpan(text: NumberFormat('#,##0').format(gv), style: (labelStyle ?? const TextStyle()).copyWith(fontSize: 8, color: _dashAxis)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    if (minV < 0) {
      final zeroY = yOf(0);
      canvas.drawLine(Offset(leftPad, zeroY), Offset(leftPad + w, zeroY), Paint()..color = _dashZeroLine..strokeWidth = 1);
    }
    final maxIdx = values.indexOf(values.reduce((a, b) => a > b ? a : b));
    final barW = (w / values.length) * 0.55;
    final zeroY = yOf(0);
    for (var i = 0; i < values.length; i++) {
      final cx = leftPad + (w / values.length) * (i + 0.5);
      final vy = yOf(values[i].clamp(minV, maxV));
      final top = vy < zeroY ? vy : zeroY;
      final bottom = vy < zeroY ? zeroY : vy;
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(cx - barW / 2, top, barW, (bottom - top).clamp(1.0, h)), const Radius.circular(6));
      canvas.drawRRect(rect, Paint()..color = values[i] < 0 ? slate.withValues(alpha: .55) : (i == maxIdx ? navy : slate));
      final tp = TextPainter(text: TextSpan(text: NumberFormat('#,##0').format(values[i]), style: (labelStyle ?? const TextStyle()).copyWith(fontSize: 8.5, color: _dashBarText, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
      final ty = values[i] < 0 ? bottom + 1 : top - tp.height - 2;
      tp.paint(canvas, Offset(cx - tp.width / 2, ty));
    }
    if (average > 0) {
      final y = yOf(average);
      final p = Paint()..color = slate.withValues(alpha: .6)..strokeWidth = 1.2;
      var x = leftPad;
      while (x < leftPad + w) {
        canvas.drawLine(Offset(x, y), Offset((x + 5).clamp(leftPad, leftPad + w), y), p);
        x += 9;
      }
    }
  }

  @override bool shouldRepaint(covariant _BarsTrendPainter old) => old.values != values || old.average != average;
}

/// «دليل الاستخدام»: صفحة واحدة، خانة بحث فوق، وكل قسم كارت بيتفتح ويتقفل.
/// النص كله جاي من guide_content.dart، مفيش أي نص مكتوب هنا.
class UsageGuidePage extends StatefulWidget {
  const UsageGuidePage({super.key});
  @override State<UsageGuidePage> createState() => _UsageGuidePageState();
}

class _UsageGuidePageState extends State<UsageGuidePage> {
  final TextEditingController _query = TextEditingController();
  final Set<int> _openSections = <int>{0};

  static const List<String> _arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  static String _arNum(int n) => n.toString().split('').map((d) => _arDigits[int.parse(d)]).join();

  @override void dispose() { _query.dispose(); super.dispose(); }

  bool get _searching => _query.text.trim().isNotEmpty;

  List<int> get _visible {
    final q = _normalizeSearchText(_query.text);
    if (q.isEmpty) return [for (var i = 0; i < guideSections.length; i++) i];
    final out = <int>[];
    for (var i = 0; i < guideSections.length; i++) {
      final s = guideSections[i];
      final hay = _normalizeSearchText('${s.title} ${s.subtitle} ${s.steps.join(' ')}');
      if (hay.contains(q)) out.add(i);
    }
    return out;
  }

  @override Widget build(BuildContext context) {
    final visible = _visible;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(centerTitle: true, title: const Text('دليل الاستخدام', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
        body: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
          Container(
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
            child: TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontSize: 13.5, color: navy),
              decoration: InputDecoration(
                hintText: 'ابحث في الدليل...',
                hintStyle: TextStyle(fontSize: 13, color: muted),
                filled: true,
                fillColor: card,
                isDense: true,
                suffixIcon: _query.text.isEmpty
                  ? Icon(Icons.search, size: 19, color: muted)
                  : IconButton(tooltip: 'مسح', icon: Icon(Icons.close, size: 18, color: muted), onPressed: () => setState(_query.clear)),
                suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: brandFill, width: 1.2)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 26), child: Text('لا توجد نتائج مطابقة.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted)))
          else
            for (final i in visible) _sectionCard(i),
        ]),
      ),
    );
  }

  Widget _sectionCard(int i) {
    final s = guideSections[i];
    final open = _searching || _openSections.contains(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: open ? softFill : card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          // قسم واحد مفتوح بس: فتح قسم بيقفل اللي قبله، والضغط على المفتوح بيقفله
          onTap: () => setState(() {
            if (_openSections.contains(i)) {
              _openSections.clear();
            } else {
              _openSections
                ..clear()
                ..add(i);
            }
          }),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: open ? brandFill : line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  Text(s.title, textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy)),
                  const SizedBox(height: 3),
                  Text(s.subtitle, textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, color: muted)),
                ])),
                const SizedBox(width: 8),
                Padding(padding: const EdgeInsets.only(top: 2), child: Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 20, color: muted)),
              ]),
              if (open) ...[
                const SizedBox(height: 10),
                Divider(height: 1, color: line),
                const SizedBox(height: 10),
                for (var k = 0; k < s.steps.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('${_arNum(k + 1)}. ${s.steps[k]}', textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, height: 1.7, color: navy)),
                  ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  /// عدد أيام الأسبوع الميلادي والشهر الميلادي من بدايتهما لليوم الحالي (شاملة اليوم).
  static int get _weekDays => DateTime.now().difference(calendarWeekStart(DateTime.now())).inDays + 1;
  static int get _monthDays => DateTime.now().difference(calendarMonthStart(DateTime.now())).inDays + 1;

  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تقرير')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 20), children: [
        _reportTile(context, 'تقرير يومي', 'ملخص اليوم: كم اشتريت وبعت وربحت', 0),
        _reportTile(context, 'تقرير أسبوعي', 'الأرقام نفسها على مدى الأسبوع الميلادي', _weekDays),
        _reportTile(context, 'تقرير شهري', 'الشهر الميلادي كاملًا + نصائح للمخزون', _monthDays),
      ]),
    ),
  );

  Widget _reportTile(BuildContext context, String title, String subtitle, int days) => Card(
    elevation: 0, color: card, margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: line)),
    child: ListTile(
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: navy)),
      subtitle: Text(subtitle, style: TextStyle(color: muted, fontSize: 12)),
      trailing: Icon(Icons.chevron_left, color: muted),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReportViewPage(days: days))),
    ),
  );
}

/// تقرير واحد: بيتقرا زي صفحة مطبوعة، وفوقه زر تحديث.
class ReportViewPage extends StatefulWidget {
  final int days;
  const ReportViewPage({super.key, this.days = 0});
  @override State<ReportViewPage> createState() => _ReportViewPageState();
}

class _ReportViewPageState extends State<ReportViewPage> {
  bool loading = true;
  double bought = 0, sold = 0, profit = 0, returns = 0, expenses = 0, units = 0;
  int saleCount = 0;
  List<Map<String, Object?>> lowStock = [];
  List<Map<String, Object?>> idle = [];
  String bestName = '';
  double bestQty = 0;

  String get _title => widget.days == 0 ? 'تقرير يومي' : (widget.days <= 7 ? 'تقرير أسبوعي' : 'تقرير شهري');

  @override void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() => loading = true);
    final days = widget.days == 0 ? 1 : widget.days;
    List<Map<String, Object?>> sales = [], products = [], rets = [], moves = [], exps = [];
    try { sales = await ShopDb.instance.sales(days: days); } catch (e) { logIt('MartIQ report sales: $e'); }
    try { products = await ShopDb.instance.products(); } catch (e) { logIt('MartIQ report products: $e'); }
    try { rets = await ShopDb.instance.returnsSince(days); } catch (e) { logIt('MartIQ report returns: $e'); }
    try { moves = await ShopDb.instance.movesSince(days); } catch (e) { logIt('MartIQ report moves: $e'); }
    try { exps = await ShopDb.instance.expenses(days: days); } catch (e) { logIt('MartIQ report expenses: $e'); }

    final saleReturns = rets.where((r) => '${r['kind']}' == 'sale').toList();
    double sum(Iterable<Map<String, Object?>> rows, String key) => rows.fold<double>(0, (a, r) => a + numOf(r[key]));

    final b = moves.where((m) => '${m['type']}' == 'purchase' || '${m['type']}' == 'return_purchase');
    final avgR = avgCostByCode(products);
    final revenue = sales.fold<double>(0, (a, r) => a + saleRevenueOf(r)) - sum(saleReturns, 'amount');
    final profitNow = sales.fold<double>(0, (a, r) => a + (saleProfitOf(r, avgR) ?? 0)) + sum(saleReturns, 'profit_delta');
    final soldUnits = sum(sales, 'qty') - sum(saleReturns, 'qty');

    final soldByCode = <String, double>{};
    final nameByCode = <String, String>{};
    for (final s in sales) {
      final c = '${s['code']}';
      soldByCode[c] = (soldByCode[c] ?? 0) + numOf(s['qty']);
      nameByCode[c] = '${s['product_name']}';
    }
    for (final r in saleReturns) {
      final c = '${r['code']}';
      soldByCode[c] = (soldByCode[c] ?? 0) - numOf(r['qty']);
      nameByCode.putIfAbsent(c, () => '${r['product_name']}');
    }
    var bestCode = '';
    var best = 0.0;
    soldByCode.forEach((c, q) { if (q > best) { best = q; bestCode = c; } });

    final low = products.where((p) => numOf(p['quantity']) > 0 && numOf(p['quantity']) <= 5).toList()
      ..sort((a, b) => numOf(a['quantity']).compareTo(numOf(b['quantity'])));
    final noSales = products.where((p) => numOf(p['quantity']) > 0 && (soldByCode['${p['code']}'] ?? 0) <= 0).toList()
      ..sort((a, b) => numOf(b['quantity']).compareTo(numOf(a['quantity'])));

    if (!mounted) return;
    setState(() {
      bought = sum(b, 'total_cost');
      sold = revenue;
      profit = profitNow;
      returns = sum(rets, 'amount');
      expenses = sum(exps, 'amount');
      units = soldUnits;
      saleCount = sales.length;
      lowStock = low.take(5).toList();
      idle = noSales.take(5).toList();
      bestName = bestCode.isEmpty ? '' : (nameByCode[bestCode] ?? '');
      bestQty = best;
      loading = false;
    });
  }

  String _money(double v) => '${money.format(v)} $curSym';

  String get _range {
    final end = DateTime.now();
    if (widget.days == 0) return DateFormat('yyyy/MM/dd').format(end);
    final start = end.subtract(Duration(days: widget.days));
    return 'من ${DateFormat('yyyy/MM/dd').format(start)} لـ ${DateFormat('yyyy/MM/dd').format(end)}';
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, height: 1.6, color: muted))),
      const SizedBox(width: 10),
      Text(value, textDirection: TextDirection.rtl, style: TextStyle(fontSize: 14.5, height: 1.6, fontWeight: FontWeight.w800, color: navy)),
    ]),
  );

  Widget _heading(String t) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy)),
  );

  Widget _para(String t) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(t, style: TextStyle(fontSize: 14, height: 1.9, color: navy)),
  );

  List<Widget> get _body {
    final out = <Widget>[];
    if (widget.days == 0) {
      out.addAll([
        _row('اشتريت بـ', _money(bought)),
        _row('بعت بـ', _money(sold)),
        _row('أرباحك اليوم', _money(profit)),
        _row('مردودات اليوم', _money(returns)),
        _para('هذه الأرقام من العمليات المسجلة على الجهاز حتى آخر تحديث. إن أضفت شيء جديد فاضغط «تحديث التقرير» أعلاه.'),
      ]);
    } else if (widget.days == 7) {
      out.addAll([
        _row('اشتريت بـ', _money(bought)),
        _row('بعت بـ', _money(sold)),
        _row('أرباحك', _money(profit)),
        _row('المصروفات', _money(expenses)),
        _row('الصافي بعد المصروفات', _money(profit - expenses)),
        _row('عدد عمليات البيع', '${money.format(saleCount)}'),
        _row('القطع المباعة', '${money.format(units)} قطعة'),
        _row('مردودات', _money(returns)),
        if (bestName.isNotEmpty) _row('الأكثر مبيع', '$bestName (${money.format(bestQty)} قطعة)'),
      ]);
    } else {
      out.addAll([
        _row('بعت بـ', _money(sold)),
        _row('أرباحك في الشهر', _money(profit)),
        _row('المصروفات', _money(expenses)),
        _row('الصافي بعد المصروفات', _money(profit - expenses)),
        _row('اشتريت بـ', _money(bought)),
        _row('مردودات', _money(returns)),
      ]);
      out.add(_heading('يجب إعادة الشراء'));
      if (lowStock.isEmpty) {
        out.add(_para('لا يوجد صنف نفد. المخزون كما هو جيد.'));
      } else {
        for (final p in lowStock) {
          out.add(_para('• ${p['name']} — المتبقي ${money.format(numOf(p['quantity']))} بس'));
        }
      }
      out.add(_heading('أصناف راكدة لا تباع'));
      if (idle.isEmpty) {
        out.add(_para('كل الأصناف لديك تم بيعها خلال الشهر.'));
      } else {
        for (final p in idle) {
          out.add(_para('• ${p['name']} — عندك ${money.format(numOf(p['quantity']))} ولا توجد عليها مبيعات'));
        }
        out.add(_para('يمكنك عمل عرض عليها أو تخفيض سعرها قليلًا لتنشط حركتها.'));
      }
      out.add(_para('هذه النصائح مبنية على مبيعاتك ومخزونك، وليست أرقام تقديرية.'));
    }
    return out;
  }

  @override Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: loading ? null : load,
          icon: Icon(Icons.refresh, size: 18),
          label: Text('تحديث التقرير', style: TextStyle(fontWeight: FontWeight.w700)),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
        )),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: line),
          ),
          child: loading
            ? const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator()))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_title, textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy, height: 1.5)),
                const SizedBox(height: 4),
                Text(_range, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: muted)),
                const SizedBox(height: 14),
                Divider(height: 1, color: line),
                const SizedBox(height: 14),
                ..._body,
                const SizedBox(height: 18),
                Divider(height: 1, color: line),
                const SizedBox(height: 10),
                Text('MartIQ • ${AccountStore.instance.account?.shopName ?? ''}', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: muted)),
              ]),
        ),
      ])),
    ),
  );
}

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});
  @override State<CalculatorPage> createState() => _CalculatorPageState();
}

/// ذاكرة الحاسبة: بتعيش بره الشاشة، فقفل النافذة مش بيمسح الحساب.
class CalcMemory {
  static String entry = '0';
  static final List<String> tokens = <String>[];
  static bool justEvaluated = false;
  static String lastExpression = '';
}

class _CalculatorPageState extends State<CalculatorPage> {
  String get entry => CalcMemory.entry;
  set entry(String v) => CalcMemory.entry = v;
  List<String> get tokens => CalcMemory.tokens;
  bool get justEvaluated => CalcMemory.justEvaluated;
  set justEvaluated(bool v) => CalcMemory.justEvaluated = v;
  String get lastExpression => CalcMemory.lastExpression;
  set lastExpression(String v) => CalcMemory.lastExpression = v;

  String get _liveExpression {
    final parts = [...tokens];
    if (entry.isNotEmpty) parts.add(entry);
    return parts.join(' ');
  }

  String _format(double v) {
    if (!v.isFinite) return 'خطأ';
    if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
    return v.toString();
  }

  String _evaluate(List<String> parts) {
    if (parts.isEmpty) return '0';
    var acc = double.tryParse(parts.first) ?? 0;
    var i = 1;
    while (i + 1 < parts.length) {
      final op = parts[i];
      final v = double.tryParse(parts[i + 1]) ?? 0;
      switch (op) {
        case '+': acc += v; break;
        case '−': acc -= v; break;
        case '×': acc *= v; break;
        case '÷': acc = v == 0 ? double.nan : acc / v; break;
      }
      i += 2;
    }
    return _format(acc);
  }

  void press(String value) {
    setState(() {
      if (value == 'C') {
        entry = '0'; tokens.clear(); justEvaluated = false; lastExpression = '';
        return;
      }
      if (value == '⌫') {
        if (justEvaluated) { entry = '0'; justEvaluated = false; lastExpression = ''; return; }
        if (entry.isNotEmpty) {
          entry = entry.length <= 1 ? '' : entry.substring(0, entry.length - 1);
        } else if (tokens.isNotEmpty) {
          tokens.removeLast();
        }
        return;
      }
      if (value == '=') {
        if (tokens.isEmpty && (entry.isEmpty || entry == 'خطأ')) return;
        final parts = [...tokens];
        if (entry.isNotEmpty) parts.add(entry);
        lastExpression = '${parts.join(' ')} =';
        entry = _evaluate(parts);
        tokens.clear();
        justEvaluated = true;
        return;
      }
      if (['+', '−', '×', '÷'].contains(value)) {
        if (justEvaluated) { tokens.clear(); justEvaluated = false; lastExpression = ''; }
        if (entry.isNotEmpty) {
          if (tokens.length.isEven) { tokens.add(entry); tokens.add(value); } else { tokens[tokens.length - 1] = value; }
          entry = '';
        } else if (tokens.length.isOdd) {
          tokens[tokens.length - 1] = value;
        }
        return;
      }
      if (justEvaluated) { tokens.clear(); entry = '0'; justEvaluated = false; lastExpression = ''; }
      if (value == '.') {
        if (!entry.contains('.')) entry = entry.isEmpty ? '0.' : '$entry.';
      } else if (value == '00') {
        entry = entry.isEmpty || entry == '0' ? '0' : '${entry}00';
      } else {
        entry = (entry == '0' || entry.isEmpty) ? value : '$entry$value';
      }
    });
  }

  Widget _key(String label, {bool action = false, bool equals = false, int flex = 1}) => Expanded(
    flex: flex,
    child: Padding(
      padding: EdgeInsets.all(4),
      child: equals
        ? FilledButton(
            onPressed: () => press(label),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, minimumSize: const Size(0, 74), alignment: Alignment.center, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            child: Center(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 33, fontWeight: FontWeight.bold, height: 1))),
          )
        : FilledButton.tonal(
            onPressed: () => press(label),
            style: FilledButton.styleFrom(backgroundColor: action ? softFill : card, foregroundColor: navy, minimumSize: const Size(0, 74), alignment: Alignment.center, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            child: Center(child: label == '⌫'
              ? Icon(Icons.backspace_outlined, size: 26, color: navy)
              : Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 31, fontWeight: FontWeight.bold, height: 1))),
          ),
    ),
  );

  Widget _row(List<Widget> keys) => Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: keys));

  @override
  Widget build(BuildContext context) {
    final expression = justEvaluated ? lastExpression : _liveExpression;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: 28,
                child: Text(expression, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 19, color: muted)),
              ),
              SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(entry.isEmpty ? '0' : entry, textDirection: TextDirection.ltr, maxLines: 1, style: TextStyle(fontSize: 54, fontWeight: FontWeight.bold, color: navy))),
            ]),
          ),
          const SizedBox(height: 10),
          _row([_key('÷', action: true), _key('×', action: true), _key('−', action: true), _key('+', action: true)]),
          // الأرقام من الشمال لليمين ٧ ٨ ٩ / ٤ ٥ ٦ / ١ ٢ ٣ — العلامات مكانها على الشمال
          _row([_key('9'), _key('8'), _key('7'), _key('C', action: true)]),
          _row([_key('6'), _key('5'), _key('4'), _key('⌫', action: true)]),
          Expanded(
            flex: 2,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(children: [
                    _row([_key('3'), _key('2'), _key('1')]),
                    _row([_key('0', flex: 2), _key('.')]),
                  ]),
                ),
                _key('=', equals: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= «نظّم معاملاتك» =======================
/// مخزن الملاحظات: التعديل بيتحفظ محليًا فورًا، والمزامنة بترفعه مع باقي الجداول.
class NotesStore {
  NotesStore._();
  static final instance = NotesStore._();
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  Future<List<Map<String, Object?>>> all() async {
    try {
      return await ShopDb.instance.db.query('notes', where: 'deleted = 0', orderBy: 'COALESCE(updated_at, created_at) DESC');
    } catch (e) {
      logIt('MartIQ notes list: $e');
      return <Map<String, Object?>>[];
    }
  }

  Future<Map<String, Object?>?> one(int id) async {
    try {
      final rows = await ShopDb.instance.db.query('notes', where: 'id = ?', whereArgs: [id], limit: 1);
      return rows.isEmpty ? null : rows.first;
    } catch (e) {
      logIt('MartIQ notes get: $e');
      return null;
    }
  }

  Future<int> create() async {
    final now = utcIso(DateTime.now());
    final id = await ShopDb.instance.db.insert('notes', {
      'note_key': newUuid(),
      'title': '',
      'content': '{}',
      'plain_text': '',
      'created_at': now,
      'updated_at': now,
      'sync_id': newUuid(),
      'dirty': 1,
      'deleted': 0,
    });
    revision.value++;
    return id;
  }

  Future<void> save(int id, {required String title, required String content, required String plainText}) async {
    final now = utcIso(DateTime.now());
    await ShopDb.instance.db.update('notes', {
      'title': title,
      'content': content,
      'plain_text': plainText,
      'updated_at': now,
      'dirty': 1,
    }, where: 'id = ?', whereArgs: [id]);
    revision.value++;
  }

  Future<void> remove(int id) async {
    final now = utcIso(DateTime.now());
    await ShopDb.instance.db.update('notes', {'deleted': 1, 'updated_at': now, 'dirty': 1}, where: 'id = ?', whereArgs: [id]);
    revision.value++;
  }
}

/// تاريخ مختصر للملاحظات: ٢٠٢٦/١٢/٢١ ٠٥:٠٥
String noteStamp(Object? raw) {
  final d = DateTime.tryParse('${raw ?? ''}');
  if (d == null) return '';
  String two(int v) => v < 10 ? '0$v' : '$v';
  return '${d.year}/${two(d.month)}/${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
}

/// قائمة الملاحظات: بحث، إنشاء، وفتح.
class NotesListPage extends StatefulWidget {
  const NotesListPage({super.key});
  @override State<NotesListPage> createState() => _NotesListPageState();
}

class _NotesListPageState extends State<NotesListPage> {
  List<Map<String, Object?>> _items = [];
  bool _loading = true;
  String _q = '';
  final TextEditingController _search = TextEditingController();

  @override void initState() {
    super.initState();
    NotesStore.instance.revision.addListener(_load);
    _load();
  }

  @override void dispose() {
    NotesStore.instance.revision.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  bool _refreshing = false;

  Future<void> _load() async {
    final rows = await NotesStore.instance.all();
    if (!mounted) return;
    setState(() { _items = rows; _loading = false; });
  }

  Future<void> _refreshNow() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await SyncService.syncNow();
      await _load();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage()));
    if (mounted) setState(() {});
  }

  List<Map<String, Object?>> get _shown {
    final q = _q.trim();
    if (q.isEmpty) return _items;
    return _items.where((r) => '${r['title'] ?? ''}'.contains(q) || '${r['plain_text'] ?? ''}'.contains(q)).toList();
  }

  Future<void> _openNote(Map<String, Object?>? note) async {
    var id = note == null ? 0 : ((note['id'] as num?)?.toInt() ?? 0);
    var row = note;
    if (id == 0) {
      id = await NotesStore.instance.create();
      row = await NotesStore.instance.one(id);
    }
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorPage(
      noteId: id,
      initialTitle: '${row?['title'] ?? ''}',
      initialContent: '${row?['content'] ?? '{}'}',
    )));
    if (mounted) _load();
  }

  @override Widget build(BuildContext context) {
    final shown = _shown;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        centerTitle: true,
        title: brandWordmark(size: 20, weight: FontWeight.w800),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refreshing ? null : _refreshNow,
            icon: _refreshing
                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: navy))
                : Icon(Icons.refresh_rounded, color: navy),
          ),
          IconButton(tooltip: 'الإشعارات', onPressed: _openNotifications, icon: Icon(Icons.notifications_none_rounded, color: navy)),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openNote(null),
        backgroundColor: brandFill,
        foregroundColor: onBrand,
        icon: const Icon(Icons.add),
        label: const Text('ملاحظة جديدة', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _q = v),
            textInputAction: TextInputAction.search,
            style: TextStyle(fontSize: 13.5, color: navy),
            decoration: InputDecoration(
              hintText: 'ابحث في ملاحظاتك',
              hintStyle: TextStyle(fontSize: 13, color: muted),
              prefixIcon: Icon(Icons.search, size: 20, color: muted),
              filled: true,
              fillColor: card,
              contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: brandFill)),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _loading
            ? Center(child: CircularProgressIndicator(color: brandFill))
            : shown.isEmpty
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _q.trim().isEmpty ? 'لا توجد ملاحظات بعد.\nاضغط «ملاحظة جديدة» لبدء أول ملاحظة.' : 'لا توجد نتائج مطابقة للبحث.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, height: 1.9, color: muted, fontWeight: FontWeight.w600),
                  ),
                ))
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: shown.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final n = shown[i];
                    final title = '${n['title'] ?? ''}'.trim();
                    final body = '${n['plain_text'] ?? ''}'.trim();
                    return Material(
                      color: card,
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(15),
                        onTap: () => _openNote(n),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: line)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(title.isEmpty ? 'بدون عنوان' : title, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: title.isEmpty ? muted : navy)),
                            if (body.isNotEmpty) Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(body, textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, height: 1.7, color: muted)),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 7),
                              child: Text(noteStamp(n['updated_at'] ?? n['created_at']), textAlign: TextAlign.right,
                                style: TextStyle(fontSize: 10.5, color: muted)),
                            ),
                          ]),
                        ),
                      ),
                    );
                  },
                )),
        ]),
      )),
    );
  }
}

/// صفحة تحرير ملاحظة: عنوان + محرّر غني + شريط تنسيق + حفظ تلقائي.
class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({super.key, required this.noteId, required this.initialTitle, required this.initialContent});
  final int noteId;
  final String initialTitle;
  final String initialContent;
  @override State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late final TextEditingController _titleCtl;
  late final af.EditorState _editor;
  Timer? _tick;
  af.Selection? _lastSelection;
  double _availableWidth = 0;
  final FocusNode _editorFocus = FocusNode();
  String _savedTitle = '';
  String _savedContent = '';
  bool _deleting = false;

  @override void initState() {
    super.initState();
    _titleCtl = TextEditingController(text: widget.initialTitle);
    _editor = _buildState(widget.initialContent);
    _savedTitle = widget.initialTitle;
    _savedContent = jsonEncode(_editor.document.toJson());
    _editor.selectionNotifier.addListener(_rememberSelection);
    _tick = Timer.periodic(const Duration(milliseconds: 1500), (_) => _save());
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitTables(_availableWidth));
  }

  af.EditorState _buildState(String raw) {
    try {
      final doc = noteDocumentFromRaw(raw);
      if (doc != null) {
        return af.EditorState(document: af.Document.fromJson(doc));
      }
    } catch (e) {
      logIt('MartIQ note open: $e');
    }
    return af.EditorState.blank(withInitialText: true);
  }

  void _rememberSelection() {
    final s = _editor.selection;
    if (s != null) _lastSelection = s;
  }

  String _plainText() {
    try {
      final parts = _editor.document.root.children.map((n) => n.delta?.toPlainText() ?? '').where((s) => s.trim().isNotEmpty);
      return parts.join('\n');
    } catch (_) {
      return '';
    }
  }

  Future<void> _save() async {
    if (_deleting) return;
    try {
      final title = _titleCtl.text;
      final content = jsonEncode(_editor.document.toJson());
      if (title == _savedTitle && content == _savedContent) return;
      await NotesStore.instance.save(widget.noteId, title: title, content: content, plainText: _plainText());
      _savedTitle = title;
      _savedContent = content;
    } catch (e) {
      logIt('MartIQ note save: $e');
    }
  }

  af.Selection? get _selection => _editor.selection ?? _lastSelection;

  /// بعد أي تنسيق: المؤشر بيتحط بعد الكلمة المتنسّقة والتركيز يرجع للمحرر،
  /// عشان الكتابة تكمّل عادي وما تتعلقش جوه النص.
  void _afterFormat(af.Selection sel) {
    final collapsed = af.Selection.collapsed(sel.end);
    _editor.selection = collapsed;
    _lastSelection = collapsed;
    if (!_editorFocus.hasFocus) {
      _editorFocus.requestFocus();
      // بعد ما التركيز يرجع، بنأكد التحديد تاني عشان خدمة النص ما تفضلش على التحديد القديم
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _editor.selection = collapsed;
        _lastSelection = collapsed;
      });
    }
  }

  Future<void> _toggleAttr(String key) async {
    final sel = _selection;
    if (sel == null) return;
    await _editor.toggleAttribute(
      key,
      selection: sel,
      selectionExtraInfo: {af.selectionExtraInfoDoNotAttachTextService: true},
    );
    if (!mounted) return;
    _afterFormat(sel);
    setState(() {});
  }

  Future<void> _setBlock(String type, {int? level}) async {
    final sel = _selection;
    if (sel == null) return;
    await _editor.formatNode(sel, (node) {
      if (node.type == type) {
        return node.copyWith(type: af.ParagraphBlockKeys.type, attributes: {af.ParagraphBlockKeys.delta: (node.delta ?? af.Delta()).toJson()});
      }
      return node.copyWith(type: type, attributes: {
        if (level != null) af.HeadingBlockKeys.level: level,
        af.ParagraphBlockKeys.delta: (node.delta ?? af.Delta()).toJson(),
      });
    }, selectionExtraInfo: {af.selectionExtraInfoDoNotAttachTextService: true});
    if (!mounted) return;
    _afterFormat(sel);
    setState(() {});
  }

  /// عرض العمود اللي يخلي الجدول كله جوه عرض الصفحة.
  double _colWidthFor(int cols) {
    // 14 = هامش محرر الملاحظة جوه الكارت، عشان الجدول ما يلمسش الحد
    final w = (_availableWidth > 40 ? _availableWidth : 320.0) - 14;
    final cw = ((w - (cols + 1) * 2.0) / cols).floorToDouble();
    return cw < 40 ? 40 : cw;
  }

  /// أي جدول أعرض من الصفحة بيتوزّع على العرض المتاح، فمفيش خروج أفقي.
  void _fitTables(double width) {
    if (width <= 0) return;
    try {
      for (final node in _editor.document.root.children) {
        if (node.type != 'table') continue;
        final t = af.TableNode(node: node);
        final cols = t.colsLen;
        if (cols < 1) continue;
        if (t.tableWidth <= width + 0.5) continue;
        final target = _colWidthFor(cols);
        final txn = _editor.transaction;
        for (var c = 0; c < cols; c++) {
          t.setColWidth(c, target, transaction: txn, force: true);
        }
        _editor.apply(txn);
      }
    } catch (e) {
      logIt('MartIQ note fit table: $e');
    }
  }

  Future<void> _insertTable() async {
    final sel = _selection;
    if (sel == null) return;
    const rows = 2;
    const cols = 2;
    final cw = _colWidthFor(cols);
    final cells = <af.Node>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        cells.add(af.Node(
          type: 'table/cell',
          attributes: {'rowPosition': r, 'colPosition': c, 'width': cw},
          children: [af.paragraphNode(text: '')],
        ));
      }
    }
    final table = af.Node(
      type: 'table',
      attributes: {
        'rowsLen': rows,
        'colsLen': cols,
        'colDefaultWidth': cw,
        'rowDefaultHeight': 40.0,
        'colMinimumWidth': 40.0,
      },
      children: cells,
    );
    final path = <int>[sel.end.path.first + 1];
    final txn = _editor.transaction..insertNode(path, table);
    await _editor.apply(txn);
    _editorFocus.requestFocus();
    setState(() {});
  }

  af.Path? _tablePathFor(af.Path endPath) {
    for (var i = endPath.length; i >= 1; i--) {
      final p = endPath.sublist(0, i);
      final n = _editor.getNodeAtPath(p);
      if (n != null && n.type == 'table') return p;
    }
    return null;
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text(msg)));
  }

  /// إضافة/حذف صف أو عمود في الجدول اللي المؤشر جواه.
  void _tableAction(bool add, af.TableDirection dir) {
    final sel = _selection;
    final tp = sel == null ? null : _tablePathFor(sel.end.path);
    if (sel == null || tp == null) {
      _toast('ضع المؤشر داخل الجدول أولًا');
      return;
    }
    final tableNode = _editor.getNodeAtPath(tp);
    if (tableNode == null) return;
    var rowPos = 0;
    var colPos = 0;
    if (sel.end.path.length > tp.length) {
      final cell = _editor.getNodeAtPath(sel.end.path.sublist(0, tp.length + 1));
      rowPos = (cell?.attributes['rowPosition'] as int?) ?? 0;
      colPos = (cell?.attributes['colPosition'] as int?) ?? 0;
    }
    if (add) {
      af.TableActions.add(tableNode, (dir == af.TableDirection.row ? rowPos : colPos) + 1, _editor, dir);
      if (dir == af.TableDirection.col) _fitTables(_availableWidth);
    } else {
      final rowsLen = (tableNode.attributes['rowsLen'] as int?) ?? 1;
      final colsLen = (tableNode.attributes['colsLen'] as int?) ?? 1;
      if (dir == af.TableDirection.row && rowsLen <= 1) {
        _toast('يجب أن يحتوي الجدول على صف واحد على الأقل');
        return;
      }
      if (dir == af.TableDirection.col && colsLen <= 1) {
        _toast('يجب أن يحتوي الجدول على عمود واحد على الأقل');
        return;
      }
      af.TableActions.delete(tableNode, dir == af.TableDirection.row ? rowPos : colPos, _editor, dir);
    }
    setState(() {});
  }

  /// محاذاة الجدول: يمين (الافتراضي) أو وسط أو شمال.
  Future<void> _alignTable(String align) async {
    final sel = _selection;
    final tp = sel == null ? null : _tablePathFor(sel.end.path);
    if (sel == null || tp == null) {
      _toast('ضع المؤشر داخل الجدول أولًا');
      return;
    }
    final node = _editor.getNodeAtPath(tp);
    if (node == null) return;
    // لازم ندمج مع الأعمدة الموجودة، لأن updateNode بيستبدل خريطة الصفات بالكامل
    final txn = _editor.transaction..updateNode(node, {...node.attributes, 'align': align});
    await _editor.apply(txn);
    _editorFocus.requestFocus();
    setState(() {});
  }

  /// تعريض/تضييق العمود اللي المؤشر جواه، وباقي الأعمدة بتتوزّع عشان الجدول يفضل جوه الصفحة.
  Future<void> _resizeColumn(double delta) async {
    final sel = _selection;
    final tp = sel == null ? null : _tablePathFor(sel.end.path);
    if (sel == null || tp == null) {
      _toast('ضع المؤشر داخل الجدول أولًا');
      return;
    }
    final node = _editor.getNodeAtPath(tp);
    if (node == null) return;
    final t = af.TableNode(node: node);
    final cols = t.colsLen;
    if (cols < 2) {
      _toast('الجدول يحتوي على عمود واحد فقط');
      return;
    }
    var colPos = 0;
    if (sel.end.path.length > tp.length) {
      final cell = _editor.getNodeAtPath(sel.end.path.sublist(0, tp.length + 1));
      colPos = (cell?.attributes['colPosition'] as int?) ?? 0;
    }
    final total = (_availableWidth > 40 ? _availableWidth : 320.0) - 14;
    final usable = total - 2.0 * (cols + 1);
    final others = cols - 1;
    const minW = 60.0;
    final maxW = usable - others * minW;
    if (maxW < minW) {
      _toast('عدد الأعمدة أكبر من العرض المتاح');
      return;
    }
    final cur = t.getColWidth(colPos);
    var target = cur + delta;
    if (target < minW) target = minW;
    if (target > maxW) target = maxW;
    if ((target - cur).abs() < 0.5) return;
    final restW = (usable - target) / others;
    final txn = _editor.transaction;
    for (var c = 0; c < cols; c++) {
      t.setColWidth(c, c == colPos ? target : restW, transaction: txn, force: true);
    }
    await _editor.apply(txn);
    _editorFocus.requestFocus();
    setState(() {});
  }

  Future<void> _confirmDeleteTable() async {
    final sel = _selection;
    final tp = sel == null ? null : _tablePathFor(sel.end.path);
    if (sel == null || tp == null) {
      _toast('ضع المؤشر داخل الجدول أولًا');
      return;
    }
    final node = _editor.getNodeAtPath(tp);
    if (node == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: card,
        title: Text('حذف الجدول', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 16)),
        content: Text('سيُحذف الجدول بالكامل من الملاحظة. هل تريد المتابعة؟', style: TextStyle(color: navy, fontSize: 13.5, height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('إلغاء', style: TextStyle(color: muted, fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف', style: TextStyle(color: Color(0xFFC0392B), fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true) return;
    final txn = _editor.transaction..deleteNode(node);
    await _editor.apply(txn);
    setState(() {});
  }

  bool _refreshing = false;

  Future<void> _refreshNow() async {
    if (_refreshing) return;
    await _save();
    setState(() => _refreshing = true);
    try {
      await SyncService.syncNow();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage()));
    if (mounted) setState(() {});
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: card,
        title: Text('حذف الملاحظة', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 16)),
        content: Text('ستُحذف من جهازك ومن السحابة. هل تريد المتابعة؟', style: TextStyle(color: navy, fontSize: 13.5, height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('إلغاء', style: TextStyle(color: muted, fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف', style: TextStyle(color: Color(0xFFC0392B), fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true) return;
    _deleting = true;
    _tick?.cancel();
    await NotesStore.instance.remove(widget.noteId);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override void dispose() {
    _tick?.cancel();
    if (!_deleting) _save();
    _editor.selectionNotifier.removeListener(_rememberSelection);
    _titleCtl.dispose();
    _editorFocus.dispose();
    _editor.dispose();
    super.dispose();
  }

  Widget _menuButton({required IconData icon, required String label, required List<PopupMenuEntry<String>> items, required void Function(String) onPick}) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: PopupMenuButton<String>(
      tooltip: label,
      onSelected: onPick,
      itemBuilder: (_) => items,
      color: card,
      offset: const Offset(0, 40),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: softFill, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 17, color: navy),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: navy)),
          Icon(Icons.arrow_drop_down, size: 18, color: navy),
        ]),
      ),
    ),
  );

  Widget _toolButton(IconData icon, String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Focus(
      canRequestFocus: false,
      descendantsAreFocusable: false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: softFill, borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 17, color: navy),
            if (label.isNotEmpty) ...[const SizedBox(width: 4), Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: navy))],
          ]),
        ),
      ),
    ),
  );

  @override Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) { _save(); },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          centerTitle: true,
          title: brandWordmark(size: 20, weight: FontWeight.w800),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: _refreshing ? null : _refreshNow,
              icon: _refreshing
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: navy))
                  : Icon(Icons.refresh_rounded, color: navy),
            ),
            IconButton(tooltip: 'الإشعارات', onPressed: _openNotifications, icon: Icon(Icons.notifications_none_rounded, color: navy)),
            IconButton(onPressed: _confirmDelete, icon: const Icon(Icons.delete_outline), color: const Color(0xFFC0392B), tooltip: 'حذف'),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: TextField(
              controller: _titleCtl,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy),
              decoration: InputDecoration(
                hintText: 'عنوان الملاحظة',
                hintStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: muted),
                filled: true,
                fillColor: card,
                contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: brandFill)),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              _toolButton(Icons.format_bold, '', () => _toggleAttr('bold')),
              _toolButton(Icons.format_italic, '', () => _toggleAttr('italic')),
              _toolButton(Icons.format_underline, '', () => _toggleAttr('underline')),
              _toolButton(Icons.format_strikethrough, '', () => _toggleAttr('strikethrough')),
              _toolButton(Icons.title, 'عنوان', () => _setBlock(af.HeadingBlockKeys.type, level: 1)),
              _toolButton(Icons.format_list_bulleted, '', () => _setBlock(af.BulletedListBlockKeys.type)),
              _toolButton(Icons.format_list_numbered, '', () => _setBlock(af.NumberedListBlockKeys.type)),
              _toolButton(Icons.table_chart_outlined, 'جدول', _insertTable),
              _menuButton(
                icon: Icons.table_rows_outlined,
                label: 'الصفوف والأعمدة',
                items: const [
                  PopupMenuItem(value: 'row_add', child: Text('إضافة صف')),
                  PopupMenuItem(value: 'row_del', child: Text('حذف صف')),
                  PopupMenuItem(value: 'col_add', child: Text('إضافة عمود')),
                  PopupMenuItem(value: 'col_del', child: Text('حذف عمود')),
                  PopupMenuItem(value: 'col_wider', child: Text('توسيع العمود')),
                  PopupMenuItem(value: 'col_narrower', child: Text('تضييق العمود')),
                  PopupMenuItem(value: 'delete_table', child: Text('حذف الجدول', style: TextStyle(color: Color(0xFFC0392B)))),
                ],
                onPick: (v) {
                  if (v == 'row_add') _tableAction(true, af.TableDirection.row);
                  if (v == 'row_del') _tableAction(false, af.TableDirection.row);
                  if (v == 'col_add') _tableAction(true, af.TableDirection.col);
                  if (v == 'col_del') _tableAction(false, af.TableDirection.col);
                  if (v == 'col_wider') _resizeColumn(40);
                  if (v == 'col_narrower') _resizeColumn(-40);
                  if (v == 'delete_table') _confirmDeleteTable();
                },
              ),
              _menuButton(
                icon: Icons.format_align_right,
                label: 'محاذاة',
                items: const [
                  PopupMenuItem(value: 'right', child: Text('يمين')),
                  PopupMenuItem(value: 'center', child: Text('وسط')),
                  PopupMenuItem(value: 'left', child: Text('شمال')),
                ],
                onPick: _alignTable,
              ),
            ]),
          ),
          Expanded(child: Container(
            margin: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(15), border: Border.all(color: line)),
            child: LayoutBuilder(builder: (ctx, cons) {
              _availableWidth = cons.maxWidth;
              return af.AppFlowyEditor(
              editorState: _editor,
              editorStyle: af.EditorStyle.desktop(
                defaultTextDirection: 'rtl',
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                textStyleConfiguration: af.TextStyleConfiguration(
                  text: TextStyle(fontSize: 14, height: 1.8, color: navy),
                ),
              ),
              disableAutoScroll: true,
              focusNode: _editorFocus,
              blockWrapper: (context, {required af.Node node, required Widget child}) {
                if (node.type != 'table') return child;
                // بنسمع لتغييرات العقدة نفسها عشان تغيير المحاذاة يتعرض فورًا
                return ListenableBuilder(
                  listenable: node,
                  builder: (_, __) {
                    final a = '${node.attributes['align'] ?? 'right'}';
                    final align = a == 'center' ? Alignment.center : (a == 'left' ? Alignment.centerLeft : Alignment.centerRight);
                    return Align(alignment: align, child: child);
                  },
                );
              },
            );
            }),
          )),
        ])),
      ),
    );
  }
}

// ======================= تحديث التطبيق (توزيع مباشر) =======================
/// نسخة منشورة على السيرفر، جاية من جدول app_releases.
class AppReleaseInfo {
  const AppReleaseInfo({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.apkUrls,
    required this.sha256,
    required this.sizeBytes,
    required this.notes,
  });
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final List<String> apkUrls;
  final String sha256;
  final int sizeBytes;
  final String notes;
}

/// فحص التحديث وتنزيله وتثبيته. كل الشبكة بتحصل في الخلفية وما بتوقفش فتح التطبيق.
class AppUpdater {
  AppUpdater._();
  static final instance = AppUpdater._();
  static const MethodChannel _channel = MethodChannel('martiq/install');

  final ValueNotifier<AppReleaseInfo?> available = ValueNotifier<AppReleaseInfo?>(null);
  bool _checking = false;

  static const _skippedKey = 'update_skipped_code';

  /// بترجع أحدث نسخة منشورة لو أعلى من نسخة التطبيق، وإلا null.
  Future<AppReleaseInfo?> check() async {
    if (_checking) return available.value;
    _checking = true;
    try {
      final rows = await Supabase.instance.client
          .from('app_releases')
          .select()
          .eq('platform', 'android')
          .eq('active', true)
          .order('version_code', ascending: false)
          .limit(1)
          .timeout(const Duration(seconds: 8));
      if (rows is! List || rows.isEmpty) return null;
      final r = Map<String, dynamic>.from(rows.first as Map);
      final code = (r['version_code'] as num?)?.toInt() ?? 0;
      final rawParts = r['apk_urls'];
      final parts = <String>[
        if (rawParts is List) ...rawParts.map((e) => '$e').where((e) => e.trim().isNotEmpty),
      ];
      final info = AppReleaseInfo(
        versionName: '${r['version_name'] ?? ''}',
        versionCode: code,
        apkUrl: '${r['apk_url'] ?? ''}',
        apkUrls: parts,
        sha256: '${r['sha256'] ?? ''}',
        sizeBytes: (r['size_bytes'] as num?)?.toInt() ?? 0,
        notes: '${r['notes'] ?? ''}',
      );
      if (code <= appBuildNumber || (info.apkUrl.isEmpty && info.apkUrls.isEmpty)) {
        available.value = null;
        return null;
      }
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getInt(_skippedKey) ?? 0) >= code) {
        available.value = null;
        return null;
      }
      available.value = info;
      return info;
    } catch (e) {
      logIt('MartIQ update check: $e');
      return null;
    } finally {
      _checking = false;
    }
  }

  Future<void> skip(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_skippedKey, versionCode);
    } catch (e) {
      logIt('MartIQ update skip: $e');
    }
    available.value = null;
  }

  /// بينزّل الملف ويتحقق من الحجم والبصمة، وبعدها بيفتح المثبّت.
  /// بيرجع null لو نجح، أو نص رسالة الخطأ، أو 'needs_permission'.
  Future<String?> downloadAndInstall(AppReleaseInfo info, {void Function(double)? onProgress}) async {
    try {
      final base = await getExternalStorageDirectory();
      if (base == null) return 'تعذّر الوصول إلى مساحة التطبيق';
      final dir = Directory(p.join(base.path, 'updates'));
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File(p.join(dir.path, 'MartIQ-${info.versionName}.apk'));
      if (await file.exists()) await file.delete();

      final urls = info.apkUrls.isNotEmpty ? info.apkUrls : [info.apkUrl];
      final client = http.Client();
      try {
        final sink = file.openWrite();
        var received = 0;
        final total = info.sizeBytes > 0 ? info.sizeBytes : 0;
        for (final u in urls) {
          final resp = await client.send(http.Request('GET', Uri.parse(u)));
          if (resp.statusCode != 200) {
            await sink.close();
            return 'تعذّر تنزيل التحديث (${resp.statusCode})';
          }
          await for (final chunk in resp.stream) {
            sink.add(chunk);
            received += chunk.length;
            if (total > 0 && onProgress != null) onProgress(received / total);
          }
        }
        await sink.flush();
        await sink.close();
      } finally {
        client.close();
      }

      final len = await file.length();
      if (info.sizeBytes > 0 && len != info.sizeBytes) return 'حجم الملف غير مطابق';
      if (info.sha256.trim().isNotEmpty) {
        final digest = sha256.convert(await file.readAsBytes()).toString();
        if (digest.toLowerCase() != info.sha256.trim().toLowerCase()) return 'بصمة الملف غير مطابقة';
      }

      final can = await _channel.invokeMethod<bool>('canInstall');
      if (can != true) return 'needs_permission';
      await _channel.invokeMethod('installApk', file.path);
      return null;
    } catch (e) {
      logIt('MartIQ update install: $e');
      return 'تعذّر تنزيل التحديث أو تثبيته';
    }
  }

  Future<void> openInstallSettings() async {
    try {
      await _channel.invokeMethod('openInstallSettings');
    } catch (e) {
      logIt('MartIQ update settings: $e');
    }
  }
}

/// نافذة التحديث: رقم النسخة والملاحظات وزر التحديث مع شريط تقدّم.
Future<void> showUpdateDialog(BuildContext context, AppReleaseInfo info, {VoidCallback? onSkip}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(info: info, onSkip: onSkip),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.info, this.onSkip});
  final AppReleaseInfo info;
  final VoidCallback? onSkip;
  @override State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  String _message = '';

  Future<void> _start() async {
    setState(() {
      _message = '';
      _progress = 0;
    });
    final err = await AppUpdater.instance.downloadAndInstall(widget.info, onProgress: (v) {
      if (mounted) setState(() => _progress = v);
    });
    if (!mounted) return;
    if (err == 'needs_permission') {
      setState(() {
        _progress = null;
        _message = 'السماح بتثبيت التطبيقات من MartIQ مطلوب. اضغط «فتح الإعدادات» ثم فعّل السماح.';
      });
      return;
    }
    setState(() => _progress = null);
    if (err != null) {
      setState(() => _message = err);
      return;
    }
    Navigator.pop(context);
  }

  @override Widget build(BuildContext context) {
    final busy = _progress != null;
    return AlertDialog(
      backgroundColor: card,
      title: Text('تحديث متاح', style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('الإصدار ${widget.info.versionName}', style: TextStyle(color: navy, fontSize: 13.5, fontWeight: FontWeight.w700)),
        if (widget.info.notes.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(widget.info.notes.trim(), style: TextStyle(color: navy, fontSize: 12.5, height: 1.7)),
        ],
        if (busy) ...[
          const SizedBox(height: 14),
          LinearProgressIndicator(value: (_progress! <= 0 || _progress! >= 1) ? null : _progress, color: brandFill, backgroundColor: softFill),
          const SizedBox(height: 6),
          Text(_progress! >= 1 ? 'جارٍ التحقق من الملف…' : 'جارٍ التنزيل… ${(_progress! * 100).clamp(0, 100).toStringAsFixed(0)}%',
            textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11.5)),
        ],
        if (_message.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 10), child: Text(_message, textAlign: TextAlign.center,
            style: TextStyle(color: const Color(0xFFC0392B), fontSize: 12, height: 1.6))),
      ]),
      actions: [
        if (!busy) TextButton(
          onPressed: () async {
            await AppUpdater.instance.skip(widget.info.versionCode);
            if (mounted) Navigator.pop(context);
            widget.onSkip?.call();
          },
          child: Text('لاحقًا', style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
        ),
        if (!busy && _message.isEmpty) FilledButton(
          style: FilledButton.styleFrom(backgroundColor: brandFill, foregroundColor: onBrand),
          onPressed: _start,
          child: const Text('تحديث', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        if (!busy && _message.contains('الإعدادات')) TextButton(
          onPressed: () => AppUpdater.instance.openInstallSettings(),
          child: Text('فتح الإعدادات', style: TextStyle(color: brandFill, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
