import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/requests.dart';
import '../forms/forms.dart';
import '../logic/dates.dart';
import '../logic/merge.dart';
import '../state/app_state.dart';
import 'nav.dart';
import 'ui.dart';

/// 1.59: نفس الخانة عُدّلت على جهازين قبل أن يتزامنا: تظهر القيمتان ويختار المستخدم.

const _labels = {
  'name': 'الاسم', 'title': 'الاسم', 'phones': 'أرقام التليفون', 'email': 'البريد الإلكتروني', 'profession': 'المهنة', 'role': 'الصفة', 'type': 'النوع',
  'activity': 'النشاط', 'address': 'العنوان', 'notes': 'الملاحظات', 'referrerId': 'المحوَّل من', 'clientIds': 'العملاء', 'workArea': 'مجال العمل',
  'isLegalEntity': 'شخص اعتباري', 'commercialRegister': 'السجل التجاري', 'regNo': 'رقم التسجيل الضريبي', 'fileNo': 'رقم الملف',
  'fyStartDay': 'بداية السنة المالية (اليوم)', 'fyStartMonth': 'بداية السنة المالية (الشهر)', 'combined': 'مأمورية مشتركة', 'mamuriya': 'المأمورية',
  'mamuriyaIncome': 'مأمورية الدخل', 'mamuriyaVat': 'مأمورية القيمة المضافة', 'taxTypes': 'أنواع الضرائب', 'summary': 'ملخص الملف', 'confidential': 'ملف سري',
  'viewers': 'من يرى الملف', 'legalType': 'نوع الملف القانوني', 'legalFields': 'بيانات الملف القانوني', 'law6': 'قانون 6 لسنة 2025', 'law6Date': 'تاريخ نموذج الاستفادة',
  'law6Status': 'حالة الاستفادة', 'law6Turnover': 'حجم الأعمال', 'law6Basis': 'أساس حجم الأعمال', 'law6Start': 'بداية الاستفادة', 'law6End': 'نهاية الاستفادة',
  'closed': 'مؤرشف', 'taxType': 'نوع الضريبة', 'periodFrom': 'الفترة من', 'periodTo': 'الفترة إلى', 'period': 'الفترة', 'outgoingNo': 'رقم الصادر',
  'outgoingDate': 'تاريخ الصادر', 'noticeDate': 'تاريخ البدء', 'impact': 'الأثر المالي', 'tax': 'الضريبة', 'decisionNo': 'رقم القرار', 'issueDate': 'تاريخ الصدور',
  'court': 'المحكمة', 'circuit': 'الدائرة', 'caseNo': 'رقم الدعوى', 'judicialYear': 'السنة القضائية', 'verdict': 'المنطوق', 'manualDue': 'الميعاد المعدَّل',
  'done': 'تم', 'doneNote': 'ما تم', 'examDate': 'تاريخ الفحص', 'examMode': 'طريقة الفحص', 'examiner': 'المأمور الفاحص', 'suitNo': 'رقم الدعوى', 'suitYear': 'سنة الدعوى',
  'suitFiled': 'تاريخ رفع الدعوى', 'suitCourt': 'المحكمة', 'suitCircuit': 'الدائرة', 'suitHearing': 'ميعاد الجلسة', 'suitNotes': 'ملاحظات الدعوى', 'details': 'التفاصيل',
  'assigneeId': 'المكلَّف بها', 'due': 'الميعاد', 'reminders': 'التذكير', 'status': 'الحالة', 'submittedAt': 'تاريخ التقديم', 'extendedTo': 'مُدّ إلى', 'amount': 'المبلغ',
  'paidAt': 'تاريخ السداد', 'category': 'التصنيف', 'poaNo': 'رقم التوكيل', 'notary': 'مكتب التوثيق', 'days': 'المهلة بالأيام', 'note': 'الملاحظات', 'url': 'الرابط',
  'seizures': 'الحجوزات', 'installments': 'الأقساط', 'values': 'بيانات الطلب', 'law6Checks': 'مستندات قانون 6',
};

String clashLabel(AppState s, EditClash x, ClashField f) {
  if (f.path.isNotEmpty && f.path.first == 'values' && f.path.length > 1) {
    final r = s.request(x.id);
    final def = r == null ? null : s.requestTemplates.where((d) => d.id == r.templateId).firstOrNull;
    final i = def?.inputs.where((i) => i.key == f.path[1]).firstOrNull;
    return i == null ? 'بيانات الطلب' : cleanLabel(i.label);
  }
  final known = [for (final k in f.path) if (_labels[k] != null) _labels[k]!];
  if (known.isEmpty) return 'بيان آخر';
  // «أنواع الضرائب · قيمة مضافة» لخانة داخل قائمة.
  final inside = f.path.length > 1 && f.path[1].length < 30 && RegExp('[\u0600-\u06FF]').hasMatch(f.path[1]) ? ' · ${f.path[1]}' : '';
  return '${known.last}$inside';
}

String clashValue(AppState s, ClashField f, dynamic v) {
  String one(dynamic v) {
    if (v == null || v == '') return 'فارغة';
    if (v is bool) return v ? 'نعم' : 'لا';
    final t = '$v';
    if (RegExp(r'^\d{4}-\d\d-\d\d').hasMatch(t)) {
      final d = DateTime.tryParse(t);
      if (d != null) return dmy(d);
    }
    final key = f.path.last;
    if (key == 'status') {
      return switch (t) { 'newTask' => 'جديدة', 'doing' => 'جارٍ العمل', 'done' => 'تمت', _ => ReqStatus.all.contains(t) ? ReqStatus.label(t) : t };
    }
    if (key == 'assigneeId' || key == 'viewers') return s.member(t)?.name ?? t;
    if (key == 'clientIds' || key == 'referrerId') return s.client(t)?.name ?? t;
    return t;
  }

  if (v is List) return v.isEmpty ? 'فارغة' : v.map((x) => x is Map ? '${x['name'] ?? x['title'] ?? 'بند'}' : one(x)).join('، ');
  if (v is Map) return v.isEmpty ? 'فارغة' : v.values.where((x) => x is! Map && x is! List && '$x'.isNotEmpty).map(one).join('، ');
  return one(v);
}

/// يعرض القيمتين لكل خانة. يرجع بعد الاختيار أو «لاحقاً».
Future<void> showClashSheet(BuildContext context, EditClash x) {
  final s = context.read<AppState>();
  final mine = <int>{};
  return showAppSheet<void>(
    context,
    title: 'تعديلان على نفس البيان',
    sub: s.clashTitle(x),
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          Widget opt(int i, bool my) {
            final f = x.fields[i];
            final on = mine.contains(i) == my;
            return InkWell(
              key: Key('clash-$i-${my ? 'mine' : 'saved'}'),
              mouseCursor: WidgetStateMouseCursor.clickable,
              borderRadius: BorderRadius.circular(14),
              onTap: () => set(() => my ? mine.add(i) : mine.remove(i)),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                decoration: BoxDecoration(
                  color: p.surf,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: on ? p.gold : p.line, width: on ? 1.6 : 1),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(my ? 'تعديلك من هذا الجهاز' : 'المحفوظ الآن من جهاز آخر', style: txt(FS.cap, p.mut)),
                          Text(clashValue(s, f, my ? f.mine : f.theirs), maxLines: 6, overflow: TextOverflow.ellipsis, style: txt(FS.data, p.ink, height: 1.6)),
                        ],
                      ),
                    ),
                    if (on) AppIcon('check', color: p.goldt, size: 18, weight: 2.6),
                  ],
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('نفس الخانة تغيّرت على جهازين قبل أن يتزامنا. اختر القيمة الصحيحة، وباقي التعديلات محفوظة من الجهازين.', style: txt(FS.meta, p.mut, height: 1.7)),
              for (var i = 0; i < x.fields.length; i++) ...[
                const Gap(14),
                Text(clashLabel(s, x, x.fields[i]), style: txt(FS.meta, p.ink, w: FontWeight.w700)),
                const Gap(6),
                opt(i, false),
                const Gap(8),
                opt(i, true),
              ],
              const Gap(16),
              Row(
                children: [
                  Expanded(
                    child: PBtn('حفظ الاختيار', key: const Key('clash-save'), icon: 'check', onTap: () {
                      popSelf(c);
                      s.settleClash(x, {...mine});
                    }),
                  ),
                  const Gap(8),
                  Expanded(child: OBtn('لاحقاً', onTap: () => popSelf(c))),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
}

/// تفتح النافذة وحدها مرة لكل تعارض، ويبقى شريط يذكّر به حتى يُحسم.
class ClashStrip extends StatefulWidget {
  const ClashStrip({super.key});
  @override
  State<ClashStrip> createState() => _ClashStripState();
}

class _ClashStripState extends State<ClashStrip> {
  final _seen = <String>{};
  bool _open = false;

  Future<void> _show(EditClash x) async {
    if (_open || !mounted) return;
    _open = true;
    _seen.add('${x.collection}/${x.id}');
    await showClashSheet(context, x);
    _open = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final list = context.watch<AppState>().clashes;
    if (list.isEmpty) return const SizedBox();
    final fresh = list.where((x) => !_seen.contains('${x.collection}/${x.id}')).firstOrNull;
    if (fresh != null && !_open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // لا تقاطع من يكتب في شاشة أخرى مفتوحة فوق الرئيسية: يكفيه الشريط.
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) _show(fresh);
      });
    }
    return Material(
      color: p.gold.withValues(alpha: 0.18),
      child: InkWell(
        key: const Key('clash-strip'),
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: () => _show(list.first),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
          child: Row(
            children: [
              AppIcon('info', color: p.goldt, size: 17),
              const Gap(8),
              Expanded(
                child: Text(
                  list.length == 1 ? 'بيان عُدّل على جهازين ينتظر اختيارك' : '${itemsCount(list.length)} عُدّلت على جهازين تنتظر اختيارك',
                  style: txt(FS.meta, p.ink, w: FontWeight.w600),
                ),
              ),
              Text('عرض', style: txt(FS.meta, p.goldt, w: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
