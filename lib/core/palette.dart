import 'package:material_ui/material_ui.dart';
import 'platform.dart';

/// ألوان الهوية المعتمدة (التصور v2). الذهبي للتفاعل في كل الثيمات، ما عدا «أزرق وأخضر» فالأخضر مكانه.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.id,
    required this.name,
    required this.dark,
    required this.deep,
    required this.ch,
    required this.ch2,
    required this.chl,
    required this.onch,
    required this.onch2,
    required this.bg,
    required this.surf,
    required this.ink,
    required this.mut,
    required this.line,
    required this.chip,
    required this.gold,
    required this.goldt,
    required this.golds,
    required this.red,
    required this.org,
    required this.grn,
    required this.wab,
    required this.wai,
    required this.extb,
    required this.extt,
    required this.redSoft,
    required this.navBg,
    Color? navMut,
  }) : navMut = navMut ?? onch2;

  final String id;
  final String name;
  final bool dark;
  final Color deep; // خلفية الشاشات الفاخرة
  final Color ch; // الهيدر والتنقل والكروت المميزة
  final Color ch2; // كروت فوق الهيدر
  final Color chl; // خطوط فوق الهيدر
  final Color onch;
  final Color onch2;
  final Color bg;
  final Color surf;
  final Color ink;
  final Color mut;
  final Color line;
  final Color chip;
  final Color gold;
  final Color goldt;
  final Color golds;
  final Color red;
  final Color org;
  final Color grn;
  final Color wab;
  final Color wai;
  final Color extb;
  final Color extt;
  final Color redSoft;
  final Color navBg;

  /// 1.34: لون أيقونات الشريط السفلي غير المختارة (يختلف لو الشريط فاتح، كما في «أزرق وأخضر» النهاري).
  final Color navMut;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith() => this;

  /// نسخة فاتحة من الألوان «الفاخرة» لشاشة الخيارات في الوضع النهاري (قرار 2026-12-18 23:12).
  AppPalette lightPanel() => AppPalette(
    id: id,
    name: name,
    dark: dark,
    deep: bg,
    ch: surf,
    ch2: chip,
    chl: line,
    onch: ink,
    onch2: mut,
    bg: bg,
    surf: surf,
    ink: ink,
    mut: mut,
    line: line,
    chip: chip,
    gold: gold,
    goldt: goldt,
    golds: golds,
    red: red,
    org: org,
    grn: grn,
    wab: wab,
    wai: wai,
    extb: extb,
    extt: extt,
    redSoft: redSoft,
    navBg: navBg,
    navMut: navMut,
  );

  @override
  AppPalette lerp(AppPalette? other, double t) =>
      t < 0.5 ? this : (other ?? this);

  static const Color _gold = Color(0xFFC9A45C);

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  static AppPalette _day({
    required String id,
    required String name,
    required Color hd,
    required Color bg,
    required Color ink,
    required Color mut,
    required Color chip,
    required Color line,
    Color? deep,
  }) {
    return AppPalette(
      id: id,
      name: name,
      dark: false,
      deep: deep ?? _mix(hd, Colors.black, 0.42),
      ch: hd,
      ch2: _mix(hd, Colors.white, 0.08),
      chl: _mix(hd, Colors.white, 0.16),
      onch: Colors.white,
      onch2: _mix(hd, Colors.white, 0.72),
      bg: bg,
      surf: Colors.white,
      ink: ink,
      mut: mut,
      line: line,
      chip: chip,
      gold: _gold,
      goldt: const Color(0xFF8A6A2A),
      golds: const Color(0xFFF6EFE0),
      red: const Color(0xFFC0392B),
      org: const Color(0xFFB45F06),
      grn: const Color(0xFF2E7D57),
      wab: const Color(0xFFE5F3EA),
      wai: const Color(0xFF1E7A46),
      extb: const Color(0xFFFFF1E0),
      extt: const Color(0xFF8A4B00),
      redSoft: const Color(0xFFFBE4E1),
      navBg: hd,
    );
  }

  static AppPalette _night({
    required String id,
    required String name,
    required Color hd,
    required Color bg,
    required Color card,
    required Color ink,
    required Color mut,
    required Color nav,
    required Color chip,
  }) {
    return AppPalette(
      id: id,
      name: name,
      dark: true,
      deep: _mix(bg, Colors.black, 0.25),
      ch: hd,
      ch2: _mix(hd, Colors.white, 0.08),
      chl: _mix(hd, Colors.white, 0.16),
      onch: Colors.white,
      onch2: _mix(hd, Colors.white, 0.68),
      bg: bg,
      surf: card,
      ink: ink,
      mut: mut,
      line: _mix(card, ink, 0.14),
      chip: chip,
      gold: _gold,
      goldt: const Color(0xFFDDBB76),
      golds: _mix(card, _gold, 0.18),
      red: const Color(0xFFF07A6C),
      org: const Color(0xFFE89A4C),
      grn: const Color(0xFF5CC28A),
      wab: _mix(card, const Color(0xFF5CC28A), 0.18),
      wai: const Color(0xFF6FD39B),
      extb: _mix(card, const Color(0xFFE89A4C), 0.2),
      extt: const Color(0xFFF2B36B),
      redSoft: _mix(card, const Color(0xFFF07A6C), 0.18),
      navBg: nav,
    );
  }

  /// 1.34: كل مظهر نهاري وبجواره ليلي.
  static final List<AppPalette> all = [
    _day(
      id: 'charcoal_day',
      name: 'فحمي · نهاري',
      hd: const Color(0xFF23262B),
      deep: const Color(0xFF17191C),
      bg: const Color(0xFFF3F3F1),
      ink: const Color(0xFF1D2024),
      mut: const Color(0xFF5A606B),
      chip: const Color(0xFFECECE8),
      line: const Color(0xFFE2E2DE),
    ),
    _night(
      id: 'charcoal_night',
      name: 'فحمي · ليلي',
      hd: const Color(0xFF23262B),
      bg: const Color(0xFF17191C),
      card: const Color(0xFF2A2D33),
      ink: const Color(0xFFF2F2F0),
      mut: const Color(0xFFA9AEB6),
      nav: const Color(0xFF1E2024),
      chip: const Color(0xFF353940),
    ),
    _day(
      id: 'blue_day',
      name: 'أزرق ملكي · نهاري',
      hd: const Color(0xFF1F4E9C),
      bg: const Color(0xFFF2F5FA),
      ink: const Color(0xFF14213D),
      mut: const Color(0xFF52607A),
      chip: const Color(0xFFE4EBF6),
      line: const Color(0xFFDCE3EE),
    ),
    _night(
      id: 'blue_night',
      name: 'أزرق ملكي · ليلي',
      hd: const Color(0xFF16264A),
      bg: const Color(0xFF0E1626),
      card: const Color(0xFF1B2A47),
      ink: const Color(0xFFEEF2FA),
      mut: const Color(0xFFA3B0C8),
      nav: const Color(0xFF121D35),
      chip: const Color(0xFF24365A),
    ),
    _day(
      id: 'green_day',
      name: 'أخضر زمردي · نهاري',
      hd: const Color(0xFF0F6B4F),
      bg: const Color(0xFFF1F6F3),
      ink: const Color(0xFF10261E),
      mut: const Color(0xFF4F6359),
      chip: const Color(0xFFE1EEE7),
      line: const Color(0xFFD7E5DD),
    ),
    _night(
      id: 'green_night',
      name: 'أخضر زمردي · ليلي',
      hd: const Color(0xFF12382B),
      bg: const Color(0xFF0C1814),
      card: const Color(0xFF17291F),
      ink: const Color(0xFFECF5F0),
      mut: const Color(0xFF9DB5A8),
      nav: const Color(0xFF0F231B),
      chip: const Color(0xFF1F3A2E),
    ),
    // 1.34: «أزرق وأخضر» بألوان تطبيق موسوعة النماذج الضريبية (deep وdeepNight)، والأخضر بدل الذهبي.
    const AppPalette(
      id: 'eta_day',
      name: 'أزرق وأخضر · نهاري',
      dark: false,
      deep: Color(0xFF00255A),
      ch: Color(0xFF00408F),
      ch2: Color(0xFF14508F),
      chl: Color(0xFF2A62A3),
      onch: Colors.white,
      onch2: Color(0xFFC3D5EE),
      bg: Color(0xFFF4F7FC),
      surf: Colors.white,
      ink: Color(0xFF0C1F3D),
      mut: Color(0xFF55657E),
      line: Color(0xFFD9E1EC),
      chip: Color(0xFFF2F6FB),
      gold: Color(0xFF00B437),
      goldt: Color(0xFF007A26),
      golds: Color(0xFFE6F8EB),
      red: Color(0xFFB3261E),
      org: Color(0xFFB45F06),
      grn: Color(0xFF00862B),
      wab: Color(0xFFE6F8EB),
      wai: Color(0xFF007A26),
      extb: Color(0xFFFFF1E0),
      extt: Color(0xFF8A4B00),
      redSoft: Color(0xFFFBE4E1),
      navBg: Colors.white,
      navMut: Color(0xFF55657E),
    ),
    const AppPalette(
      id: 'eta_night',
      name: 'أزرق وأخضر · ليلي',
      dark: true,
      deep: Color(0xFF051026),
      ch: Color(0xFF0B357A),
      ch2: Color(0xFF1A4184),
      chl: Color(0xFF2B4F8E),
      onch: Colors.white,
      onch2: Color(0xFFC3D5EE),
      bg: Color(0xFF071733),
      surf: Color(0xFF0C2145),
      ink: Color(0xFFEAF0FA),
      mut: Color(0xFFAFC2E0),
      line: Color(0xFF1E3E72),
      chip: Color(0xFF13305F),
      gold: Color(0xFF3CCB66),
      goldt: Color(0xFF62DD86),
      golds: Color(0xFF0F3D3A),
      red: Color(0xFFFF9A8F),
      org: Color(0xFFE89A4C),
      grn: Color(0xFF3CCB66),
      wab: Color(0xFF0F3D3A),
      wai: Color(0xFF62DD86),
      extb: Color(0xFF3A2E22),
      extt: Color(0xFFF2B36B),
      redSoft: Color(0xFF3A2430),
      navBg: Color(0xFF0B357A),
    ),
    // «كحلي» نهاري وليلي (آخر القائمة، فلا يتغير ترتيب المظاهر السابقة).
    _day(
      id: 'navy_day',
      name: 'كحلي · نهاري',
      hd: const Color(0xFF1E2547),
      deep: const Color(0xFF131833),
      bg: const Color(0xFFF3F3F1),
      ink: const Color(0xFF1D2024),
      mut: const Color(0xFF5A606B),
      chip: const Color(0xFFECECE8),
      line: const Color(0xFFE2E2DE),
    ),
    _night(
      id: 'navy_night',
      name: 'كحلي · ليلي',
      hd: const Color(0xFF1E2547),
      bg: const Color(0xFF0F1226),
      card: const Color(0xFF1D2340),
      ink: const Color(0xFFF0F1F8),
      mut: const Color(0xFFAAB0CA),
      nav: const Color(0xFF151A33),
      chip: const Color(0xFF2A3156),
    ),
  ];

  static AppPalette byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

/// سلم المقاسات الموحد (قرار 20:07).
class FS {
  static const double cap = 11;
  static const double meta = 12;
  static const double body = 13;
  static const double data = 14;
  static const double sub = 15;
  static const double h2 = 16;
  static const double title = 18;
  static const double num = 20;
}

const String kBodyFont = 'IBMPlexSansArabic';
const String kHeadFont = 'ReadexPro';
const Color kCream = Color(0xFFFBF8F2);

ThemeData buildTheme(AppPalette p) {
  final base = ThemeData(
    useMaterial3: true,
    // تحديد لوحة المفاتيح على الكمبيوتر هادئ؛ الإطار يرسمه KeyboardNav.
    focusColor: isDesktop ? const Color(0x0A808080) : null,
    brightness: p.dark ? Brightness.dark : Brightness.light,
    fontFamily: kBodyFont,
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: p.ch,
      brightness: p.dark ? Brightness.dark : Brightness.light,
      primary: p.ch,
      secondary: p.gold,
      surface: p.surf,
      onSurface: p.ink,
    ),
    extensions: [p],
  );
  return base.copyWith(
    pageTransitionsTheme: isDesktop ? const PageTransitionsTheme(builders: {TargetPlatform.windows: QuietFade(), TargetPlatform.linux: QuietFade(), TargetPlatform.macOS: QuietFade(), TargetPlatform.android: QuietFade()}) : null,
    textTheme: base.textTheme.apply(
      bodyColor: p.ink,
      displayColor: p.ink,
      fontFamily: kBodyFont,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.goldt,
      selectionColor: p.gold.withValues(alpha: 0.35),
      selectionHandleColor: p.gold,
    ),
    dividerColor: p.line,
    splashFactory: InkRipple.splashFactory,
    // الكمبيوتر: علامة اليد على كل ما يُضغط.
    textButtonTheme: const TextButtonThemeData(style: ButtonStyle(mouseCursor: WidgetStateMouseCursor.clickable)),
    filledButtonTheme: const FilledButtonThemeData(style: ButtonStyle(mouseCursor: WidgetStateMouseCursor.clickable)),
    elevatedButtonTheme: const ElevatedButtonThemeData(style: ButtonStyle(mouseCursor: WidgetStateMouseCursor.clickable)),
    outlinedButtonTheme: const OutlinedButtonThemeData(style: ButtonStyle(mouseCursor: WidgetStateMouseCursor.clickable)),
    iconButtonTheme: const IconButtonThemeData(style: ButtonStyle(mouseCursor: WidgetStateMouseCursor.clickable)),
    checkboxTheme: const CheckboxThemeData(mouseCursor: WidgetStateMouseCursor.clickable),
    listTileTheme: const ListTileThemeData(mouseCursor: WidgetStateMouseCursor.clickable),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.surf,
      headerBackgroundColor: p.ch,
      headerForegroundColor: p.onch,
      todayBorder: BorderSide(color: p.gold),
      dayBackgroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.gold : null,
      ),
      dayForegroundColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? const Color(0xFF17191C) : p.ink,
      ),
      confirmButtonStyle: TextButton.styleFrom(foregroundColor: p.goldt),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: p.mut),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.ch,
      contentTextStyle: TextStyle(
        fontFamily: kBodyFont,
        color: p.onch,
        fontSize: FS.body,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surf,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.bg,
      modalBackgroundColor: p.bg,
    ),
    switchTheme: SwitchThemeData(
      mouseCursor: WidgetStateMouseCursor.clickable,
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.gold : p.chl,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// يجعل الشاشات المصممة على الخلفية الفحمية فاتحة في الثيمات النهارية، وتبقى غامقة في الليلية.
class DayLight extends StatelessWidget {
  const DayLight({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final base = t.extension<AppPalette>()!;
    if (base.dark || base.deep == base.bg) return child;
    return Theme(
      data: t.copyWith(extensions: [base.lightPanel()]),
      child: child,
    );
  }
}

/// 1.60 الكمبيوتر: الصفحة الداخلية تظهر مكانها بهدوء بلا انزلاق ولا تكبير، فيبقى الإطار الغامق ثابتاً حولها.
class QuietFade extends PageTransitionsBuilder {
  const QuietFade();
  @override
  Duration get transitionDuration => const Duration(milliseconds: 240);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(opacity: animation.drive(CurveTween(curve: Curves.easeInOut)), child: child);
}
