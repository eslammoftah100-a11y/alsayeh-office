import '../core/platform.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../state/app_state.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';

/// سلة المهملات (للمالك ومدير المكتب): العملاء والملفات المحذوفة، تُحذف نهائياً بعد 30 يوماً أو بالتفريغ.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final now = DateTime.now();
    if (!s.can('trash.view'))
      return const NoAccessScreen(title: 'سلة المهملات');
    final list = s.trash;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'سلة المهملات',
            sub: list.isEmpty
                ? 'فارغة'
                : '${itemsCount(list.length)} · تُحذف نهائياً بعد ${daysCount(kTrashDays)}',
            right: [
              if (list.isNotEmpty && s.can('trash.empty'))
                HBtn(
                  icon: 'trash',
                  label: 'تفريغ السلة',
                  onTap: () async {
                    if (await confirmSecureDelete(
                      context,
                      title: 'تفريغ سلة المهملات؟',
                      body:
                          'سيُحذف نهائياً كل ما في السلة (${list.length})، ومعه صور ومستندات الملفات المحذوفة. لا يمكن التراجع بعد ذلك.\n\nبعد التأكيد سيُطلب منك ${isDesktop ? 'كلمة المرور' : 'البصمة، أو كلمة المرور'}.',
                      yes: 'تفريغ',
                      note: 'الحذف النهائي لا يمكن التراجع عنه',
                      undo: kUndoNever,
                    )) {
                      await s.emptyTrash();
                      if (context.mounted)
                        doneToast('تم تفريغ سلة المهملات', context: context);
                    }
                  },
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const OwnerHint(
                  'يبقى المحذوف هنا 30 يوماً ثم يُمسح تلقائياً، والملف السري يظل سرياً. أما «حذف نهائي» و«تفريغ السلة» فلا رجوع فيهما.',
                  managers: true,
                  pad: EdgeInsets.only(bottom: 10),
                ),
                if (list.isEmpty)
                  const EmptyState(
                    text: 'لا يوجد شيء في سلة المهملات',
                    icon: 'trash',
                  ),
                for (final x in list) ...[
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            AppIcon(
                              x.isFile ? 'folder' : 'users',
                              color: p.mut,
                              size: 20,
                            ),
                            const Gap(10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    x.isFile
                                        ? 'ملف ${codeStr(x.code)} · ${x.title}'
                                        : x.title,
                                    style: txt(
                                      FS.data,
                                      p.ink,
                                      w: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${x.isFile ? 'ملف' : 'عميل'} · حذفه ${s.member(x.deletedBy)?.name ?? '—'} ${relative(x.deletedAt)}',
                                    style: txt(FS.cap, p.mut),
                                  ),
                                ],
                              ),
                            ),
                            Pill(
                              x.daysLeft(now) <= 1
                                  ? 'يُحذف اليوم'
                                  : 'باقٍ ${daysCount(x.daysLeft(now))}',
                              bg: x.daysLeft(now) <= 5 ? p.redSoft : null,
                              fg: x.daysLeft(now) <= 5 ? p.red : null,
                            ),
                          ],
                        ),
                        if (s.canAny(['trash.restore', 'trash.empty'])) ...[
                          const Gap(10),
                          Row(
                            children: [
                              if (s.can('trash.restore'))
                                Expanded(
                                  child: PBtn(
                                    'استرجاع',
                                    icon: 'refresh',
                                    height: 40,
                                    onTap: () async {
                                      await s.restoreTrash(x);
                                      if (context.mounted)
                                        doneToast(
                                          x.isFile
                                              ? 'تم استرجاع الملف ${codeStr(x.code)} برقمه'
                                              : 'تم استرجاع ${x.title}',
                                          context: context,
                                        );
                                    },
                                  ),
                                ),
                              if (s.can('trash.restore') &&
                                  s.can('trash.empty'))
                                const Gap(8),
                              if (s.can('trash.empty'))
                                Expanded(
                                  child: OBtn(
                                    'حذف نهائي',
                                    icon: 'trash',
                                    height: 40,
                                    onTap: () async {
                                      if (await confirmSecureDelete(
                                        context,
                                        title: 'حذف نهائي؟',
                                        body:
                                            'سيُحذف «${x.title}» نهائياً${x.isFile ? ' ومعه صور ومستندات الملف' : ''}، ولا يمكن استرجاعه بعد ذلك.${x.isFile ? ' ورقم الملف ${codeStr(x.code)} لا يُعطى لأي ملف آخر.' : ''}\n\nبعد التأكيد سيُطلب منك ${isDesktop ? 'كلمة المرور' : 'البصمة، أو كلمة المرور'}.',
                                        yes: 'حذف نهائي',
                                        note:
                                            'الحذف النهائي لا يمكن التراجع عنه',
                                        undo: kUndoNever,
                                      )) {
                                        await s.purgeTrash(x);
                                        if (context.mounted)
                                          doneToast(
                                            'تم الحذف نهائياً',
                                            context: context,
                                          );
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(10),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
