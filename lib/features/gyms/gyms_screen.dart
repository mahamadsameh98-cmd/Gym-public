import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/demo_flags.dart';
import '../../data/catalogue/gym_admin_repository.dart';
import '../../data/catalogue/member_catalogue.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/gym_tile.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import '../gym_profile/gym_profile_screen.dart';

/// Every gym on the platform, nearest first, with a search box.
///
/// This is its own screen because three things need the same list: the member
/// choosing a gym after sign up, the discovery home when he taps "الكل", and
/// the gym switch in his profile. One list, one query, one card.
class GymsScreen extends StatefulWidget {
  const GymsScreen({
    super.key,
    required this.api,
    this.pickMode = false,
    this.catalogue,
  });

  final ApiClient api;

  /// Where the rows come from: the database and the demo list merged, by
  /// default. Injected by tests and previews that want a fixed list.
  final MemberCatalogue? catalogue;

  /// In pick mode the row says "اختار الجيم ده" and the screen reports the
  /// choice back, instead of opening the gym's profile.
  final bool pickMode;

  @override
  State<GymsScreen> createState() => _GymsScreenState();
}

class _GymsScreenState extends State<GymsScreen> {
  final TextEditingController _search = TextEditingController();
  late final MemberCatalogue _catalogue =
      widget.catalogue ?? MemberCatalogue(api: widget.api);
  late Future<List<Gym>> _gyms = _catalogue.gyms();

  @override
  void initState() {
    super.initState();
    _search.addListener(_run);
  }

  @override
  void dispose() {
    _search.removeListener(_run);
    _search.dispose();
    super.dispose();
  }

  void _run() {
    setState(() {
      _gyms =
          _catalogue.gyms(query: GymQuery(search: _search.text.trim()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Gym>>(
          future: _gyms,
          builder: (BuildContext context, AsyncSnapshot<List<Gym>> snap) {
            final List<Gym>? all = snap.data;
            if (all == null) {
              // A failed fetch and a slow one both leave the list null, so the
              // screen says which one it is instead of spinning for ever.
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _gyms = widget.api.gyms(
                      query: GymQuery(search: _search.text.trim()));
                }),
              );
            }
            final List<Gym> gyms = List<Gym>.of(all)
              ..sort((Gym a, Gym b) => a.distanceKm.compareTo(b.distanceKm));
            // The ranking is computed here, from the list the member is
            // looking at: one gym can hold it, and it is the top rated one.
            final Gym? top = gyms.isEmpty
                ? null
                : gyms.reduce((Gym a, Gym b) => a.rating >= b.rating ? a : b);
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: widget.pickMode ? 'اختار جيمك' : 'الجيمات',
                  subtitle: 'الأقرب ليك الأول',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: AppTextField(
                    controller: _search,
                    label: 'دوّر على جيم',
                    hint: 'اسم الجيم أو المنطقة',
                  ),
                ),
                if (gyms.isEmpty && _search.text.trim().isEmpty)
                  _emptyPlatform(t)
                else if (gyms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Text(
                      'مفيش جيم بالاسم ده. جرّب اسم تاني.',
                      style: AppText.meta(t, size: 13),
                    ),
                  )
                else
                  for (final Gym g in gyms)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      child: _card(t, g, topId: top?.id),
                    ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  /// The list with nothing in it, and the way to put something in it.
  ///
  /// An empty screen that only says "nothing here" leaves him with no next
  /// step and no way to tell a working platform from a broken one. This says
  /// what is true — no gym has been added yet — and carries the button that
  /// adds the first one.
  Widget _emptyPlatform(AppTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('لسه مفيش جيم على المنصة',
                key: const Key('gyms-empty-title'),
                style: AppText.label(t, size: 15)),
            const SizedBox(height: 6),
            Text(
              'أول جيم يتحط هنا بيظهر على طول في القايمة، وعلى أي تليفون تاني '
              'مفتوح بحسابك.',
              style: AppText.caption(t, size: 13).copyWith(color: t.textMuted),
            ),
            const SizedBox(height: AppSpace.md),
            AppButton(
              key: const Key('gyms-add-first'),
              label: 'أضف جيم',
              onPressed: () => _addGym(t),
            ),
          ],
        ),
      ),
    );
  }

  /// The smallest way to put a real gym on the platform: a name, and where it
  /// is. Everything else the page can show is written later from the gym's own
  /// screen.
  Future<void> _addGym(AppTokens t) async {
    final TextEditingController name = TextEditingController();
    final TextEditingController area = TextEditingController();
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('جيم جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppTextField(
              controller: name,
              label: 'اسم الجيم',
              hint: 'مثال: جيم النخبة',
            ),
            const SizedBox(height: AppSpace.sm),
            AppTextField(
              controller: area,
              label: 'المنطقة',
              hint: 'مثال: المعادي',
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            key: const Key('gyms-add-save'),
            onPressed: () async {
              try {
                await GymAdminRepository().createGym(
                  name: name.text,
                  area: area.text,
                );
                if (ctx.mounted) {
                  Navigator.of(ctx).pop(true);
                }
              } on Object {
                if (ctx.mounted) {
                  Navigator.of(ctx).pop(false);
                }
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    name.dispose();
    area.dispose();
    if (!mounted) {
      return;
    }
    if (saved == true) {
      setState(() => _gyms = _catalogue.gyms());
    } else if (saved == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الجيم مااتحفظش. جرّب تاني.')),
      );
    }
  }

  Widget _card(AppTokens t, Gym g, {required String? topId}) {
    return SurfaceCard(
      onTap: () {
        if (widget.pickMode) {
          Navigator.of(context).pop(g);
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) =>
                GymProfileScreen(api: widget.api, gymId: g.id),
          ),
        );
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GymTile(name: g.name),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The name and its tags wrap rather than pushing the name off
                // the card: on a narrow phone a long Arabic name plus two
                // tags does not fit on one line, and the overflow was the
                // whole row, not the tags.
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: <Widget>[
                    Text(g.name, style: AppText.label(t, size: 15)),
                    // A seeded row says it is seeded. Nobody should mistake
                    // the app's own demo list for gyms that exist.
                    if (g.origin == GymOrigin.demo)
                      const Tag(
                        label: 'تجريبي',
                        tone: TagTone.neutral,
                        key: Key('gym-demo-tag'),
                      ),
                    if (gymBadgeLabel(g, topRated: g.id == topId) != null)
                      Tag(
                        label: gymBadgeLabel(g, topRated: g.id == topId)!,
                        tone: TagTone.neutral,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(g.specialties, style: AppText.meta(t, size: 13)),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.xs,
                  children: <Widget>[
                    Text.rich(
                      TextSpan(children: <InlineSpan>[
                        WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: GymIcon(GymIcons.star,
                                size: 13, color: t.accent)),
                        TextSpan(
                            text:
                                ' ${g.rating.toStringAsFixed(1)} (${g.reviews})'),
                      ]),
                      style: AppText.caption(t, size: 13),
                    ),
                    Text.rich(
                      TextSpan(children: <InlineSpan>[
                        WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: GymIcon(GymIcons.pin,
                                size: 13, color: t.textMuted)),
                        TextSpan(
                            text: ' ${g.distanceKm.toStringAsFixed(1)} كم'),
                      ]),
                      style: AppText.caption(t, size: 13),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text('${egp(g.monthPrice)} في الشهر',
                    style: AppText.label(t, size: 12.5)),
                if (widget.pickMode) ...<Widget>[
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    'اختار الجيم ده',
                    style: AppText.caption(t, size: 13).copyWith(
                      color: t.action,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
