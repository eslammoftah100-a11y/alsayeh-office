import 'package:flutter_test/flutter_test.dart';
import 'package:alsayeh_office/data/demo_data.dart';
import 'package:alsayeh_office/data/repository.dart';

void main() {
  test(
    'demo data without staff keeps only the owner and no dangling member refs',
    () {
      final d = buildDemoData(withStaff: false);
      final ms = d[Col.members]!;
      expect(ms.length, 1);
      expect(ms.first['id'], 'm1');
      final json = [d[Col.forms], d[Col.tasks], d[Col.returns]].toString();
      for (final id in ['m2', 'm3', 'm4', 'm5']) {
        expect(RegExp("[: ]$id[,}]").hasMatch(json), isFalse, reason: id);
      }
    },
  );
  test('demo data default still has staff', () {
    expect(buildDemoData()[Col.members]!.length, 5);
  });
}
