import 'dart:io' show Platform;

import '../core/platform.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../services/update_service.dart';
import 'ui.dart';
import 'nav.dart';

/// رسالة التحديث (1.14): لا تُغلق باللمس خارجها ولا بالسحب. بعد «تحديث الآن» يستمر التنزيل
/// ولو رجع المستخدم أو خرج من التطبيق، ويظهر شريط أخضر بالتقدم، ثم «التحديث جاهز للتثبيت».
/// مؤشر واحد فقط (1.16): أثناء ظهور النافذة يختفي الشريط السفلي، و«متابعة التحديث في الخلفية»
/// تغلقها فيظهر الشريط، والضغط على الشريط يعيدها.
Future<void> showUpdateSheet(BuildContext context, UpdateInfo info) =>
    _withSheet(
      showAppSheet<void>(
        context,
        title: 'يوجد تحديث جديد',
        sub: 'الإصدار ${info.version}',
        dismissible: false,
        children: (c) => [UpdateBody(info: info)],
      ),
    );

Future<void> _withSheet(Future<void> f) async {
  final c = UpdateController.I;
  c.setSheetOpen(true);
  try {
    await f;
  } finally {
    c.setSheetOpen(false);
  }
}

/// رسالة «التحديث جاهز للتثبيت» بعد اكتمال التنزيل (عند الرجوع للتطبيق أو فتحه).
Future<void> showUpdateReadySheet(BuildContext context) {
  final c = UpdateController.I;
  return _withSheet(
    showAppSheet<void>(
      context,
      title: 'التحديث جاهز للتثبيت',
      sub: c.info == null ? null : 'الإصدار ${c.info!.version}',
      dismissible: false,
      children: (_) => [UpdateBody(info: c.info!)],
    ),
  );
}

/// شريط أخضر متحرك فوق شريط التنقل أثناء التنزيل، ثم «التحديث جاهز للتثبيت» بزر تثبيت.
class UpdateStrip extends StatelessWidget {
  const UpdateStrip({super.key});
  @override
  Widget build(BuildContext context) {
    final c = UpdateController.I;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final p = AppPalette.of(context);
        if (c.sheetOpen) return const SizedBox.shrink();
        if (c.downloading) {
          return Semantics(
            button: true,
            label: 'جاري تنزيل التحديث',
            child: MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
              behavior: HitTestBehavior.opaque,
              onTap: () => showUpdateSheet(context, c.info!),
              child: Container(
                width: double.infinity,
                color: p.wab,
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AppIcon('download', color: p.grn, size: 16),
                        const Gap(8),
                        Expanded(
                          child: Text(
                            'جاري تنزيل التحديث ${c.info?.version ?? ''} في الخلفية',
                            style: txt(FS.meta, p.wai, w: FontWeight.w600),
                          ),
                        ),
                        Text(
                          '${c.percent}%',
                          style: txt(FS.meta, p.wai, w: FontWeight.w700),
                        ),
                      ],
                    ),
                    const Gap(5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: c.frac,
                        minHeight: 4,
                        color: p.grn,
                        backgroundColor: p.grn.withValues(alpha: 0.18),
                      ),
                    ),
                  ],
                ),
              ),
            )),
          );
        }
        if (c.ready) {
          return Semantics(
            button: true,
            label: 'التحديث جاهز للتثبيت',
            child: MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
              behavior: HitTestBehavior.opaque,
              onTap: c.install,
              child: Container(
                width: double.infinity,
                color: p.wab,
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                child: Row(
                  children: [
                    AppIcon('check', color: p.grn, size: 18, weight: 2.4),
                    const Gap(8),
                    Expanded(
                      child: Text(
                        'التحديث جاهز للتثبيت',
                        style: txt(FS.meta, p.wai, w: FontWeight.w700),
                      ),
                    ),
                    Text(
                      'تثبيت',
                      style: txt(FS.meta, p.grn, w: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            )),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

/// 1.60: شاشة الدخول: شريط «يوجد تحديث جديد» يظهر وحده إذا نُشر إصدار أحدث، فالتحديث لا ينتظر الدخول
/// ولا خادم المكتب. التحقق تلقائي وصامت، وبلا إنترنت لا يظهر شيء.
class LoginUpdateStrip extends StatefulWidget {
  const LoginUpdateStrip({super.key});
  @override
  State<LoginUpdateStrip> createState() => _LoginUpdateStripState();
}

class _LoginUpdateStripState extends State<LoginUpdateStrip> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final c = UpdateController.I;
    if (Platform.environment.containsKey('FLUTTER_TEST') || c.downloading || c.ready) return;
    try {
      await c.restore();
      if (!c.downloading && !c.ready) await c.check();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = UpdateController.I;
    return SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final info = c.available;
          if (c.downloading || c.ready || info == null || c.sheetOpen) return const UpdateStrip();
          final p = AppPalette.of(context);
          return Semantics(
            button: true,
            label: 'يوجد تحديث جديد',
            child: Material(
              color: p.wab,
              child: InkWell(
                key: const Key('login-update'),
                mouseCursor: WidgetStateMouseCursor.clickable,
                onTap: () => showUpdateSheet(context, info),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
                  child: Row(
                    children: [
                      AppIcon('download', color: p.grn, size: 18),
                      const Gap(9),
                      Expanded(
                        child: Text(
                          'يوجد تحديث جديد · الإصدار ${info.version.replaceFirst(RegExp(r'\.0$'), '')}',
                          style: txt(FS.meta, p.wai, w: FontWeight.w700),
                        ),
                      ),
                      const Gap(8),
                      Text('تحديث الآن', style: txt(FS.meta, p.grn, w: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class UpdateBody extends StatelessWidget {
  const UpdateBody({super.key, required this.info});
  final UpdateInfo info;

  String _mb(int b) => (b / 1048576).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final c = UpdateController.I;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final p = AppPalette.of(context);
        final mine = c.info?.build == info.build;
        final stage = mine ? c.stage : UpdStage.idle;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (info.notes.isNotEmpty && stage != UpdStage.ready) ...[
              Text(
                'الجديد في هذا الإصدار',
                style: txt(FS.meta, p.ink, w: FontWeight.w600),
              ),
              const Gap(6),
              for (final n in info.notes.take(10))
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: AppIcon(
                          'check',
                          color: p.gold,
                          size: 13,
                          weight: 2.4,
                        ),
                      ),
                      const Gap(6),
                      Expanded(
                        child: Text(n, style: txt(FS.meta, p.mut, height: 1.5)),
                      ),
                    ],
                  ),
                ),
              const Gap(12),
            ],
            if (stage == UpdStage.downloading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: c.frac,
                  minHeight: 8,
                  color: p.grn,
                  backgroundColor: p.chip,
                ),
              ),
              const Gap(6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'جاري تنزيل التحديث…',
                      style: txt(FS.meta, p.ink, w: FontWeight.w600),
                    ),
                  ),
                  Text(
                    c.frac != null
                        ? '${c.percent}%  ·  ${_mb(c.got)} من ${_mb(c.total)} م.ب'
                        : '${_mb(c.got)} م.ب',
                    textDirection: TextDirection.rtl,
                    style: txt(FS.meta, p.mut),
                  ),
                ],
              ),
              const Gap(8),
              NoteBox(
                icon: 'info',
                text: 'التنزيل مستمر حتى لو رجعت أو خرجت من التطبيق. «متابعة التحديث في الخلفية» تنزّل المؤشر لشريط أخضر أسفل الشاشة، والضغط عليه يرجّعه هنا. ولو اتقفل التطبيق يكمل من حيث توقف.',
                bg: p.wab,
                fg: p.wai,
              ),
              const Gap(10),
              OBtn(
                'متابعة التحديث في الخلفية',
                icon: 'download',
                onTap: () => popSelf(context),
              ),
            ],
            if (stage == UpdStage.ready) ...[
              NoteBox(
                icon: 'check',
                text:
                    isDesktop
                        ? 'التحديث ${info.version} جاهز. اضغط «تثبيت الآن»: يُغلق التطبيق ويُثبَّت ثم يفتح من جديد. بياناتك تبقى كما هي.'
                        : 'التحديث ${info.version} جاهز للتثبيت. اضغط «تثبيت الآن» ثم «تثبيت» في رسالة أندرويد. بياناتك تبقى كما هي.',
                bg: p.wab,
                fg: p.wai,
              ),
              if (!isDesktop) const Gap(8),
              if (!isDesktop) Text(
                'في أول مرة فقط قد تظهر رسالة «لأمانك…»: اضغط «الإعدادات» وفعّل «السماح من هذا المصدر» ثم ارجع واضغط «تثبيت».',
                style: txt(FS.cap, p.mut, height: 1.6),
              ),
              const Gap(12),
              Row(
                children: [
                  Expanded(
                    child: PBtn(
                      'تثبيت الآن',
                      icon: 'download',
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final ok = await c.install();
                        if (!ok && context.mounted) {
                          toast(
                            context,
                            'تعذّر فتح التثبيت. أعد المحاولة، ولو تكرر أبلغ الدعم الفني.',
                          );
                        }
                      },
                    ),
                  ),
                  const Gap(8),
                  Expanded(
                    child: OBtn('لاحقاً', onTap: () => popSelf(context)),
                  ),
                ],
              ),
            ],
            if (stage == UpdStage.failed) ...[
              Text(c.err, style: txt(FS.meta, p.red, w: FontWeight.w600)),
              const Gap(10),
            ],
            if (stage == UpdStage.idle || stage == UpdStage.failed)
              Row(
                children: [
                  Expanded(
                    child: PBtn(
                      stage == UpdStage.failed
                          ? 'استكمال التحديث'
                          : 'تحديث الآن',
                      icon: 'download',
                      onTap: () => c.start(info),
                    ),
                  ),
                  const Gap(8),
                  Expanded(
                    child: OBtn('لاحقاً', onTap: () => popSelf(context)),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}
