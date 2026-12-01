import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/domain/domain.dart';

/// `../구상/레벨별_설명문.md`와 `level_descriptions.dart`가 같은지 (문서-코드 일치).
void main() {
  test('설명문 문서와 앱 데이터가 일치한다', () {
    final md = File('../구상/레벨별_설명문.md').readAsStringSync();
    final byLabel = {for (final s in SgcyConfig.substats) s.label: s.key};
    String? cur;
    final parsed = <String, List<String>>{};
    for (final line in md.split('\n')) {
      final h = RegExp(r'^### (.+)$').firstMatch(line.trim());
      if (h != null) {
        cur = byLabel[h.group(1)!.trim()];
        parsed[cur!] = [];
        continue;
      }
      final row =
          RegExp(r'^\| (\d) \| \S+ \| "(.+)" \|$').firstMatch(line.trim());
      if (row != null && cur != null) parsed[cur]!.add(row.group(2)!);
    }
    expect(parsed.keys.toSet(), SgcyConfig.substats.map((s) => s.key).toSet());
    for (final e in parsed.entries) {
      expect(levelDescriptions[e.key], e.value, reason: e.key);
    }
  });
}
