/// 1.59: دمج تعديلين للسجل نفسه من جهازين، خانة بخانة.
///
/// [base] النسخة التي بدأ منها هذا الجهاز، [mine] تعديله، [theirs] النسخة المحفوظة على الخادم الآن.
/// الخانة التي تغيّرت من جهة واحدة تُؤخذ كما تغيّرت؛ ولو تغيّرت من الجهتين بقيمتين مختلفتين يبقى
/// المحفوظ على الخادم، وتُسجَّل الخانة بالقيمتين ليختار المستخدم.
library;

import 'dart:convert';

/// خانة تغيّرت على الجهازين.
class ClashField {
  ClashField(this.path, this.mine, this.theirs);

  /// مثل ['address'] أو ['taxTypes', 'قيمة مضافة', 'base'].
  final List<String> path;
  final dynamic mine;
  final dynamic theirs;
  Map<String, dynamic> toMap() => {'p': path, 'm': mine, 't': theirs};
  factory ClashField.fromMap(Map<String, dynamic> m) => ClashField([for (final x in m['p'] as List) '$x'], m['m'], m['t']);
}

/// تعديلان للسجل نفسه ينتظران اختيار المستخدم.
class EditClash {
  EditClash({required this.collection, required this.id, required this.fields, this.owner = ''});
  final String collection;
  final String id;
  final List<ClashField> fields;

  /// رقم العضو صاحب التعديل على هذا الجهاز.
  final String owner;
  Map<String, dynamic> toMap() => {'c': collection, 'id': id, 'w': owner, 'f': [for (final f in fields) f.toMap()]};
  factory EditClash.fromMap(Map<String, dynamic> m) => EditClash(
    collection: '${m['c']}',
    id: '${m['id']}',
    owner: '${m['w'] ?? ''}',
    fields: [for (final f in m['f'] as List) ClashField.fromMap(Map<String, dynamic>.from(f as Map))],
  );
}

/// بيانات داخلية لا معنى لسؤال المستخدم عنها: يبقى آخر تعديل.
const _quiet = {'updatedAt', 'lastUpdate', 'localPath', 'uploaded', 'phone', 'extendedBy', 'submittedBy', 'archivedBy', 'archivedAt', 'paidBy'};

/// قوائم أسماء أو معرّفات لا ترتيب مهماً لها: يُضاف ما أُضيف ويُحذف ما حُذف من الجهتين.
const _sets = {'clientIds', 'viewers', 'phones', 'law6Checks', 'reminders'};

bool sameJson(dynamic a, dynamic b) => jsonEncode(a) == jsonEncode(b);

(Map<String, dynamic>, List<ClashField>) merge3(Map<String, dynamic> base, Map<String, dynamic> mine, Map<String, dynamic> theirs) {
  final out = <ClashField>[];
  final r = _merge(base, mine, theirs, const [], out);
  return (Map<String, dynamic>.from(r as Map), out);
}

String? _keyOf(dynamic x) {
  if (x is! Map) return null;
  final k = x['id'] ?? x['name'];
  return k == null || '$k'.isEmpty ? null : '$k';
}

bool _keyed(List l) {
  final ks = l.map(_keyOf).toList();
  return ks.every((k) => k != null) && ks.toSet().length == ks.length;
}

dynamic _merge(dynamic b, dynamic m, dynamic t, List<String> path, List<ClashField> out) {
  if (sameJson(m, b)) return t;
  if (sameJson(t, b) || sameJson(m, t)) return m;
  final key = path.isEmpty ? '' : path.last;
  if (_quiet.contains(key)) return m;
  if (m is Map && t is Map && (b == null || b is Map)) {
    final bb = (b as Map?) ?? const {};
    final res = <String, dynamic>{};
    for (final k in {...t.keys, ...m.keys}.map((k) => '$k')) {
      final v = _merge(bb[k], m[k], t[k], [...path, k], out);
      if (v != null || t.containsKey(k) && m.containsKey(k)) res[k] = v;
    }
    return res;
  }
  if (m is List && t is List && (b == null || b is List)) {
    final bb = (b as List?) ?? const [];
    if (_sets.contains(key)) {
      final gone = bb.where((x) => !m.contains(x)).toSet();
      return [for (final x in t) if (!gone.contains(x)) x, for (final x in m) if (!bb.contains(x) && !t.contains(x)) x];
    }
    if (_keyed(bb) && _keyed(m) && _keyed(t)) {
      dynamic at(List l, String k) => l.where((x) => _keyOf(x) == k).firstOrNull;
      final res = [];
      for (final k in {for (final x in t) _keyOf(x)!, for (final x in m) _keyOf(x)!}) {
        final bx = at(bb, k), mx = at(m, k), tx = at(t, k);
        if (mx == null) {
          if (bx == null || !sameJson(tx, bx)) res.add(tx); // أضافه الآخر، أو عدّله بعد أن حُذف هنا
        } else if (tx == null) {
          if (bx == null || !sameJson(mx, bx)) res.add(mx);
        } else {
          res.add(_merge(bx, mx, tx, [...path, k], out));
        }
      }
      return res;
    }
  }
  out.add(ClashField(path, m, t));
  return t;
}

/// يضع [value] مكانه في السجل حسب [path] (القوائم بمعرّف العنصر أو اسمه).
void setAtPath(Map<String, dynamic> rec, List<String> path, dynamic value) {
  dynamic at = rec;
  for (var i = 0; i < path.length - 1; i++) {
    at = at is Map ? at[path[i]] : (at is List ? at.where((x) => _keyOf(x) == path[i]).firstOrNull : null);
    if (at == null) return;
  }
  if (at is Map) {
    value == null ? at.remove(path.last) : at[path.last] = value;
  } else if (at is List) {
    final i = at.indexWhere((x) => _keyOf(x) == path.last);
    if (i >= 0) at[i] = value;
  }
}
