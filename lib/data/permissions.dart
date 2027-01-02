/// نظام الصلاحيات (1.19، خطة أستاذ إسلام المعتمدة 2026-12-21).
///
/// - الصلاحيات لكل عضو باسمه. الوظيفة تعطي قالباً يُطبَّق عند إضافة العضو، ثم يعدّله المالك أو مدير المكتب.
/// - المالك له كل شيء دائماً.
/// - عضو بلا صلاحيات محفوظة (من قبل 1.19) يأخذ بالضبط ما كان يقدر عليه قبلها، وبريد الضرائب للعرض.
/// - نفس الجدول ونفس القواعد مكررة في server/Code.gs ليرفض الخادم أي عملية غير مسموحة.
library;

import 'models.dart';
import 'vault.dart' show kVaultSection, kVaultOff;

class PermAction {
  const PermAction(this.key, this.label);
  final String key; // مثل add
  final String label; // مثل إضافة
}

class PermSection {
  const PermSection(
    this.key,
    this.title,
    this.group,
    this.actions, {
    this.managerOnly = false,
  });
  final String key; // مثل clients
  final String title;
  final String group;
  final List<PermAction> actions;

  /// 1.43: بند لا يُمنح إلا لمدير المكتب (لا يظهر في صلاحيات باقي الأعضاء وقوالب وظائفهم).
  final bool managerOnly;
  String k(String action) => '$key.$action';
  bool get hasView => actions.any((a) => a.key == 'view');
  Iterable<String> get keys => actions.map((a) => k(a.key));
}

const _v = PermAction('view', 'عرض');
const _a = PermAction('add', 'إضافة');
const _e = PermAction('edit', 'تعديل');
const _d = PermAction('delete', 'حذف');

const kPermGroups = [
  'العملاء والملفات',
  'النماذج',
  'المستندات',
  'المهام',
  'المكتبة والدليل والبريد',
  'الإدارة',
];

const List<PermSection> kPermSections = [
  PermSection('clients', 'العملاء', 'العملاء والملفات', [_v, _a, _e, _d]),
  PermSection('taxFiles', 'الملفات الضريبية', 'العملاء والملفات', [
    _v,
    _a,
    _e,
    _d,
    PermAction('archive', 'أرشفة'),
  ]),
  PermSection('legalFiles', 'الملفات القانونية', 'العملاء والملفات', [
    _v,
    _a,
    _e,
    _d,
    PermAction('archive', 'أرشفة'),
  ]),
  // 1.21: الحجز والتحصيل للمالك ومدير المكتب افتراضياً، ويُمنح لغيرهما من الجدول (قراره).
  PermSection('collection', 'الحجز والتحصيل', 'العملاء والملفات', [
    _v,
    _a,
    _e,
    _d,
  ]),
  // 1.23: قوالب الطلبات والطلبات المقدمة، للمالك ومدير المكتب افتراضياً ويُمنح لغيرهما من الجدول.
  PermSection('requests', 'قوالب الطلبات', 'العملاء والملفات', [
    _v,
    PermAction('add', 'إعداد طلب'),
    _e,
    _d,
    PermAction('templates', 'إضافة نموذج وإعداد القوالب'),
  ]),
  // 1.34: حسابات منظومات الضرائب وكلمات المرور، للمالك ومدير المكتب افتراضياً ويُمنح لغيرهما من الجدول.
  PermSection(kVaultSection, 'حسابات منظومات الضرائب', 'العملاء والملفات', [
    PermAction('view', 'الاطلاع'),
    _a,
    _e,
    _d,
    PermAction('systems', 'إضافة المنظومات'),
  ]),
  PermSection('returns', 'الإقرارات', 'النماذج', [
    _v,
    PermAction('submit', 'تسجيل التقديم'),
    PermAction('extend', 'مد الميعاد'),
  ]),
  PermSection('forms', 'النماذج', 'النماذج', [
    _v,
    _a,
    _e,
    _d,
    PermAction('appeal', 'تم الطعن ومد الميعاد'),
  ]),
  PermSection('exams', 'نماذج الفحص', 'النماذج', [
    _v,
    _a,
    _e,
    _d,
    PermAction('done', 'تم الفحص ومد المهلة'),
  ]),
  PermSection('decisions', 'قرارات اللجان', 'النماذج', [
    _v,
    _a,
    _e,
    _d,
    PermAction('suit', 'تم الطعن وبيانات الدعوى'),
  ]),
  PermSection('rulings', 'أحكام المحاكم', 'النماذج', [
    _v,
    _a,
    _e,
    _d,
    PermAction('appeal', 'تم الطعن ومد الميعاد'),
  ]),
  PermSection('docs', 'المستندات والمرفقات', 'المستندات', [
    PermAction('view', 'عرض وتنزيل'),
    PermAction('upload', 'رفع'),
    _d,
  ]),
  PermSection('poa', 'التوكيلات', 'المستندات', [
    _v,
    PermAction('upload', 'رفع'),
    _d,
  ]),
  PermSection('tasks', 'المهام', 'المهام', [
    PermAction('assign', 'إسناد'),
    PermAction('reassign', 'إعادة إسناد'),
    PermAction('deadline', 'المهلة'),
    PermAction('urge', 'استعجال'),
    _d,
  ]),
  PermSection(
    'library',
    'المكتبة الضريبية والقانونية',
    'المكتبة والدليل والبريد',
    [_v, _a, _e, _d],
  ),
  PermSection('offices', 'دليل المأموريات', 'المكتبة والدليل والبريد', [
    _v,
    _a,
    _e,
    _d,
  ]),
  PermSection('mail', 'بريد الضرائب', 'المكتبة والدليل والبريد', [
    _v,
    PermAction('link', 'ربط العملاء والإرشادات'),
    PermAction('settings', 'الإعدادات'),
  ]),
  PermSection('export', 'التصدير', 'الإدارة', [
    PermAction('lists', 'القوائم'),
    PermAction('fileReport', 'تقرير الملف'),
    // 1.21: تقرير الموقف الضريبي للعميل (السري مستبعد منه)، للمالك والمدير افتراضياً.
    PermAction('clientReport', 'تقرير موقف العميل'),
  ]),
  PermSection('reports', 'التقارير', 'الإدارة', [_v]),
  PermSection('holidays', 'الإجازات الرسمية', 'الإدارة', [_a, _e, _d]),
  PermSection('deadlines', 'مدد الطعن وأنواع النماذج', 'الإدارة', [_e]),
  PermSection('trash', 'سلة المهملات', 'الإدارة', [
    _v,
    PermAction('restore', 'استرجاع'),
    PermAction('empty', 'تفريغ'),
  ]),
  PermSection('notices', 'الإشعارات', 'الإدارة', [
    PermAction('deleteAll', 'حذف للجميع'),
  ]),
  // 1.43 (قراره 2026-12-26): لمدير المكتب وحده، مفعّلة له افتراضياً، والمالك يمنحها أو يسحبها.
  PermSection(kTeamSection, 'إدارة الأعضاء', 'الإدارة', [
    PermAction('add', 'إضافة عضو وتعديل بياناته'),
    PermAction('stop', 'إيقاف عضو وتفعيله'),
    PermAction('perms', 'إدارة الصلاحيات'),
    PermAction('delete', 'حذف عضو نهائياً'),
  ], managerOnly: true),
  // 1.64 (قراره 2027-01-02): لمدير المكتب وحده ومقفولة حتى يمنحها المالك. لا تشمل أجهزة المالك.
  PermSection(kDevicesSection, 'أجهزة الأعضاء', 'الإدارة', [
    _v,
    PermAction('out', 'خروج من جهاز'),
  ], managerOnly: true),
];

/// 1.43: بند «إدارة الأعضاء» لمدير المكتب: الإضافة وتعديل البيانات، والإيقاف، وإدارة الصلاحيات.
const kTeamSection = 'team';
const kTeamAdd = 'team.add';
const kTeamStop = 'team.stop';
const kTeamPerms = 'team.perms';

/// 1.58 (قراره 2027-01-01): حذف عضو نهائياً. للمالك دائماً، ومقفولة لمدير المكتب حتى يمنحها له المالك.
const kTeamDelete = 'team.delete';

/// 1.64: أجهزة الأعضاء المفتوحة: عرضها، والخروج منها.
const kDevicesSection = 'devices';
const kDevicesView = 'devices.view';
const kDevicesOut = 'devices.out';

/// بنود لا تكون إلا لمدير المكتب.
bool isManagerPerm(String k) => isTeamPerm(k) || k.startsWith('$kDevicesSection.');

/// ما يمنحه المالك لمدير المكتب بنفسه: لا يأتي افتراضياً ولا من قالب ولا من الأزرار السريعة.
bool isOwnerGrant(String k) => k == kTeamDelete || k.startsWith('$kDevicesSection.');

/// علامة تُحفظ مع صلاحيات المدير لو سحب المالك منه كل «إدارة الأعضاء»، حتى لا ترجع له افتراضياً.
const kTeamOff = 'team.off';

bool isTeamPerm(String k) => k.startsWith('$kTeamSection.');

/// بنود «إدارة الأعضاء» المفعّلة للمدير افتراضياً (كلها عدا الحذف النهائي).
bool isCoreTeamPerm(String k) => isTeamPerm(k) && k != kTeamDelete;

/// البنود الظاهرة لعضو حسب دوره (مدير المكتب يرى «إدارة الأعضاء»، وباقي الأعضاء لا).
List<PermSection> permSectionsFor({required bool manager}) =>
    kPermSections.where((s) => manager || !s.managerOnly).toList();

/// عدد الصلاحيات الممكنة لعضو حسب دوره.
int permsTotalFor({required bool manager}) =>
    permSectionsFor(manager: manager).fold(0, (n, s) => n + s.actions.length);

/// كل مفاتيح الصلاحيات بالترتيب.
final List<String> kAllPerms = [for (final s in kPermSections) ...s.keys];

/// ما يأخذه مدير المكتب افتراضياً: كل شيء عدا «حذف عضو نهائياً» و«أجهزة الأعضاء».
final Set<String> kManagerPerms = kAllPerms.toSet()..removeWhere(isOwnerGrant);

PermSection? permSection(String key) =>
    kPermSections.where((s) => s.key == key).firstOrNull;

/// أي إضافة أو تعديل أو حذف تشغّل «عرض» في نفس البند؛ وإلغاء «عرض» يلغي باقي البند.
Set<String> normalizePerms(Iterable<String> keys) {
  final out = keys.where(kAllPerms.contains).toSet();
  for (final s in kPermSections) {
    if (!s.hasView) continue;
    final view = s.k('view');
    final others = s.keys.where((k) => k != view);
    if (others.any(out.contains)) out.add(view);
  }
  return out;
}

Set<String> _sec(String sec, List<String> actions) => {
  for (final a in actions) '$sec.$a',
};

/// ما كان العضو (غير المالك والمدير) يقدر عليه قبل 1.19 بالضبط، + عرض بريد الضرائب (قراره 7).
final Set<String> kLegacyStaffPerms = normalizePerms({
  ..._sec('clients', ['view', 'add', 'edit']),
  ..._sec('taxFiles', ['view', 'add', 'edit']),
  ..._sec('legalFiles', ['view', 'add', 'edit']),
  ..._sec('returns', ['view', 'submit', 'extend']),
  ..._sec('forms', ['view', 'add', 'edit', 'appeal']),
  ..._sec('exams', ['view', 'add', 'edit', 'done']),
  ..._sec('decisions', ['view', 'add', 'edit', 'suit']),
  ..._sec('rulings', ['view', 'add', 'edit', 'appeal']),
  ..._sec('docs', ['view', 'upload']),
  ..._sec('poa', ['view', 'upload']),
  ..._sec('library', ['view', 'add']),
  ..._sec('offices', ['view']),
  ..._sec('mail', ['view']),
  ..._sec('export', ['lists', 'fileReport']),
});

/// قوالب الوظائف المعتمدة (الخطة، الجدول الرابع). أي وظيفة أخرى تأخذ قالب «موظف».
final Map<String, Set<String>> kDefaultJobTemplates = {
  'مدير المكتب': {...kManagerPerms},
  'محامٍ': normalizePerms({
    ..._sec('clients', ['view', 'add', 'edit']),
    ..._sec('taxFiles', ['view']),
    ..._sec('legalFiles', ['view', 'add', 'edit']),
    ..._sec('returns', ['view']),
    ..._sec('forms', ['view', 'add', 'edit']),
    ..._sec('exams', ['view', 'add', 'edit']),
    ..._sec('decisions', ['view', 'add', 'edit']),
    ..._sec('rulings', ['view', 'add', 'edit']),
    ..._sec('docs', ['view', 'upload']),
    ..._sec('poa', ['view', 'upload']),
    ..._sec('library', ['view', 'add']),
    ..._sec('offices', ['view']),
    ..._sec('mail', ['view']),
    ..._sec('export', ['lists', 'fileReport']),
  }),
  'محاسب': normalizePerms({
    ..._sec('clients', ['view', 'add', 'edit']),
    ..._sec('taxFiles', ['view', 'add', 'edit']),
    ..._sec('legalFiles', ['view']),
    ..._sec('returns', ['view', 'submit', 'extend']),
    ..._sec('forms', ['view', 'add', 'edit']),
    ..._sec('exams', ['view', 'add', 'edit']),
    ..._sec('decisions', ['view', 'add', 'edit']),
    ..._sec('rulings', ['view', 'add', 'edit']),
    ..._sec('docs', ['view', 'upload']),
    ..._sec('poa', ['view', 'upload']),
    ..._sec('library', ['view', 'add']),
    ..._sec('offices', ['view']),
    ..._sec('mail', ['view']),
    ..._sec('export', ['lists', 'fileReport']),
  }),
  'موظف إداري': normalizePerms({
    ..._sec('clients', ['view', 'add', 'edit']),
    ..._sec('taxFiles', ['view']),
    ..._sec('legalFiles', ['view']),
    ..._sec('returns', ['view']),
    ..._sec('forms', ['view', 'add']),
    ..._sec('exams', ['view', 'add']),
    ..._sec('decisions', ['view']),
    ..._sec('rulings', ['view']),
    ..._sec('docs', ['view', 'upload']),
    ..._sec('poa', ['view', 'upload']),
    ..._sec('library', ['view']),
    ..._sec('offices', ['view', 'add', 'edit']),
    ..._sec('mail', ['view']),
    ..._sec('export', ['lists', 'fileReport']),
  }),
  'موظف': normalizePerms({
    ..._sec('clients', ['view']),
    ..._sec('taxFiles', ['view']),
    ..._sec('legalFiles', ['view']),
    ..._sec('returns', ['view']),
    ..._sec('forms', ['view']),
    ..._sec('exams', ['view']),
    ..._sec('decisions', ['view']),
    ..._sec('rulings', ['view']),
    ..._sec('docs', ['view', 'upload']),
    ..._sec('poa', ['view', 'upload']),
    ..._sec('library', ['view']),
    ..._sec('offices', ['view']),
    ..._sec('mail', ['view']),
  }),
};

/// القالب الافتراضي لوظيفة (مع ما عدّله المكتب في القوالب).
Set<String> templateFor(String job, Map<String, Set<String>> custom) {
  final j = job.trim();
  return {
    ...(custom[j] ??
        kDefaultJobTemplates[j] ??
        custom['موظف'] ??
        kDefaultJobTemplates['موظف']!),
  };
}

/// الصلاحيات الفعلية لعضو.
Set<String> effectivePerms(Member m) {
  if (m.role == Role.owner) return kAllPerms.toSet();
  final p = m.perms;
  if (p != null) {
    final out = normalizePerms(p);
    // 1.34: حسابات المنظومات لمدير المكتب افتراضياً، ولو كانت صلاحياته محفوظة قبلها، إلا إذا سُحبت منه.
    if (m.role == Role.manager && !p.contains(kVaultOff) && !out.any(isVaultPerm)) {
      out.addAll(permSection(kVaultSection)!.keys);
    }
    // 1.43: «إدارة الأعضاء» لمدير المكتب افتراضياً بنفس الطريقة، ولا تكون إلا للمدير.
    if (m.role == Role.manager) {
      if (!p.contains(kTeamOff) && !out.any(isCoreTeamPerm))
        out.addAll(permSection(kTeamSection)!.keys.where(isCoreTeamPerm));
    } else {
      out.removeWhere(isManagerPerm);
    }
    return out;
  }
  return m.role == Role.manager
      ? {...kManagerPerms}
      : ({...kLegacyStaffPerms}..removeWhere(isManagerPerm));
}

bool isVaultPerm(String k) => k.startsWith('$kVaultSection.');

/// ما يُحفظ لعضو: لمدير المكتب بلا أي صلاحية حسابات تُحفظ علامة السحب حتى لا ترجع له افتراضياً.
List<String> storedPerms(Member m, Set<String> perms) {
  final out = normalizePerms(perms).toList()..sort();
  if (m.role != Role.manager) out.removeWhere(isManagerPerm);
  if (m.role == Role.manager && !out.any(isVaultPerm)) out.add(kVaultOff);
  if (m.role == Role.manager && !out.any(isCoreTeamPerm)) out.add(kTeamOff);
  return out;
}

/// بند الملف حسب نوعه.
String fileSection(FileKind k) =>
    k == FileKind.legal ? 'legalFiles' : 'taxFiles';

/// بند النموذج حسب فئته.
String formSection(String category) => switch (category) {
  kCatExam => 'exams',
  kCatDecision => 'decisions',
  kCatRuling => 'rulings',
  _ => 'forms',
};

/// صلاحية الإجراء الخاص (تم الطعن/تم الفحص/بيانات الدعوى) حسب الفئة.
String formSpecial(String category) => switch (category) {
  kCatExam => 'exams.done',
  kCatDecision => 'decisions.suit',
  kCatRuling => 'rulings.appeal',
  _ => 'forms.appeal',
};

/// صلاحيات «المهام المسندة» (من يملك أياً منها يرى المهام المسندة ويتابعها).
const kTaskManagePerms = [
  'tasks.assign',
  'tasks.reassign',
  'tasks.deadline',
  'tasks.urge',
  'tasks.delete',
];
