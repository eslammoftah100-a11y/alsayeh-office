/// سجل الإصدارات لشاشة «ما الجديد». الأحدث أولاً، ورقم البناء نفسه الموجود في pubspec.
/// بلا تواريخ (قرار 2026-12-19). النسخة النهائية 1.0.0 تبدأ السجل من جديد.
class ReleaseNote {
  const ReleaseNote(this.version, this.build, this.items);
  final String version;
  final int build;
  final List<String> items;
}

const List<ReleaseNote> kReleases = [
  ReleaseNote('1.0.0', 7, [
    'العملاء والملفات الضريبية والقانونية، وأنواع الضريبة بآخر فحص وآخر ربط وأساس الربط',
    'الإقرارات والنماذج ونماذج الفحص، وقرارات اللجان وأحكام المحاكم، بمواعيد الطعن والتنبيهات',
    'المستندات والتوكيلات، وإسناد المهام ومتابعتها',
    'دليل المأموريات الضريبية بالإسكندرية',
    'التقارير والتصدير إلى Excel وPDF، والنسخ الاحتياطي، وسلة المهملات',
    'التحديث من داخل التطبيق',
  ]),
];

ReleaseNote get kCurrentRelease => kReleases.first;
