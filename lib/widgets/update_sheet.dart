import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../services/update_service.dart';
import 'ui.dart';
import 'nav.dart';

/// رسالة «يوجد تحديث» والتنزيل داخل التطبيق بمؤشر تقدم، ثم فتح التثبيت من التطبيق نفسه.
Future<void> showUpdateSheet(BuildContext context, UpdateInfo info) =>
    showAppSheet<void>(
      context,
      title: 'يوجد تحديث جديد',
      sub: 'الإصدار ${info.version}',
      children: (c) => [_UpdateBody(info: info)],
    );

class _UpdateBody extends StatefulWidget {
  const _UpdateBody({required this.info});
  final UpdateInfo info;
  @override
  State<_UpdateBody> createState() => _UpdateBodyState();
}

enum _Stage { ready, downloading, installing, failed }

class _UpdateBodyState extends State<_UpdateBody> {
  _Stage stage = _Stage.ready;
  int got = 0, total = 0;
  File? apk;
  String err = '';

  Future<void> _start() async {
    setState(() {
      stage = _Stage.downloading;
      got = 0;
      total = 0;
    });
    try {
      apk ??= await UpdateService.download(widget.info, (g, t) {
        if (mounted) {
          setState(() {
            got = g;
            total = t;
          });
        }
      });
      await _install();
    } catch (_) {
      apk = null;
      if (mounted) {
        setState(() {
          stage = _Stage.failed;
          err = 'توقّف التنزيل. تأكد من الإنترنت ثم أعد المحاولة.';
        });
      }
    }
  }

  Future<void> _install() async {
    if (mounted) setState(() => stage = _Stage.installing);
    final ok = await UpdateService.install(apk!);
    if (!ok && mounted) {
      setState(() {
        stage = _Stage.failed;
        err = 'تعذّر فتح التثبيت. أعد المحاولة، ولو تكرر أبلغ الدعم الفني.';
      });
    }
  }

  String _mb(int b) => (b / 1048576).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final frac = total > 0 ? (got / total).clamp(0.0, 1.0) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.info.notes.isNotEmpty) ...[
          Text(
            'الجديد في هذا الإصدار',
            style: txt(FS.meta, p.ink, w: FontWeight.w600),
          ),
          const Gap(6),
          for (final n in widget.info.notes.take(10))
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
        if (stage == _Stage.downloading) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 8,
              color: p.gold,
              backgroundColor: p.chip,
            ),
          ),
          const Gap(6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'جاري التنزيل داخل التطبيق…',
                  style: txt(FS.meta, p.ink, w: FontWeight.w600),
                ),
              ),
              Text(
                frac != null
                    ? '${(frac * 100).round()}%  ·  ${_mb(got)} من ${_mb(total)} م.ب'
                    : '${_mb(got)} م.ب',
                textDirection: TextDirection.rtl,
                style: txt(FS.meta, p.mut),
              ),
            ],
          ),
          const Gap(4),
          Text('لا تغلق التطبيق حتى يكتمل التنزيل.', style: txt(FS.cap, p.mut)),
        ],
        if (stage == _Stage.installing) ...[
          const NoteBox(
            icon: 'info',
            text: 'اكتمل التنزيل. اضغط «تثبيت» في رسالة أندرويد. وفي أول مرة فقط قد تظهر رسالة «لأمانك…»: اضغط «الإعدادات» وفعّل «السماح من هذا المصدر» ثم ارجع واضغط «تثبيت». بياناتك تبقى كما هي.',
          ),
          const Gap(10),
          PBtn('فتح التثبيت مرة أخرى', icon: 'download', onTap: _install),
        ],
        if (stage == _Stage.failed) ...[
          Text(err, style: txt(FS.meta, p.red, w: FontWeight.w600)),
          const Gap(10),
        ],
        if (stage == _Stage.ready || stage == _Stage.failed)
          Row(
            children: [
              Expanded(
                child: PBtn(
                  stage == _Stage.failed ? 'إعادة المحاولة' : 'تحديث الآن',
                  icon: 'download',
                  onTap: apk != null && stage == _Stage.failed
                      ? _install
                      : _start,
                ),
              ),
              const Gap(8),
              Expanded(child: OBtn('لاحقاً', onTap: () => popSelf(context))),
            ],
          ),
        if (stage == _Stage.installing) ...[
          const Gap(8),
          OBtn('إغلاق', onTap: () => popSelf(context)),
        ],
      ],
    );
  }
}
