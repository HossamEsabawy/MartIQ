import 'dart:convert';
import 'dart:io';

import 'package:appflowy_editor/appflowy_editor.dart' as af;
import 'package:appflowy_editor/src/editor/block_component/standard_block_components.dart'
    as std;
import 'package:flutter_test/flutter_test.dart';
import 'package:martiq/main.dart';

const _path = '/downloads/MartIQ_products_3000_notes-7e41e464.json';

void main() {
  final file = File(_path);
  if (!file.existsSync()) {
    test('ملف الملاحظات المستورد مش موجود', () {}, skip: 'لا يوجد ملف للاختبار');
    return;
  }
  final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final notes = (data['notes'] as List).cast<Map<String, dynamic>>();

  test('كل ملاحظة مستوردة بتفتح بجذر page ونص كامل وأنواع مدعومة', () {
    final supported = std.standardBlockComponentBuilderMap.keys.toSet();
    final problems = <String>[];
    for (final n in notes) {
      final id = '${n['id']}';
      final title = '${n['title'] ?? ''}';
      final doc = noteDocumentFromRaw(n['content']);
      if (doc == null) {
        problems.add('$id «$title»: المحتوى مش قابل للقراءة');
        continue;
      }
      final d = af.Document.fromJson(doc);
      if (d.root.type != 'page') problems.add('$id: الجذر ${d.root.type}');
      final types = <String>{};
      void walk(af.Node node) {
        types.add(node.type);
        for (final c in node.children) {
          walk(c);
        }
      }

      walk(d.root);
      final unsupported = types.where((t) => !supported.contains(t)).toList();
      if (unsupported.isNotEmpty) problems.add('$id «$title»: أنواع مش مدعومة $unsupported');
      final text = d.root.children.map((n) => n.delta?.toPlainText() ?? '').join('\n').trim();
      final stored = '${n['plain_text'] ?? ''}'.trim();
      if (text.isEmpty) problems.add('$id «$title»: النص فاضي بعد التحميل');
      // النص المستخرج لازم يطابق النص المخزن (أول 40 حرف للمقارنة)
      if (stored.isNotEmpty && text.isNotEmpty) {
        final a = stored.replaceAll(RegExp(r'\s+'), ' ').trim();
        final b = text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (!b.contains(a.substring(0, a.length < 30 ? a.length : 30))) {
          problems.add('$id «$title»: النص المستخرج مختلف عن plain_text');
        }
      }
      // ignore: avoid_print
      print('note $id «$title» root=${d.root.type} blocks=${d.root.children.length} types=$types chars=${text.length}');
    }
    expect(notes.length, greaterThan(0));
    expect(problems, isEmpty, reason: problems.join(' | '));
  });
}
