import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../logic/dates.dart';
import '../logic/returns.dart';
import 'models.dart';
import 'repository.dart';

String hashPassword(String password) =>
    sha256.convert(utf8.encode('alsayeh-office:$password')).toString();

/// بيانات تجريبية توضيحية فقط (أسماء التصور المعتمد). لا تحتوي بيانات عملاء حقيقية.
/// كلمة مرور كل الحسابات التجريبية: 123456
///
/// [withStaff] = false: يبقى المالك وحده (m1) دون حسابات أعضاء المكتب؛ وتُنسب
/// السجلات التجريبية (النماذج/المهام/الإقرارات) إليه، ليُنشئ المالك الأعضاء بنفسه.
Map<String, List<Map<String, dynamic>>> buildDemoData({bool withStaff = true}) {
  final t = today();
  DateTime d(int days) => t.add(Duration(days: days));
  final pw = hashPassword('123456');

  final allMembers = [
    Member(
      id: 'm1',
      name: 'أ. إسلام السايح',
      phone: '01000000001',
      passwordHash: pw,
      role: Role.owner,
      job: 'المالك',
    ),
    Member(
      id: 'm2',
      name: 'أحمد سامي',
      phone: '01000000002',
      passwordHash: pw,
      role: Role.manager,
      job: 'مدير المكتب',
    ),
    Member(
      id: 'm3',
      name: 'محمد علي',
      phone: '01000000003',
      passwordHash: pw,
      role: Role.staff,
      job: 'محامٍ',
    ),
    Member(
      id: 'm4',
      name: 'محمود حسن',
      phone: '01000000004',
      passwordHash: pw,
      role: Role.staff,
      job: 'محاسب',
    ),
    Member(
      id: 'm5',
      name: 'كريم عادل',
      phone: '01000000005',
      passwordHash: pw,
      role: Role.staff,
      job: 'موظف إداري',
    ),
  ];

  final members = withStaff ? allMembers : allMembers.take(1).toList();
  // يحلّ معرّف العضو المحذوف محلّه المالك.
  String mm(String id) => withStaff ? id : 'm1';

  final clients = [
    Client(
      id: 'c1',
      name: 'شركة النور للتجارة',
      phones: ['01000001001', '01000001011'],
      email: 'info@example.com',
      role: 'رئيس مجلس إدارة',
      type: ClientType.company,
    ),
    Client(
      id: 'c2',
      name: 'أحمد محمود عبد الله',
      phone: '01000001002',
      profession: 'مهندس',
      role: 'مالك',
      type: ClientType.individual,
    ),
    Client(
      id: 'c3',
      name: 'مكتب محاسبة الرواد',
      phone: '01000001003',
      type: ClientType.accountingOffice,
    ),
    Client(
      id: 'c4',
      name: 'مصنع الأمل للبلاستيك',
      phone: '01000001004',
      type: ClientType.company,
      referrerId: 'c3',
    ),
    Client(
      id: 'c5',
      name: 'سامي حسن',
      phone: '01000001005',
      type: ClientType.individual,
    ),
    Client(
      id: 'c6',
      name: 'شركة السلام للأغذية',
      phone: '01000001006',
      type: ClientType.company,
    ),
    Client(
      id: 'c7',
      name: 'شركة الفجر للمقاولات',
      phone: '01000001007',
      type: ClientType.company,
    ),
    Client(
      id: 'c8',
      name: 'مؤسسة الندى للتوريدات',
      phone: '01000001008',
      type: ClientType.company,
    ),
  ];

  TaxTypeEntry tt(String n, String exam, String acc, bool sap) => TaxTypeEntry(
    name: n,
    lastExamYear: exam,
    lastAccountingYear: acc,
    sap: sap,
  );

  final files = [
    OfficeFile(
      id: 'f1',
      code: 1,
      kind: FileKind.tax,
      clientIds: ['c1'],
      activity: 'تجارة جملة',
      address: 'الإسكندرية',
      title: 'شركة النور للتجارة',
      fileNo: ['5', '210', '37', '1204', '9'],
      regNo: '123456789',
      commercialRegister: '[رقم السجل]',
      mamuriya: 'مركز كبار ومتوسطي الممولين وجه بحري',
      taxTypes: [
        tt('أرباح تجارية', '2020', '2022', true),
        tt('قيمة مضافة', '2021', '2023', true),
        tt('كسب عمل', '2019', '2021', false),
        tt('دمغة', '2018', '2020', false),
      ],
    ),
    OfficeFile(
      id: 'f2',
      code: 2,
      kind: FileKind.tax,
      clientIds: ['c2'],
      activity: 'محل أدوات منزلية',
      address: '[العنوان]',
      title: 'أحمد محمود عبد الله',
      isLegalEntity: false,
      fileNo: ['3', '118', '22', '908', '4'],
      regNo: '234567891',
      combined: false,
      mamuriyaIncome: 'المنتزه أول',
      mamuriyaVat: kNoOffice,
      taxTypes: [tt('أرباح تجارية', '2021', '2023', false)],
    ),
    OfficeFile(
      id: 'f3',
      code: 3,
      kind: FileKind.tax,
      clientIds: ['c4', 'c3'],
      activity: 'صناعة بلاستيك',
      address: '[العنوان]',
      title: 'مصنع الأمل للبلاستيك',
      combined: false,
      mamuriyaIncome: 'محرم بك ثان',
      mamuriyaVat: 'محرم بك',
      fileNo: ['7', '305', '41', '2210', '1'],
      regNo: '345678912',
      taxTypes: [
        tt('أرباح تجارية', '2019', '2022', false),
        tt('دمغة', '2018', '2021', false),
        tt('كسب عمل', '2019', '2022', false),
        tt('قيمة مضافة', '2020', '2023', false),
      ],
    ),
    OfficeFile(
      id: 'f4',
      code: 4,
      kind: FileKind.tax,
      clientIds: ['c5'],
      activity: 'بيع عقار',
      address: '[العنوان]',
      title: 'سامي حسن',
      isLegalEntity: false,
      workArea: 'الاستشارات والعقود',
      taxTypes: [tt('تصرفات عقارية', '', '', false)],
    ),
    OfficeFile(
      id: 'f5',
      code: 5,
      kind: FileKind.tax,
      clientIds: ['c6'],
      activity: 'صناعات غذائية',
      address: '[العنوان]',
      title: 'شركة السلام للأغذية',
      workArea: 'التحصيل والحجز',
      mamuriya: 'مركز كبار ومتوسطي الممولين وجه بحري',
      taxTypes: [
        tt('أرباح تجارية', '2020', '2022', true),
        tt('قيمة مضافة', '2021', '2023', true),
      ],
    ),
    OfficeFile(
      id: 'f6',
      code: 6,
      kind: FileKind.tax,
      clientIds: ['c7'],
      activity: 'مقاولات',
      address: '[العنوان]',
      title: 'شركة الفجر للمقاولات',
      mamuriya: 'مركز كبار ومتوسطي الممولين وجه بحري',
      taxTypes: [
        tt('أرباح تجارية', '2021', '2023', true),
        tt('قيمة مضافة', '2022', '2023', true),
        tt('كسب عمل', '2021', '2023', true),
      ],
    ),
    OfficeFile(
      id: 'f7',
      code: 7,
      kind: FileKind.tax,
      clientIds: ['c8'],
      activity: 'توريدات',
      address: '[العنوان]',
      title: 'مؤسسة الندى للتوريدات',
      mamuriya: 'مركز كبار ومتوسطي الممولين وجه بحري',
      taxTypes: [tt('قيمة مضافة', '2022', '2023', true)],
    ),
    OfficeFile(
      id: 'f8',
      code: 8,
      kind: FileKind.legal,
      clientIds: ['c1'],
      title: 'شركة النور للتجارة',
      legalType: 'مدني',
      legalFields: {
        'المحكمة': '[اسم المحكمة]',
        'الدائرة': '[رقم الدائرة]',
        'رقم الدعوى': '1234',
        'السنة': '${t.year}',
        'صفة الموكل': 'مدعٍ',
        'الجلسة القادمة': d(12).toIso8601String(),
        'الخصم': '[اسم الخصم]',
      },
      notes: 'المدعي يطالب بفسخ عقد التوريد ورد المبالغ المدفوعة',
    ),
  ];

  final forms = [
    TaxForm(
      id: 'fm1',
      fileId: 'f1',
      isDecision: false,
      name: 'نموذج 19 ضرائب',
      days: 30,
      taxType: 'أرباح تجارية',
      noticeDate: d(-27),
      outgoingNo: '4512',
      outgoingDate: d(-30),
      periodFrom: '1/1/2019',
      periodTo: '31/12/2021',
      impact: '[المبلغ]',
      createdBy: mm('m1'),
    ),
    TaxForm(
      id: 'fm2',
      fileId: 'f3',
      isDecision: true,
      name: 'قرار لجنة طعن',
      days: 60,
      taxType: 'قيمة مضافة',
      noticeDate: d(-22),
      issueDate: d(-25),
      decisionNo: '[—]',
      impact: '[المبلغ]',
      createdBy: mm('m2'),
    ),
    TaxForm(
      id: 'fm4',
      fileId: 'f1',
      category: kCatRuling,
      name: 'حكم أول درجة',
      days: 60,
      taxType: 'أرباح تجارية',
      court: kCourtAdmin,
      circuit: '[رقم الدائرة]',
      caseNo: '[رقم الدعوى]',
      judicialYear: '78',
      noticeDate: d(-12),
      verdict: '[منطوق الحكم]',
      createdBy: mm('m1'),
    ),
    TaxForm(
      id: 'fm5',
      fileId: 'f1',
      category: kCatExam,
      examNotice: true,
      name: 'نموذج 4 فحص',
      days: 7,
      taxType: 'أرباح تجارية',
      sap: true,
      outgoingNo: '7781',
      outgoingDate: d(-3),
      noticeDate: d(-3),
      examDate: d(12),
      examMode: 'مكتبي',
      periodFrom: '1/1/2022',
      periodTo: '31/12/2023',
      createdBy: mm('m1'),
    ),
    TaxForm(
      id: 'fm6',
      fileId: 'f3',
      category: kCatExam,
      name: 'نموذج 4/3 فحص',
      days: 15,
      taxType: 'قيمة مضافة',
      sap: false,
      outgoingNo: '3390',
      outgoingDate: d(-8),
      noticeDate: d(-4),
      periodFrom: '1/1/2021',
      periodTo: '31/12/2022',
      examiner: '[اسم المأمور]',
      createdBy: mm('m2'),
    ),
    TaxForm(
      id: 'fm3',
      fileId: 'f2',
      isDecision: false,
      name: 'نموذج 38 مرتبات',
      days: 30,
      taxType: 'كسب عمل',
      noticeDate: d(-9),
      impact: '[المبلغ]',
      createdBy: mm('m1'),
    ),
  ];

  final tasks = [
    TaskItem(
      id: 't1',
      fileId: 'f3',
      title: 'إعداد صحيفة الطعن على قرار لجنة الطعن',
      details: 'مراجعة أسباب القرار وإعداد المذكرة بالدفوع، وتجهيز المستندات للتقديم قبل الميعاد',
      assigneeId: mm('m3'),
      assignedById: mm('m1'),
      due: d(6),
      createdAt: d(-1),
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
      lastUpdate: 'أُسندت',
    ),
    TaskItem(
      id: 't2',
      fileId: 'f1',
      title: 'مراجعة إقرار القيمة المضافة',
      assigneeId: mm('m4'),
      assignedById: mm('m2'),
      due: d(11),
      status: TaskStatus.doing,
      createdAt: d(-3),
      updatedAt: d(-1).add(const Duration(hours: 11)),
      lastUpdate: 'بدأ التنفيذ',
    ),
    TaskItem(
      id: 't3',
      fileId: 'f6',
      title: 'تجهيز صور التوكيلات',
      assigneeId: mm('m5'),
      assignedById: mm('m1'),
      due: d(2),
      status: TaskStatus.done,
      createdAt: d(-4),
      updatedAt: DateTime.now().subtract(const Duration(minutes: 40)),
      lastUpdate: 'تم التنفيذ',
      doneNote: 'التوكيلات اتصورت ورُفعت على الملف',
    ),
  ];

  // الإجازات الرسمية الثابتة للسنة الحالية والقادمة (تُعدَّل حسب إعلان الحكومة).
  final hol = <Holiday>[];
  var hi = 0;
  for (final y in [t.year, t.year + 1]) {
    for (final h in [
      (1, 7, 'عيد الميلاد المجيد'),
      (1, 25, 'عيد الشرطة وثورة 25 يناير'),
      (4, 25, 'عيد تحرير سيناء'),
      (5, 1, 'عيد العمال'),
      (6, 30, 'ذكرى ثورة 30 يونيو'),
      (7, 23, 'عيد ثورة 23 يوليو'),
      (10, 6, 'عيد القوات المسلحة'),
    ]) {
      hol.add(
        Holiday(id: 'h${hi++}', date: DateTime(y, h.$1, h.$2), name: h.$3),
      );
    }
  }

  // الإقرارات السابقة مقدَّمة، ما عدا إقرار واحد متأخر لشركة السلام للأغذية (للتوضيح).
  final cal = HolidayCalendar(hol.map((h) => h.date));
  final returns = <ReturnRecord>[];
  var ri = 0;
  for (final f in files) {
    final past = generateReturns(
      f,
      cal,
      t.subtract(const Duration(days: 80)),
      t.subtract(const Duration(days: 1)),
    );
    for (var i = 0; i < past.length; i++) {
      final r = past[i];
      if (f.id == 'f5' && i == past.length - 1) continue;
      returns.add(
        ReturnRecord(
          id: 'r${ri++}',
          fileId: f.id,
          key: r.key,
          submittedAt: r.due.effective.subtract(const Duration(days: 6)),
          submittedBy: mm(ri.isEven ? 'm4' : 'm2'),
        ),
      );
    }
  }

  return {
    Col.members: members.map((e) => e.toMap()).toList(),
    Col.clients: clients.map((e) => e.toMap()).toList(),
    Col.files: files.map((e) => e.toMap()).toList(),
    Col.forms: forms.map((e) => e.toMap()).toList(),
    Col.returns: returns.map((e) => e.toMap()).toList(),
    Col.attachments: <Map<String, dynamic>>[],
    Col.tasks: tasks.map((e) => e.toMap()).toList(),
    Col.notices: <Map<String, dynamic>>[],
    Col.holidays: hol.map((e) => e.toMap()).toList(),
    Col.log: <Map<String, dynamic>>[],
    Col.settings: [
      {
        'id': 'jobs',
        'value': ['مدير المكتب', 'محامٍ', 'محاسب', 'موظف إداري', 'موظف'],
      },
      {'id': 'demo', 'value': true},
    ],
  };
}
