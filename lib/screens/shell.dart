import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../services/update_service.dart';
import '../state/app_state.dart';
import '../widgets/update_sheet.dart';
import '../widgets/ui.dart';
import 'clients_screen.dart';
import 'files_screen.dart';
import 'forms_screen.dart';
import 'home_screen.dart';
import 'more_screen.dart';

/// الهيكل الرئيسي: 5 تبويبات، ولكل تبويب مسار تنقل خاص حتى يبقى شريط التنقل ظاهراً داخل الملف.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// من أي شاشة، حتى المفتوحة فوق التطبيق كله (ملف جديد مثلاً).
  static MainShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainShellState>() ??
      MainShellState.current;
  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  static MainShellState? current;
  int index = 0;

  static const _app = MethodChannel('alsayeh/app');

  @override
  void initState() {
    super.initState();
    current = this;
    UpdateController.I.addListener(_onUpdate);
  }

  @override
  void dispose() {
    UpdateController.I.removeListener(_onUpdate);
    if (current == this) current = null;
    super.dispose();
  }

  bool _readyShown = false;

  /// اكتمل التنزيل والتطبيق في الخلفية: أول ما يرجع تظهر «التحديث جاهز للتثبيت».
  void _onUpdate() {
    final c = UpdateController.I;
    if (!c.ready || !c.promptReady || _readyShown || !mounted) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    _readyShown = true;
    c.promptReady = false;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await showUpdateReadySheet(context);
      _readyShown = false;
    });
  }

  /// الخروج أثناء تنزيل التحديث: التطبيق ينتقل للخلفية بدل أن يُغلق، فيكمل التنزيل.
  Future<void> _exit() async {
    if (UpdateController.I.downloading) {
      try {
        await _app.invokeMethod<void>('moveToBack');
        return;
      } catch (_) {}
    }
    await SystemNavigator.pop();
  }

  final _keys = List.generate(5, (_) => GlobalKey<NavigatorState>());
  static const _items = [
    ('home', 'الرئيسية'),
    ('users', 'العملاء'),
    ('folder', 'الملفات'),
    ('cal', 'المواعيد'),
    ('grid', 'الخيارات'),
  ];

  /// التبويبات بترتيب فتحها، ليرجع زر الرجوع للتبويب السابق مباشرة لا للرئيسية.
  final List<int> _history = [];

  void select(int i, {bool reset = false}) {
    if (i == index || reset) _keys[i].currentState?.popUntil((r) => r.isFirst);
    if (i != index) {
      _history
        ..remove(index)
        ..add(index);
    }
    setState(() => index = i);
  }

  /// يفتح شاشة داخل التبويب الحالي، فيرجع منها للشاشة التي جاء منها.
  void openHere(Widget page) =>
      _keys[index].currentState?.push(MaterialPageRoute(builder: (_) => page));

  /// يفتح شاشة داخل تبويب معين.
  void openIn(int tab, Widget page) {
    select(tab, reset: true);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _keys[tab].currentState?.push(
        MaterialPageRoute(builder: (_) => page),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final roots = <Widget>[
      const HomeScreen(),
      const ClientsScreen(),
      const FilesScreen(),
      const FormsScreen(),
      const MoreScreen(),
    ];
    final alert = context.select<AppState, String?>((s) => s.repo.syncAlert);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = _keys[index].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        } else if (_history.isNotEmpty) {
          setState(() => index = _history.removeLast());
        } else if (index != 0) {
          setState(() => index = 0);
        } else {
          final dl = UpdateController.I.downloading;
          final ok = await confirm(
            context,
            'الخروج من التطبيق؟',
            dl
                ? 'تنزيل التحديث هيكمل في الخلفية، وأول ما يخلص هتلاقي «التحديث جاهز للتثبيت».'
                : 'هتقفل التطبيق، وبياناتك محفوظة.',
            yes: 'خروج',
          );
          if (ok) await _exit();
        }
      },
      child: Scaffold(
        backgroundColor: p.bg,
        body: IndexedStack(
          index: index,
          children: [
            for (var i = 0; i < 5; i++)
              Navigator(
                key: _keys[i],
                onGenerateRoute: (_) =>
                    MaterialPageRoute(builder: (_) => roots[i]),
              ),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const UpdateStrip(),
            if (alert != null)
              Container(
                width: double.infinity,
                color: p.redSoft,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(
                  children: [
                    AppIcon('info', color: p.red, size: 18),
                    const Gap(8),
                    Expanded(
                      child: Text(
                        alert,
                        style: txt(
                          FS.meta,
                          p.red,
                          w: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              // الشريط الفاتح («هوية المصلحة» النهاري) بخط رفيع فوقه يفصله عن الصفحة.
              decoration: BoxDecoration(
                color: p.navBg,
                border: p.navBg.computeLuminance() > 0.5 ? Border(top: BorderSide(color: p.line)) : null,
              ),
              padding: EdgeInsets.fromLTRB(
                6,
                6,
                6,
                8 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        label: _items[i].$2,
                        child: InkWell(
                          onTap: () => select(i),
                          child: SizedBox(
                            height: 52,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 52,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: i == index
                                        ? p.gold.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: i == index
                                          ? p.gold
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: AppIcon(
                                    _items[i].$1,
                                    color: i == index ? p.gold : p.navMut,
                                    size: 21,
                                    weight: i == index ? 2 : 1.8,
                                  ),
                                ),
                                const Gap(3),
                                Text(
                                  _items[i].$2,
                                  style: txt(
                                    FS.cap,
                                    i == index ? p.gold : p.navMut,
                                    w: i == index
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
