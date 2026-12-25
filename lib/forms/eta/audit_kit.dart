/// أدوات مشتركة لتقارير الفحص وقراراته (دفعة 2026-12-24): خلايا الجداول وصفوفها بمواضع مقيسة على الأصل.
library;

import '../form_dsl.dart';
import 'notice_kit.dart';

const kAuditCrop = [0.0, 0.0, 1271.0, 1797.0];

/// خلية جدول: [r] يمينها و[l] يسارها و[t] أعلاها و[b] أسفلها. الكلام يصغر حتى سطرين داخل ارتفاعها، والأرقام في وسطها.
FField aCell(double r, double l, double t, double b, String key, String label, String group, {double size = 18, FKind kind = FKind.text, FSrc src = FSrc.none, bool center = true, int? limit, bool input = true, double pad = 6, String hint = ''}) => FField(
  key,
  label,
  r - pad,
  nTop((t + b) / 2, size),
  r - l - 2 * pad,
  size: size,
  kind: kind,
  src: src,
  group: group,
  own: true,
  fit: kind == FKind.text,
  lineGap: kind == FKind.text ? b - t : 0,
  centerValue: center,
  limit: limit,
  input: input,
  hint: hint,
);

/// عمود في جدول: مفتاحه واسمه ونوعه.
typedef ACol = (String, String, FKind);

/// صفوف جدول: [xs] حواف الأعمدة من اليمين، و[ys] حواف الصفوف من أعلى. المفتاح «[p]رقم الصف_عموده».
List<FE> aRows(String p, String group, List<double> xs, List<double> ys, List<ACol> cols, {double size = 17, double amount = 15, List<String>? names, Set<String> right = const {}, int limit = 12}) => [
  for (var i = 0; i < ys.length - 1; i++)
    for (final (j, (k, label, kind)) in cols.indexed)
      if (k.isNotEmpty)
        aCell(
          xs[j],
          xs[j + 1],
          ys[i],
          ys[i + 1],
          '$p${i + 1}_$k',
          '${names?[i] ?? (i < kRowNames.length ? 'الصف ${kRowNames[i]}' : 'الصف ${i + 1}')}، $label',
          group,
          size: kind == FKind.text ? size : amount,
          kind: kind,
          center: !right.contains(k),
          limit: kind == FKind.amount ? limit : null,
          pad: kind == FKind.text ? 6 : 4,
        ),
];
