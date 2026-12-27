import 'package:flutter/material.dart';

import '../../data/gym_ad_store.dart';
import '../../models/ad.dart';
import '../../models/gym_ad.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The ads a gym runs on its own page.
///
/// Its own record, its own store, its own composer: the platform's sponsored
/// slot is the owner's and a gym never writes one, which is why this is a
/// separate screen and not the admin's composer with a gym filled in.
class GymAdsTab extends StatefulWidget {
  const GymAdsTab({
    super.key,
    required this.gymId,
    required this.enabled,
    this.store,
    this.surfaceNoun = 'جيمك',
  });

  final String gymId;

  /// The owner's switch for this gym's offers and ads.
  final bool enabled;

  final GymAdStore? store;

  /// What the provider's page is called in the copy. A gym says «جيمك»; a
  /// supplements provider, which has no gym page, says «صفحتك».
  final String surfaceNoun;

  @override
  State<GymAdsTab> createState() => _GymAdsTabState();
}

class _GymAdsTabState extends State<GymAdsTab> {
  late final GymAdStore _store = widget.store ?? GymAdStore();

  /// The list the screen draws. Held rather than rebuilt from a future on
  /// every change: a save has to show up on the screen the gym is looking at.
  List<GymAd>? _ads;
  String? _note;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<GymAd> list = await _store.read(widget.gymId);
    if (mounted) {
      setState(() => _ads = list);
    }
  }

  Future<void> _reload() async {
    await _load();
  }

  Future<void> _compose([GymAd? existing]) async {
    if (!widget.enabled) {
      setState(() => _note = 'الإدارة لسه ما فتحتش خانة العروض والإعلانات للحساب ده.');
      return;
    }
    final GymAd? made = await Navigator.of(context).push<GymAd>(
      MaterialPageRoute<GymAd>(
        builder: (BuildContext _) =>
            GymAdComposerScreen(gymId: widget.gymId, existing: existing),
      ),
    );
    if (made == null) {
      return;
    }
    await _store.save(made);
    await _reload();
  }

  Future<void> _toggle(GymAd ad) async {
    await _store.save(ad.copyWith(running: !ad.running));
    await _reload();
  }

  Future<void> _remove(GymAd ad) async {
    await _store.remove(widget.gymId, ad.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<GymAd>? ads = _ads;
    // A Column, not a ListView: this tab is one block inside the dashboard's
    // own scrolling list, and a scroll view inside a scroll view has no
    // height to give and draws nothing.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppSpace.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text('إعلاناتك على صفحتك',
                          style: AppText.h2(t, size: 16)),
                    ),
                    Tag(
                      label: widget.enabled ? 'مفتوح' : 'مقفول',
                      tone: widget.enabled ? TagTone.action : TagTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'الإعلانات دي بتظهر على ${widget.surfaceNoun} بس. '
                  'مش بتظهر في كاروسيل الرئيسية، ومش بتتباع لحد تاني.',
                  style: AppText.caption(t, size: 13),
                ),
                const SizedBox(height: AppSpace.sm),
                AppButton(
                  key: const Key('gym-ad-add'),
                  label: 'أضف إعلان',
                  tone: AppButtonTone.outline,
                  onPressed: widget.enabled ? _compose : null,
                ),
                if (_note != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(_note!,
                      key: const Key('gym-ad-note'),
                      style:
                          AppText.caption(t, size: 13).copyWith(color: t.danger)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        if (ads != null && ads.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: SurfaceCard(
              child: Text(
                'لسه مفيش إعلانات. أول إعلان بتضيفه هو اللي اللاعبين هيشوفوه '
                'على صفحتك.',
                key: const Key('gym-ads-empty'),
                style: AppText.caption(t, size: 13),
              ),
            ),
          ),
        for (final GymAd ad in ads ?? const <GymAd>[])
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
            child: _AdRow(
              ad: ad,
              onEdit: () => _compose(ad),
              onToggle: () => _toggle(ad),
              onRemove: () => _remove(ad),
            ),
          ),
      ],
    );
  }
}

class _AdRow extends StatelessWidget {
  const _AdRow({
    required this.ad,
    required this.onEdit,
    required this.onToggle,
    required this.onRemove,
  });

  final GymAd ad;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(ad.headline,
                    style: AppText.label(t, size: 14)
                        .copyWith(fontWeight: FontWeight.w700)),
              ),
              Tag(
                label: ad.running ? 'شغال' : 'موقوف',
                tone: ad.running ? TagTone.action : TagTone.neutral,
              ),
            ],
          ),
          if (ad.body.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(ad.body, style: AppText.caption(t, size: 13)),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              Tag(
                label: ad.media == AdMedia.video ? 'فيديو' : 'صورة',
                tone: TagTone.neutral,
              ),
              Tag(
                label: ad.linkKind == GymAdLink.external
                    ? 'رابط بره التطبيق'
                    : 'صفحة جوه التطبيق',
                tone: TagTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          AppButton(
            key: Key('gym-ad-toggle-${ad.id}'),
            label: ad.running ? 'وقّفه' : 'شغّله',
            tone: AppButtonTone.ghost,
            arrow: false,
            height: 34,
            onPressed: onToggle,
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: AppButton(
                  key: Key('gym-ad-edit-${ad.id}'),
                  label: 'تعديل',
                  tone: AppButtonTone.ghost,
                  arrow: false,
                  height: 34,
                  onPressed: onEdit,
                ),
              ),
              Expanded(
                child: AppButton(
                  key: Key('gym-ad-remove-${ad.id}'),
                  label: 'امسح',
                  tone: AppButtonTone.ghost,
                  arrow: false,
                  height: 34,
                  onPressed: onRemove,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One small screen per ad, opening from the tab and returning to it.
class GymAdComposerScreen extends StatefulWidget {
  const GymAdComposerScreen({super.key, required this.gymId, this.existing});

  final String gymId;
  final GymAd? existing;

  @override
  State<GymAdComposerScreen> createState() => _GymAdComposerScreenState();
}

class _GymAdComposerScreenState extends State<GymAdComposerScreen> {
  late final TextEditingController _headline =
      TextEditingController(text: widget.existing?.headline ?? '');
  late final TextEditingController _body =
      TextEditingController(text: widget.existing?.body ?? '');
  late final TextEditingController _media =
      TextEditingController(text: widget.existing?.mediaUrl ?? '');
  late final TextEditingController _link =
      TextEditingController(text: widget.existing?.linkRef ?? '');
  late AdMedia _kind = widget.existing?.media ?? AdMedia.image;
  late GymAdLink _linkKind = widget.existing?.linkKind ?? GymAdLink.page;
  String? _problem;

  @override
  void dispose() {
    _headline.dispose();
    _body.dispose();
    _media.dispose();
    _link.dispose();
    super.dispose();
  }

  void _save() {
    final String headline = _headline.text.trim();
    final String link = _link.text.trim();
    if (headline.isEmpty) {
      setState(() => _problem = 'اكتب عنوان الإعلان.');
      return;
    }
    if (link.isEmpty) {
      setState(() => _problem = _linkKind == GymAdLink.external
          ? 'اكتب الرابط اللي الضغط عليه يفتحه.'
          : 'اكتب صفحة الحساب أو الخطة اللي الضغط عليه يفتحها.');
      return;
    }
    if (_linkKind == GymAdLink.external &&
        !(link.startsWith('http://') || link.startsWith('https://'))) {
      setState(() => _problem = 'الرابط بره التطبيق لازم يبدأ بـ https://');
      return;
    }
    Navigator.of(context).pop(
      GymAd(
        id: widget.existing?.id ??
            'gymad-${DateTime.now().microsecondsSinceEpoch}',
        gymId: widget.gymId,
        headline: headline,
        body: _body.text.trim(),
        media: _kind,
        mediaUrl: _media.text.trim(),
        linkKind: _linkKind,
        linkRef: link,
        running: widget.existing?.running ?? true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.xl),
          children: <Widget>[
            ScreenHeader(
                title: widget.existing == null ? 'إعلان جديد' : 'تعديل الإعلان'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppTextField(
                    key: const Key('gym-ad-headline'),
                    controller: _headline,
                    label: 'العنوان',
                    hint: 'أسبوع مجاني لأول 20 مشترك',
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('gym-ad-body'),
                    controller: _body,
                    label: 'سطر تحت العنوان (اختياري)',
                    hint: 'ابدأ النهاردة، من غير رسوم تسجيل.',
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text('الإعلان بيشتغل إيه؟', style: AppText.label(t, size: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppButton(
                          key: const Key('gym-ad-kind-image'),
                          label: 'صورة',
                          tone: _kind == AdMedia.image
                              ? AppButtonTone.primary
                              : AppButtonTone.outline,
                          arrow: false,
                          height: 38,
                          onPressed: () =>
                              setState(() => _kind = AdMedia.image),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: AppButton(
                          key: const Key('gym-ad-kind-video'),
                          label: 'فيديو',
                          tone: _kind == AdMedia.video
                              ? AppButtonTone.primary
                              : AppButtonTone.outline,
                          arrow: false,
                          height: 38,
                          onPressed: () =>
                              setState(() => _kind = AdMedia.video),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('gym-ad-media'),
                    controller: _media,
                    label: _kind == AdMedia.video
                        ? 'رابط الفيديو'
                        : 'رابط الصورة',
                    hint: 'https://…',
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text('الضغط على الإعلان يفتح إيه؟',
                      style: AppText.label(t, size: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppButton(
                          key: const Key('gym-ad-link-page'),
                          label: 'صفحة في التطبيق',
                          tone: _linkKind == GymAdLink.page
                              ? AppButtonTone.primary
                              : AppButtonTone.outline,
                          arrow: false,
                          height: 38,
                          onPressed: () =>
                              setState(() => _linkKind = GymAdLink.page),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: AppButton(
                          key: const Key('gym-ad-link-external'),
                          label: 'رابط بره',
                          tone: _linkKind == GymAdLink.external
                              ? AppButtonTone.primary
                              : AppButtonTone.outline,
                          arrow: false,
                          height: 38,
                          onPressed: () =>
                              setState(() => _linkKind = GymAdLink.external),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('gym-ad-link'),
                    controller: _link,
                    label: _linkKind == GymAdLink.external
                        ? 'الرابط'
                        : 'صفحة الجيم أو الخطة',
                    hint: _linkKind == GymAdLink.external
                        ? 'https://…'
                        : 'iron-house',
                    textDirection: _linkKind == GymAdLink.external
                        ? TextDirection.ltr
                        : null,
                  ),
                  if (_problem != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(_problem!,
                        key: const Key('gym-ad-problem'),
                        style: AppText.caption(t, size: 13)
                            .copyWith(color: t.danger)),
                  ],
                  const SizedBox(height: AppSpace.md),
                  AppButton(
                    key: const Key('gym-ad-save'),
                    label: 'احفظ الإعلان',
                    onPressed: _save,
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
