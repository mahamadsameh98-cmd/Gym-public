import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/auth/auth_service.dart';
import '../../data/location/city_lookup.dart';
import '../../data/location/device_location.dart';
import '../../data/onboarding_store.dart';
import '../../models/admin_dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../util/format.dart';
import '../../widgets/surface_card.dart';
import '../dashboards/provider_application_screen.dart';

/// The questions a new account answers before it reaches the app.
///
/// One screen per step, in the order he set: who he is, then where he is, then
/// what he cares about. Every step except the first can be skipped, and a skip
/// stores nothing rather than a guess.
///
/// The role screen does not promise a dashboard. The app has one member app and
/// four provider kinds, and provider status comes from an application the owner
/// approves, so choosing «بشتغل في المجال» opens that application. Until it is
/// approved the account is a member, which is what the screen says.
Future<void> runOnboarding(
  BuildContext context, {
  required ApiClient api,
  required AuthService auth,
  DeviceLocation? location,
  CityLookup? lookup,
  OnboardingStore? store,
}) async {
  final OnboardingStore prefs = store ?? OnboardingStore();
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => OnboardingRoleScreen(
        api: api,
        auth: auth,
        store: prefs,
        location: location ?? GeolocatorDeviceLocation(),
        lookup: lookup ?? const CityLookup(),
      ),
    ),
  );
}

/// The frame every step shares: progress, a title, a line under it, a skip in
/// the header, and one action at the bottom.
class _Step extends StatelessWidget {
  const _Step({
    required this.index,
    required this.total,
    required this.title,
    required this.subtitle,
    required this.child,
    required this.action,
    this.onSkip,
  });

  final int index;
  final int total;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget action;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < total; i++)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: Container(
                        width: i == index ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i <= index ? t.action : t.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (onSkip != null)
                    TextButton(
                      key: const Key('onboarding-skip'),
                      onPressed: onSkip,
                      child: Text('تخطّي',
                          style: AppText.label(t, size: 13)
                              .copyWith(color: t.textMuted)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
                children: <Widget>[
                  Text(title, style: AppText.h1(t, size: 26)),
                  const SizedBox(height: 8),
                  Text(subtitle,
                      style: AppText.body(t, size: 14.5)
                          .copyWith(color: t.textMuted, height: 1.5)),
                  const SizedBox(height: AppSpace.lg),
                  child,
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
              child: action,
            ),
          ],
        ),
      ),
    );
  }
}

/// Step 1: who he is.
class OnboardingRoleScreen extends StatefulWidget {
  const OnboardingRoleScreen({
    super.key,
    required this.api,
    required this.auth,
    required this.store,
    required this.location,
    required this.lookup,
  });

  final ApiClient api;
  final AuthService auth;
  final OnboardingStore store;
  final DeviceLocation location;
  final CityLookup lookup;

  @override
  State<OnboardingRoleScreen> createState() => _OnboardingRoleScreenState();
}

class _OnboardingRoleScreenState extends State<OnboardingRoleScreen> {
  /// Null until he says; «بشتغل» opens the four kinds underneath it.
  bool _working = false;

  Future<void> _asMember() async {
    await widget.store.saveRole(null);
    if (!mounted) {
      return;
    }
    await _toCity();
  }

  Future<void> _asProvider(ProviderKind kind) async {
    // The kind is recorded as his answer, and the application is what makes it
    // real. The account stays a member until the owner approves.
    await widget.store.saveRole(kind);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => ProviderApplicationScreen(api: widget.api),
      ),
    );
    if (!mounted) {
      return;
    }
    await _toCity();
  }

  Future<void> _toCity() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => OnboardingUsernameScreen(
          store: widget.store,
          location: widget.location,
          lookup: widget.lookup,
          auth: widget.auth,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return _Step(
      index: 0,
      total: 6,
      title: 'انت مين؟',
      subtitle: 'اختار مرة واحدة. تقدر تغيّرها بعدين من حسابك، ومفيش حاجة هنا '
          'بتفتح صلاحية لوحدها.',
      // No skip here: who he is is the one answer the app needs, and the two
      // paths are the two buttons themselves.
      action: AppButton(
        key: const Key('role-member'),
        label: 'بلعب رياضة',
        onPressed: _asMember,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Choice(
            key: const Key('role-provider-card'),
            icon: Icons.badge_outlined,
            title: 'بشتغل في المجال',
            subtitle: 'جيم، تدريب، تغذية، أو مكملات.',
            selected: _working,
            onTap: () => setState(() => _working = !_working),
          ),
          if (_working) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            Text('انت مين في المجال؟',
                style: AppText.label(t, size: 13)
                    .copyWith(color: t.textMuted)),
            const SizedBox(height: AppSpace.sm),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              childAspectRatio: 1.55,
              crossAxisSpacing: AppSpace.sm,
              mainAxisSpacing: AppSpace.sm,
              children: <Widget>[
                for (final ProviderKind kind in ProviderKind.values)
                  _KindTile(
                    key: Key('role-kind-${kind.name}'),
                    kind: kind,
                    onTap: () => _asProvider(kind),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'اختيارك بيفتح طلب انضمام. لحد ما الإدارة توافق، الحساب بيفضل '
              'حساب لاعب عادي.',
              style: AppText.caption(t, size: 13).copyWith(color: t.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Step 2: the name other members will see.
///
/// The account already has an email; this is the name on it, so it is not a
/// second identity. It is the one step with no skip after the first: every
/// screen that shows him to somebody else needs something to call him.
class OnboardingUsernameScreen extends StatefulWidget {
  const OnboardingUsernameScreen({
    super.key,
    required this.store,
    required this.location,
    required this.lookup,
    required this.auth,
  });

  final OnboardingStore store;
  final AuthService auth;
  final DeviceLocation location;
  final CityLookup lookup;

  @override
  State<OnboardingUsernameScreen> createState() =>
      _OnboardingUsernameScreenState();
}

class _OnboardingUsernameScreenState extends State<OnboardingUsernameScreen> {
  final TextEditingController _name = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// What is allowed in a name: Arabic or Latin letters, digits and the two
  /// separators people actually use. No spaces, so it stays one word in a list.
  static final RegExp _allowed = RegExp(r'^[\p{L}0-9_.]+$', unicode: true);

  String? _check(String raw) {
    final String name = raw.trim();
    if (name.length < 3) {
      return 'الاسم لازم 3 حروف على الأقل.';
    }
    if (name.length > 20) {
      return 'الاسم أطول من 20 حرف.';
    }
    if (!_allowed.hasMatch(name)) {
      return 'حروف وأرقام و«_» و«.» بس، من غير مسافات.';
    }
    return null;
  }

  Future<void> _save() async {
    final String? problem = _check(_name.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    await widget.store.saveUsername(_name.text);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => OnboardingBirthdateScreen(
          store: widget.store,
          location: widget.location,
          lookup: widget.lookup,
          auth: widget.auth,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return _Step(
      index: 1,
      total: 6,
      title: 'نناديك إيه؟',
      subtitle: 'ده الاسم اللي هيشوفوه معاك. تقدر تغيّره بعدين من حسابك.',
      action: AppButton(
        key: const Key('username-save'),
        label: 'تمام',
        onPressed: _name.text.trim().isEmpty ? null : _save,
      ),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppTextField(
              key: const Key('username-field'),
              controller: _name,
              label: 'اسم المستخدم',
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('username-error'),
                style: AppText.caption(t, size: 13).copyWith(color: t.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Step 3: the birthday, which the calorie maths needs and nothing else does.
///
/// It can be skipped: an account without a birthday still works, and the goal
/// screen asks for the age it needs when it needs it. Picking a date is three
/// dropdowns rather than the system picker, because the system one opens in
/// English on a phone set to English even when the app is Arabic.
class OnboardingBirthdateScreen extends StatefulWidget {
  const OnboardingBirthdateScreen({
    super.key,
    required this.store,
    required this.location,
    required this.lookup,
    required this.auth,
  });

  final OnboardingStore store;
  final AuthService auth;
  final DeviceLocation location;
  final CityLookup lookup;

  @override
  State<OnboardingBirthdateScreen> createState() =>
      _OnboardingBirthdateScreenState();
}

class _OnboardingBirthdateScreenState extends State<OnboardingBirthdateScreen> {
  static const List<String> _months = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  int? _day;
  int? _month;
  int? _year;

  DateTime? get _date {
    if (_day == null || _month == null || _year == null) {
      return null;
    }
    return DateTime(_year!, _month!, _day!);
  }

  int get _age {
    final DateTime? d = _date;
    if (d == null) {
      return 0;
    }
    final DateTime now = DateTime.now();
    int years = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) {
      years -= 1;
    }
    return years;
  }

  int get _daysInMonth =>
      (_month == null || _year == null) ? 31 : DateTime(_year!, _month! + 1, 0).day;

  Future<void> _save({bool skip = false}) async {
    await widget.store.saveBirthdate(skip ? null : _date);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => OnboardingCityScreen(
          store: widget.store,
          location: widget.location,
          lookup: widget.lookup,
          auth: widget.auth,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final DateTime now = DateTime.now();
    final int oldest = now.year - 80;
    final int youngest = now.year - 13;
    final int dayCount = _daysInMonth;
    final bool complete = _date != null && _age >= 13 && _age <= 80;

    return _Step(
      index: 2,
      total: 6,
      title: 'ميلادك امتى؟',
      subtitle: 'بنستخدمه في حساب السعرات وبس. تقدر تعدّي السؤال وتكتب سنك '
          'بعدين في شاشة هدفك.',
      onSkip: () => _save(skip: true),
      action: AppButton(
        key: const Key('birthdate-save'),
        label: 'تمام',
        onPressed: complete ? () => _save() : null,
      ),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: _pick<int>(
                    t,
                    key: const Key('birth-day'),
                    label: 'اليوم',
                    value: _day,
                    items: <int>[for (int d = 1; d <= dayCount; d++) d],
                    text: (int d) => arabicDigits(d),
                    onPick: (int d) => setState(() {
                      _day = d;
                      if (_day! > dayCount) {
                        _day = dayCount;
                      }
                    }),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  flex: 3,
                  child: _pick<int>(
                    t,
                    key: const Key('birth-month'),
                    label: 'الشهر',
                    value: _month,
                    items: <int>[for (int m = 1; m <= 12; m++) m],
                    text: (int m) => _months[m - 1],
                    onPick: (int m) => setState(() {
                      _month = m;
                      final int d = _daysInMonth;
                      if (_day != null && _day! > d) {
                        _day = d;
                      }
                    }),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  flex: 2,
                  child: _pick<int>(
                    t,
                    key: const Key('birth-year'),
                    label: 'السنة',
                    value: _year,
                    items: <int>[for (int y = youngest; y >= oldest; y--) y],
                    text: (int y) => arabicDigits(y),
                    onPick: (int y) => setState(() {
                      _year = y;
                      final int d = _daysInMonth;
                      if (_day != null && _day! > d) {
                        _day = d;
                      }
                    }),
                  ),
                ),
              ],
            ),
            if (complete) ...<Widget>[
              const SizedBox(height: AppSpace.sm),
              Text(
                'عندك ${arabicDigits(_age)} سنة.',
                key: const Key('birth-age'),
                style: AppText.caption(t, size: 13).copyWith(color: t.action),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pick<T>(
    AppTokens t, {
    required Key key,
    required String label,
    required T? value,
    required List<T> items,
    required String Function(T) text,
    required void Function(T) onPick,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.caption(t, size: 12)),
        const SizedBox(height: 4),
        DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            key: key,
            isExpanded: true,
            value: value,
            hint: Text('—', style: AppText.body(t, size: 14)),
            dropdownColor: t.card,
            icon: Icon(Icons.keyboard_arrow_down, color: t.textMuted),
            style: AppText.body(t, size: 14),
            items: <DropdownMenuItem<T>>[
              for (final T v in items)
                DropdownMenuItem<T>(value: v, child: Text(text(v))),
            ],
            onChanged: (T? v) {
              if (v != null) {
                onPick(v);
              }
            },
          ),
        ),
      ],
    );
  }
}

/// Step 4: the city, taken from the phone and confirmed by him.
class OnboardingCityScreen extends StatefulWidget {
  const OnboardingCityScreen({
    super.key,
    required this.store,
    required this.location,
    required this.lookup,
    required this.auth,
  });

  final OnboardingStore store;
  final AuthService auth;
  final DeviceLocation location;
  final CityLookup lookup;

  @override
  State<OnboardingCityScreen> createState() => _OnboardingCityScreenState();
}

class _OnboardingCityScreenState extends State<OnboardingCityScreen> {
  final TextEditingController _city = TextEditingController();
  bool _busy = false;
  String? _note;

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    final ({double lat, double lng})? fix = await widget.location.currentFix();
    if (!mounted) {
      return;
    }
    if (fix == null) {
      setState(() {
        _busy = false;
        _note = switch (widget.location.lastProblem) {
          LocationProblem.serviceOff => 'اللوكيشن مقفول في الموبايل. افتحه وجرّب تاني.',
          LocationProblem.refused => 'مش هينفع نعرف مكانك من غير إذن اللوكيشن.',
          LocationProblem.refusedForever =>
            'الإذن مرفوض من إعدادات التطبيق. تقدر تفتحه من الإعدادات.',
          LocationProblem.noFix => 'مفيش قراءة وصلت. جرّب تاني في مكان مفتوح.',
          null => 'مش عرفنا نجيب مكانك. جرّب تاني.',
        };
      });
      return;
    }
    final String? city = await widget.lookup.cityAt(
      fix.lat,
      fix.lng,
      userAgent: 'FormaRadar/1.0 (city lookup)',
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (city != null && city.isNotEmpty) {
        _city.text = city;
        _note = 'دي أقرب مدينة لمكانك. صحّحها لو مش صح.';
      } else {
        _note = 'عرفنا مكانك بس مش عرفنا اسم المدينة. اكتبها انت.';
      }
    });
  }

  Future<void> _save() async {
    await widget.store.saveCity(_city.text);
    if (mounted) {
      await _next();
    }
  }

  Future<void> _next() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => OnboardingInterestsScreen(
          store: widget.store,
          auth: widget.auth,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return _Step(
      index: 3,
      total: 6,
      title: 'انت فين؟',
      subtitle: 'بنطلب اللوكيشن مرة واحدة، بنجيب اسم المدينة منه، وانت اللي '
          'بتأكدها. مش مطلوب منك تكتبها.',
      onSkip: _next,
      action: AppButton(
        key: const Key('city-save'),
        label: 'تمام',
        onPressed: _city.text.trim().isEmpty ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppTextField(
                  key: const Key('city-field'),
                  controller: _city,
                  label: 'المدينة',
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppSpace.sm),
                AppButton(
                  key: const Key('city-locate'),
                  label: 'حدّد مكاني',
                  tone: AppButtonTone.outline,
                  busy: _busy,
                  onPressed: _busy ? null : _locate,
                ),
                if (_note != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(_note!,
                      key: const Key('city-note'),
                      style: AppText.caption(t, size: 13)
                          .copyWith(color: t.textMuted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Step 3: what he cares about, which is what Explore orders around.
class OnboardingInterestsScreen extends StatefulWidget {
  const OnboardingInterestsScreen({
    super.key,
    required this.store,
    required this.auth,
  });

  final OnboardingStore store;
  final AuthService auth;

  @override
  State<OnboardingInterestsScreen> createState() =>
      _OnboardingInterestsScreenState();
}

class _OnboardingInterestsScreenState extends State<OnboardingInterestsScreen> {
  final Set<ProviderKind> _picked = <ProviderKind>{};

  Future<void> _done({bool save = true}) async {
    if (save) {
      await widget.store.saveInterests(_picked.toList());
    }
    if (!mounted) {
      return;
    }
    // The last question: a code from whoever invited him. It lives here now,
    // not on the sign-up form, because the form is four fields and a checkbox
    // before he has seen the app.
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => OnboardingReferralScreen(
          auth: widget.auth,
          store: widget.store,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return _Step(
      index: 4,
      total: 6,
      title: 'بتحب إيه؟',
      subtitle: 'اختار نوع واحد على الأقل، ونرتّب لك اللي بتشوفه على أساسه.',
      onSkip: () => _done(save: false),
      action: AppButton(
        key: const Key('interests-done'),
        label: 'يلا بينا',
        onPressed: _picked.isEmpty ? null : () => _done(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.35,
            crossAxisSpacing: AppSpace.sm,
            mainAxisSpacing: AppSpace.sm,
            children: <Widget>[
              for (final ProviderKind kind in ProviderKind.values)
                _InterestTile(
                  key: Key('interest-${kind.name}'),
                  kind: kind,
                  selected: _picked.contains(kind),
                  onTap: () => setState(() {
                    if (!_picked.remove(kind)) {
                      _picked.add(kind);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            _picked.isEmpty
                ? 'مفيش حاجة متحددة.'
                : '${_picked.length} متحدد.',
            key: const Key('interests-count'),
            style: AppText.caption(t, size: 13).copyWith(color: t.textMuted),
          ),
        ],
      ),
    );
  }
}

/// A big card with one icon, a title and a line under it.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      highlighted: selected,
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Icon(selected ? Icons.badge : icon, size: 26, color: t.action),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppText.label(t, size: 15)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: AppText.caption(t, size: 13)
                        .copyWith(color: t.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The four kinds of provider, in the app's own words, with Material icons.
///
/// Material Symbols is the set: outlined when a tile is not chosen, filled when
/// it is. No icon font was added for this.
IconData providerIcon(ProviderKind kind, {required bool filled}) => switch (kind) {
      ProviderKind.gym =>
        filled ? Icons.fitness_center : Icons.fitness_center_outlined,
      ProviderKind.coach => filled ? Icons.sports : Icons.sports_outlined,
      ProviderKind.nutritionist =>
        filled ? Icons.restaurant : Icons.restaurant_outlined,
      ProviderKind.supplements =>
        filled ? Icons.shopping_bag : Icons.shopping_bag_outlined,
    };

String providerKindAr(ProviderKind kind) => switch (kind) {
      ProviderKind.gym => 'جيم',
      ProviderKind.coach => 'مدرب',
      ProviderKind.nutritionist => 'أخصائي تغذية',
      ProviderKind.supplements => 'مكملات',
    };

class _KindTile extends StatelessWidget {
  const _KindTile({super.key, required this.kind, required this.onTap});

  final ProviderKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(providerIcon(kind, filled: false), size: 24, color: t.action),
          const SizedBox(height: 6),
          Text(providerKindAr(kind), style: AppText.label(t, size: 13)),
        ],
      ),
    );
  }
}

class _InterestTile extends StatelessWidget {
  const _InterestTile({
    super.key,
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final ProviderKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      highlighted: selected,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            providerIcon(kind, filled: selected),
            size: 28,
            color: selected ? t.action : t.textMuted,
          ),
          const SizedBox(height: 8),
          Text(providerKindAr(kind),
              style: AppText.label(t, size: 13.5).copyWith(
                  color: selected ? t.text : t.textMuted)),
        ],
      ),
    );
  }
}

/// Step 6: the code from whoever invited him.
///
/// It used to sit on the sign-up form, before he had seen anything. Here it is
/// the last question, it can be skipped, and a code that is not accepted says
/// why without stopping him from finishing.
class OnboardingReferralScreen extends StatefulWidget {
  const OnboardingReferralScreen({
    super.key,
    required this.auth,
    required this.store,
  });

  final AuthService auth;
  final OnboardingStore store;

  @override
  State<OnboardingReferralScreen> createState() =>
      _OnboardingReferralScreenState();
}

class _OnboardingReferralScreenState extends State<OnboardingReferralScreen> {
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _note;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _finish({bool save = true}) async {
    if (save && _code.text.trim().isNotEmpty) {
      setState(() {
        _busy = true;
        _note = null;
      });
      try {
        await widget.auth.applyReferralCode(_code.text);
      } on AuthFailure catch (e) {
        if (mounted) {
          setState(() {
            _busy = false;
            _note = e.message;
          });
        }
        return;
      }
    }
    await widget.store.finish();
    if (mounted) {
      Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return _Step(
      index: 5,
      total: 6,
      title: 'حد دعاك؟',
      subtitle: 'لو حد بعتلك كود، اكتبه هنا وخد النقط. مش لازم — تقدر تعدّي.',
      onSkip: _busy ? null : () => _finish(save: false),
      action: AppButton(
        key: const Key('referral-done'),
        label: _busy ? 'بيتأكد...' : 'يلا بينا',
        busy: _busy,
        onPressed: _busy ? null : () => _finish(),
      ),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppTextField(
              key: const Key('referral-field'),
              controller: _code,
              label: 'كود الدعوة (اختياري)',
              hint: 'GR-XXXXXXXX',
              onChanged: (_) => setState(() => _note = null),
            ),
            if (_note != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _note!,
                key: const Key('referral-note'),
                style: AppText.caption(t, size: 13).copyWith(color: t.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
