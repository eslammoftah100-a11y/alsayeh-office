import '../core/platform.dart';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../widgets/nav.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';
import 'devices_screen.dart';
import 'recovery_screens.dart';
import 'settings_screens.dart';

/// صفحتي الشخصية: لكل عضو. الاسم والبريد والصورة يعدّلها صاحبها، والهاتف للمالك أو مدير المكتب فقط.
class ProfileScreen extends StatefulWidget implements EntryScreen {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController name, email;
  Uint8List? newPhoto;
  String? err;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final me = context.read<AppState>().me!;
    name = TextEditingController(text: me.name);
    email = TextEditingController(text: me.email);
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final p = AppPalette.of(context);
    final src = await showAppSheet<ImageSource>(
      context,
      title: 'صورتي الشخصية',
      children: (c) => [
        if (!isDesktop) OptRow(
          icon: 'cam',
          title: 'تصوير بالكاميرا',
          sub: 'صورة جديدة الآن',
          tint: p.ch,
          iconColor: p.gold,
          onTap: () => popSelf(c, ImageSource.camera),
        ),
        OptRow(
          icon: 'image',
          title: 'اختيار من المعرض',
          sub: isDesktop ? 'صورة من الكمبيوتر' : 'صورة من الموبايل',
          tint: p.ch,
          iconColor: p.gold,
          onTap: () => popSelf(c, ImageSource.gallery),
        ),
        OBtn('إلغاء', onTap: () => popSelf(c)),
      ],
    );
    if (src == null) return;
    try {
      final x = await ImagePicker().pickImage(
        source: src,
        imageQuality: 80,
        maxWidth: 600,
      );
      if (x == null) return;
      final b = await x.readAsBytes();
      if (mounted) setState(() => newPhoto = b);
    } catch (_) {
      if (mounted) toast(context, 'تعذّر اختيار الصورة');
    }
  }

  Future<void> _save() async {
    if (busy) return;
    setState(() {
      busy = true;
      err = null;
    });
    final e = await context.read<AppState>().updateMyProfile(
      name: name.text,
      email: context.read<AppState>().repo.isRemote ? null : email.text,
      photoBytes: newPhoto,
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      err = e;
    });
    if (e == null) popSelf(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final me = s.me!;
    final canPhone = s.canManage;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: 'صفحتي الشخصية', sub: me.job),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Tap(
                    onTap: _pick,
                    child: Stack(
                      children: [
                        newPhoto != null
                            ? Container(
                                width: 104,
                                height: 104,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.gold, width: 2),
                                  image: DecorationImage(
                                    image: MemoryImage(newPhoto!),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              )
                            : Avatar(
                                text: me.initial,
                                photo: me.photoPath,
                                size: 104,
                                bg: p.ch,
                                fg: p.onch,
                                borderColor: p.gold,
                              ),
                        PositionedDirectional(
                          end: 0,
                          bottom: 0,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: p.gold,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.bg, width: 2),
                            ),
                            child: const Center(
                              child: AppIcon(
                                'cam',
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Gap(6),
                Center(
                  child: Text(
                    'اضغط على الصورة لتغييرها، وتظهر لباقي أعضاء المكتب',
                    textAlign: TextAlign.center,
                    style: txt(FS.cap, p.mut),
                  ),
                ),
                const Gap(16),
                AppField(
                  label: 'الاسم',
                  controller: name,
                  icon: 'contact',
                  required: true,
                ),
                const Gap(12),
                AppField(
                  label: 'رقم التليفون (رقم الدخول)',
                  controller: TextEditingController(text: me.phone),
                  icon: 'contact',
                  ltr: true,
                  mic: false,
                  lock: true,
                  hint: canPhone
                      ? 'يغيّره المالك أو مدير المكتب من «أعضاء المكتب»'
                      : 'لا يغيّره إلا المالك أو مدير المكتب',
                ),
                const Gap(12),
                // 1.59: البريد لا يتغير من هنا إلا بكلمة السر الحالية وكود يصل إليه.
                if (!s.repo.isRemote)
                  AppField(
                    label: 'البريد الإلكتروني (اختياري)',
                    controller: email,
                    icon: 'info',
                    keyboard: TextInputType.emailAddress,
                    ltr: true,
                    mic: false,
                  )
                else ...[
                  AppField(
                    label: 'البريد الإلكتروني',
                    value: me.email,
                    placeholder: 'غير مسجل',
                    icon: 'mail',
                    ltr: me.email.isNotEmpty,
                    lock: true,
                    matchOk: me.emailOk,
                    onTap: () {},
                    hint: me.emailOk ? 'مؤكد، ويُستخدم لاستعادة كلمة السر' : (me.email.isEmpty ? 'سجّله لتستعيد به كلمة السر إذا نسيتها' : 'لم يتأكد بعد، فلا يُستخدم لاستعادة كلمة السر'),
                  ),
                  const Gap(8),
                  OBtn(
                    me.emailOk ? 'تغيير البريد الإلكتروني' : (me.email.isEmpty ? 'إضافة البريد الإلكتروني' : 'تأكيد البريد الإلكتروني'),
                    key: const Key('profile-email'),
                    icon: 'mail',
                    onTap: () => s.mailCodesReady ? push(context, const EmailScreen()) : toast(context, 'يحتاج اتصالاً بالإنترنت، حاول بعد لحظات'),
                  ),
                ],
                const Gap(12),
                AppField(
                  label: 'الوظيفة',
                  icon: 'brief',
                  value: me.job,
                  lock: true,
                  onTap: () {},
                ),
                const Gap(16),
                OBtn(
                  'تغيير كلمة المرور',
                  icon: 'lock',
                  onTap: () => push(context, const ChangePasswordScreen()),
                ),
                const Gap(10),
                OBtn(
                  'أجهزتي',
                  key: const Key('profile-devices'),
                  icon: 'mobile',
                  onTap: () => s.devicesReady ? push(context, DevicesScreen(memberId: me.id)) : toast(context, 'يحتاج اتصالاً بالإنترنت، حاول بعد لحظات'),
                ),
                if (s.isOwner && s.repo.isRemote) ...[
                  const Gap(10),
                  OBtn(
                    'كود الطوارئ',
                    key: const Key('profile-emergency'),
                    icon: 'shield',
                    onTap: () => s.mailCodesReady ? push(context, const EmergencyCodeScreen()) : toast(context, 'يحتاج اتصالاً بالإنترنت، حاول بعد لحظات'),
                  ),
                ],
                if (err != null) ...[
                  const Gap(10),
                  Text(err!, style: txt(FS.meta, p.red, w: FontWeight.w600)),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(busy ? 'جارٍ الحفظ…' : 'حفظ', icon: 'check', onTap: _save),
            ],
          ),
        ],
      ),
    );
  }
}
