import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/auth/auth_scope.dart';
import '../../data/referral_store.dart';
import '../../theme/app_theme.dart';
import '../../util/format.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key, this.pointsOnly = false});
  final bool pointsOnly;
  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  Future<({String code, List<DateTime?> earnings})?>? _data;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data ??= _load();
  }

  Future<({String code, List<DateTime?> earnings})?> _load() async {
    final session = await AuthScope.of(context).current();
    if (session == null) return null;
    final store = ReferralStore();
    return (
      code: await store.codeFor(session.email),
      earnings: await store.earningsFor(session.email)
    );
  }

  Future<void> _copy(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    const pad = EdgeInsets.fromLTRB(16, 0, 16, 8);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder(
                future: _data,
                builder: (context, snap) {
                  final d = snap.data;
                  return ListView(children: [
                    ScreenHeader(
                        title: widget.pointsOnly ? 'نقاطي' : 'ادعُ صاحبك',
                        subtitle: 'تجربة الدعوات على الجهاز ده'),
                    if (snap.hasError ||
                        (snap.connectionState == ConnectionState.done &&
                            d == null))
                      Padding(
                          padding: pad,
                          child: SurfaceCard(
                              child: Text(
                                  'مقدرناش نجيب الكود للحساب ده دلوقتي.',
                                  style: AppText.body(t))))
                    else if (d == null)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      if (!widget.pointsOnly) ...<Widget>[
                        const SectionHeader(title: 'كود دعوتك'),
                        Padding(
                            padding: pad,
                            child: SurfaceCard(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: SelectableText(d.code,
                                          style: AppText.h1(t, size: 25))),
                                  const SizedBox(height: 6),
                                  Text(
                                      'صاحبك يكتب الكود مرة واحدة وقت أول تسجيل، أو يفتح لينك الدعوة لو التطبيق متثبّت.',
                                      style: AppText.body(t)),
                                  const SizedBox(height: 10),
                                  AppButton(
                                      label: 'انسخ الكود',
                                      onPressed: () =>
                                          _copy(d.code, 'الكود اتنسخ.')),
                                  const SizedBox(height: 6),
                                  AppButton(
                                      label: 'انسخ لينك الدعوة',
                                      tone: AppButtonTone.outline,
                                      onPressed: () => _copy(
                                          ReferralStore.link(d.code).toString(),
                                          'اللينك اتنسخ.')),
                                ]))),
                      ],
                      const SectionHeader(title: 'نقاط فورما رادار التجريبية'),
                      Padding(
                          padding: pad,
                          child: SurfaceCard(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('${d.earnings.length}',
                                    style: AppText.h1(t, size: 25)),
                                const SizedBox(height: 5),
                                Text(
                                    'نقطة لكل تسجيل جديد بكودك على الجهاز ده. الرصيد منفصل عن نقاط الجيم، ومش متاح تبدّله بحصص في النسخة دي.',
                                    style: AppText.body(t)),
                              ]))),
                      const SectionHeader(title: 'مصدر النقاط'),
                      if (d.earnings.isEmpty)
                        const Padding(
                            padding: pad,
                            child: SurfaceCard(
                                child: Text('مفيش نقاط دعوة لسه.'))),
                      for (final date in d.earnings)
                        Padding(
                            padding: pad,
                            child: SurfaceCard(
                                child: Text(date == null
                                    ? 'نقطة · تسجيل جديد بكود الدعوة'
                                    : 'نقطة · تسجيل جديد بكود الدعوة · ${fullDate(date)}'))),
                      Padding(
                          padding: pad,
                          child: AppButton(
                              label: 'استبدال النقاط',
                              tone: AppButtonTone.outline,
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const _RedeemPreview())))),
                    ]
                  ]);
                })));
  }
}

class _RedeemPreview extends StatelessWidget {
  const _RedeemPreview();
  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: ListView(children: [
          const ScreenHeader(
              title: 'استبدال النقاط', subtitle: 'عروض الجيمات المشاركة بس'),
          Padding(
              padding: const EdgeInsets.all(16),
              child: SurfaceCard(
                  child: Text(
                      'مفيش عروض استبدال مفعّلة. الجيم المشارك هو اللي بيحدّد الحصة وسعرها بالنقاط. الرصيد هنا تجريبي ومش قابل للاستبدال.',
                      style: AppText.body(t)))),
        ])));
  }
}
