import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

import '../../models/wger_exercise.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The seven doors. A member picks the part of the body he is training, and
/// the sub-muscles are tags inside it, so the doors stay countable.
const List<(String, String)> _doors = <(String, String)>[
  ('chest', 'الصدر'),
  ('back', 'الظهر'),
  ('shoulders', 'الكتف'),
  ('arms', 'الدراع'),
  ('legs', 'الرجل'),
  ('abs', 'البطن'),
  ('cardio', 'الكارديو'),
];

const Map<String, String> _muscleLabels = <String, String>{
  'Core': 'البطن',
  'Rear Delts': 'دلتا خلفية',
  'Posterior Chain': 'سلسلة خلفية',
  'Upper Back': 'أعلى الظهر',
  'Lower Back': 'أسفل الظهر',
  'Hips': 'الحوض',
  'Adductors': 'العضلات الضامة',
  'Mobility': 'مرونة',
  'Back': 'الظهر',
  'Legs': 'الرجل',
  'Chest': 'الصدر',
  'Lats': 'جوانب الضهر',
  'Trapezius': 'الترابيس',
  'Shoulders': 'الكتف',
  'Biceps': 'البايسبس',
  'Triceps': 'الترايسبس',
  'Forearms': 'الساعد',
  'Abs': 'البطن',
  'Obliquus externus abdominis': 'الجانب',
  'Serratus anterior': 'تحت الإبط',
  'Quads': 'أمام الفخذ',
  'Hamstrings': 'خلف الفخذ',
  'Glutes': 'المؤخرة',
  'Calves': 'السمانة',
  'Soleus': 'السمانة العميقة',
  'Lower back': 'أسفل الضهر',
  'Brachialis': 'الدراع',
};

const Map<String, String> _equipmentLabels = <String, String>{
  'Bodyweight': 'وزن الجسم',
  'Box': 'صندوق',
  'Chair': 'كرسي',
  'Doorway': 'إطار باب',
  'Cardio': 'كارديو',
  'Plate': 'قرص',
  'Pull-up Bar': 'عقلة',
  'Stability Ball': 'كورة توازن',
  'Towel': 'فوطة',
  'Wall': 'حيطة',
  'none (bodyweight exercise)': 'وزن الجسم',
  'Barbell': 'بار',
  'Dumbbell': 'دمبل',
  'Cable': 'كيبل',
  'Cable machine': 'كيبل',
  'Machine': 'جهاز',
  'Kettlebell': 'كيتل بل',
  'Bench': 'بنش',
  'Gym mat': 'مشمع',
  'Swiss Ball': 'كورة سويسرية',
  'Pull-up bar': 'عقلة',
  'EZ-Bar': 'بار متعرج',
  'SZ-Bar': 'بار متعرج',
  'Resistance band': 'أستيك',
};

String _muscle(String raw) => _muscleLabels[raw] ?? raw;

String _equipment(List<String> raw) {
  if (raw.isEmpty) {
    return 'وزن الجسم';
  }
  return raw
      .map((String e) => _equipmentLabels[e] ?? e)
      .join(' · ');
}

class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key});
  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  late Future<List<WgerExercise>> _data = WgerExercise.load();

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: FutureBuilder<List<WgerExercise>>(
          future: _data,
          builder: (BuildContext context,
              AsyncSnapshot<List<WgerExercise>> snap) {
            final List<WgerExercise>? rows = snap.data;
            return ListView(
              children: <Widget>[
                const ScreenHeader(
                    title: 'مكتبة التمارين',
                    subtitle: 'اختار الجزء اللي بتتمرنه'),
                if (snap.hasError)
                  _box(SurfaceCard(
                      onTap: () =>
                          setState(() => _data = WgerExercise.load()),
                      child: Text('المكتبة مافتحتش. دوس وجرّب تاني.',
                          style: AppText.body(t))))
                else if (rows == null)
                  Center(child: CircularProgressIndicator(color: t.action))
                else ...<Widget>[
                  _box(Text(
                      countLabel(rows.length, 'تمارين', 'تمرين', 'تمرينين'),
                      style: AppText.meta(t))),
                  for (final (String key, String label) in _doors)
                    if (rows.any((WgerExercise e) => e.door == key))
                      _box(_door(
                        t,
                        label,
                        countLabel(
                            rows
                                .where((WgerExercise e) => e.door == key)
                                .length,
                            'تمارين',
                            'تمرين',
                            'تمرينين'),
                        () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => _LibraryDoor(
                                    title: label,
                                    rows: rows
                                        .where((WgerExercise e) =>
                                            e.door == key)
                                        .toList(growable: false)))),
                      )),
                  // No door to a licence page from the library itself: the
                  // credit that the licence asks for sits on every item, with
                  // its links. The page still exists behind the version line in
                  // «حسابي», where the app's own internals live.
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget _box(Widget child) =>
    Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: child);

Widget _door(AppTokens t, String title, String meta, VoidCallback open) =>
    SurfaceCard(
      onTap: open,
      child: Row(children: <Widget>[
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text(title, style: AppText.h2(t, size: 16)),
              const SizedBox(height: 3),
              Text(meta, style: AppText.meta(t)),
            ])),
        GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
      ]),
    );

/// One door: every exercise behind it, each with its picture, its sub-muscles
/// as tags, and the credit for the picture on the item itself.
class _LibraryDoor extends StatelessWidget {
  const _LibraryDoor({required this.title, required this.rows});
  final String title;
  final List<WgerExercise> rows;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          children: <Widget>[
            ScreenHeader(
                title: title,
                subtitle:
                    countLabel(rows.length, 'تمارين', 'تمرين', 'تمرينين')),
            for (final WgerExercise e in rows)
              _box(ExerciseTile(
                exercise: e,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => ExerciseDetailScreen(exercise: e))),
              )),
          ],
        ),
      ),
    );
  }
}

/// One exercise in a list: the picture whole (never cropped), the name as the
/// gym says it, the sub-muscles as tags, and the picture's credit underneath.
class ExerciseTile extends StatelessWidget {
  const ExerciseTile({super.key, required this.exercise, this.onTap});

  final WgerExercise exercise;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (exercise.image != null) ...<Widget>[
            ExerciseImage(
              path: exercise.image,
              width: 64,
              height: 64,
              keyPrefix: 'exercise-image-${exercise.id}',
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(exercise.name, style: AppText.h2(t, size: 15)),
                const SizedBox(height: 4),
                Text(_equipment(exercise.equipment),
                    style: AppText.meta(t, size: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    // A few of wger's records name no muscle at all. The item
                    // says so rather than looking like it has none to show.
                    if (exercise.primary.isEmpty)
                      const Tag(label: 'العضلة مش محددة'),
                    for (final String m in exercise.primary.take(3))
                      Tag(
                          key: Key('exercise-muscle-${exercise.id}-$m'),
                          label: _muscle(m),
                          tone: TagTone.action),
                    for (final String m in exercise.secondary.take(2))
                      Tag(label: _muscle(m)),
                  ],
                ),
                // Every record carries its credit, with or without a picture:
                // the licence covers the exercise data too, not only the image.
                const SizedBox(height: 6),
                Text(exercise.credit.line,
                    key: Key('exercise-credit-${exercise.id}'),
                    style: AppText.meta(t, size: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A bundled picture, drawn whole inside its box. BoxFit.contain is the point:
/// the licence says the picture is not modified, and a crop is a modification.
class ExerciseImage extends StatelessWidget {
  const ExerciseImage({
    super.key,
    required this.path,
    required this.width,
    this.height,
    this.keyPrefix = 'exercise-image',
    this.fullUrl,
  });

  final String? path;

  /// The picture at the size its author published it, fetched only where the
  /// screen can show it: the detail view. The bundled copy is what the list
  /// draws and what the detail falls back to, so the app still works with no
  /// connection.
  ///
  /// Nothing about the file changes on the way here. A larger source is the
  /// author's own picture; a crop or a recolour would be a modification, and
  /// the licence does not allow one.
  final String? fullUrl;

  final double width;

  /// Fixed when the caller wants a square thumbnail or a banner. Left out on
  /// the detail screen, where the frame takes the picture's own shape: a
  /// portrait drawing gets a portrait frame instead of two empty panels.
  final double? height;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final String? asset = path;
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.tint,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: t.border),
      ),
      child: asset == null
          // Nothing is drawn for an absent picture: no frame, no label, no
          // hole in the page.
          ? const SizedBox.shrink()
          : ClipRRect(
              borderRadius: AppRadius.smAll,
              child: _picture(asset),
            ),
    );
  }
  /// The bundled copy first, and the author's larger original over it once it
  /// arrives. A failed fetch leaves the bundled picture in place, so a detail
  /// screen never shows a hole where a picture belongs.
  Widget _picture(String asset) {
    final Widget bundled = Image.asset(
      asset,
      key: Key(keyPrefix),
      width: width,
      height: height,
      fit: height == null ? BoxFit.fitWidth : BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
          const SizedBox.shrink(),
    );
    final String? url = fullUrl;
    if (url == null || url.isEmpty) {
      return bundled;
    }
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        bundled,
        Image.network(
          url,
          key: Key('$keyPrefix-full'),
          width: width,
          height: height,
          fit: height == null ? BoxFit.fitWidth : BoxFit.contain,
          filterQuality: FilterQuality.medium,
          loadingBuilder: (BuildContext _, Widget child,
                  ImageChunkEvent? progress) =>
              progress == null ? child : const SizedBox.shrink(),
          errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
              const SizedBox.shrink(),
        ),
      ],
    );
  }

}

/// One exercise, opened from the library: the picture, the muscles it works,
/// the video and the credit. Public so the preview harness can render it.
class ExerciseDetailScreen extends StatelessWidget {
  const ExerciseDetailScreen({super.key, required this.exercise});
  final WgerExercise exercise;

  /// The full credit, opened from the small line under the picture: who made
  /// it, the licence, and the two addresses the licence asks us to name, both
  /// tappable.
  void _showCredit(BuildContext context, WgerExercise exercise) {
    final AppTokens t = TokensScope.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('مصدر الصورة', style: AppText.h2(t, size: 16)),
              const SizedBox(height: 8),
              Text(exercise.credit.full, style: AppText.meta(t, size: 13)),
              const SizedBox(height: 10),
              InkWell(
                onTap: () => _openAtSource(exercise.credit.source),
                child: Text('صفحة التمرين على wger',
                    style: AppText.label(t, size: 13).copyWith(
                      color: t.action,
                      decoration: TextDecoration.underline,
                    )),
              ),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: InkWell(
                  onTap: () => _openAtSource(exercise.credit.licenseUrl),
                  child: Text(exercise.credit.licenseUrl,
                      style: AppText.meta(t, size: 13).copyWith(
                        color: t.action,
                        decoration: TextDecoration.underline,
                      )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The video and the source page open in the browser, at their source. The
  /// address is not printed on the screen: it is where the button goes, not
  /// something a member should have to read.
  Future<void> _openAtSource(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      // Nothing to do quietly: the member can tap again.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          children: <Widget>[
            ScreenHeader(
                title: exercise.name,
                subtitle: _equipment(exercise.equipment)),
            if (exercise.image != null) ...<Widget>[
              _box(ExerciseImage(
                path: exercise.image,
                fullUrl: exercise.imageFull,
                width: double.infinity,
                keyPrefix: 'exercise-detail-image-${exercise.id}',
              )),
              // One small grey line under the picture: who made it and under
              // what licence. Tapping it opens the full credit with the source
              // and the licence address.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 6, AppSpace.lg, 0),
                child: InkWell(
                  key: const Key('exercise-open-credit'),
                  onTap: () => _showCredit(context, exercise),
                  child: Text(
                    exercise.credit.line,
                    style: AppText.meta(t, size: 13)
                        .copyWith(color: t.textMuted),
                  ),
                ),
              ),
            ],
            const SectionHeader(title: 'بيشتغل على إيه؟'),
            _box(SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('العضلات الأساسية', style: AppText.label(t)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                    for (final String m in exercise.primary)
                      Tag(label: _muscle(m), tone: TagTone.action),
                  ]),
                  if (exercise.secondary.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    Text('عضلات بتساعد', style: AppText.label(t)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                      for (final String m in exercise.secondary)
                        Tag(label: _muscle(m)),
                    ]),
                  ],
                ],
              ),
            )),
            if (exercise.video != null)
              _box(SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('فيديو الحركة', style: AppText.label(t)),
                    const SizedBox(height: 6),
                    Text(
                      'الفيديو بيتفتح من مصدره على wger، ومش محمّل جوه التطبيق.',
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 10),
                    AppButton(
                      key: const Key('exercise-open-video'),
                      label: 'شغّل الفيديو',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      expand: false,
                      onPressed: () => _openAtSource(exercise.video!),
                    ),
                  ],
                ),
              )),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// Where the library comes from and under what terms. The item itself carries
/// its own credit; this page is the whole of it in one place.
class ExerciseCreditsScreen extends StatelessWidget {
  const ExerciseCreditsScreen({super.key});

  /// The credit the licence asks for, word for word, in both languages: who
  /// made the drawings, whose poses they build on, which licence, a link to it,
  /// and what we changed.
  /// The addresses live on their own left-to-right lines below this sentence:
  /// inside an Arabic paragraph a URL is broken and reversed at every wrap.
  static const String creditAr =
      'رسومات التمارين من Workout Guide للمؤلف Bryl Lim، ومبنية على رسومات '
      'Everkinetic، مرخّصة بـ CC BY-SA 4.0. التغييرات: استخدمنا الإطار الأول '
      'من كل تمرين وعرضناه على خلفية داكنة داخل التطبيق، وملفات الرسومات نفسها '
      'لم تتعدل.';

  static const String creditEn =
      'Exercise illustrations from Workout Guide by Bryl Lim '
      '(https://bryllim.com), based on artwork by Everkinetic '
      '(https://github.com/everkinetic/data), licensed under CC BY-SA 4.0 '
      '(https://creativecommons.org/licenses/by-sa/4.0/). Changes: the first '
      'frame of each exercise is used, drawn on a dark card inside the app; '
      'the asset files themselves are unmodified.';

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          children: <Widget>[
            const ScreenHeader(title: 'المصدر والترخيص'),
            _box(SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Workout Guide', style: AppText.h2(t)),
                  const SizedBox(height: 8),
                  Text(
                    creditAr,
                    key: const Key('credits-ar'),
                    style: AppText.body(t),
                  ),
                  const SizedBox(height: AppSpace.md),
                  const Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(
                      creditEn,
                      key: Key('credits-en'),
                      textAlign: TextAlign.left,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text('الترخيص: CC BY-SA 4.0', style: AppText.label(t)),
                  const SizedBox(height: 6),
                  for (final (String label, String url) in <(String, String)>[
                    ('المؤلف', 'https://bryllim.com'),
                    ('الأصل', 'https://github.com/everkinetic/data'),
                    (
                      'الترخيص',
                      'https://creativecommons.org/licenses/by-sa/4.0/'
                    ),
                  ]) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: SelectableText(
                          '$label · $url',
                          key: Key('credits-link-$url'),
                          textAlign: TextAlign.left,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'كل تمرين في القايمة شايل سطر باسم المؤلف والترخيص، '
                    'وفي شاشة التمرين السطر كامل. مفيش صورة متقصودة أو معدّلة.',
                    style: AppText.caption(t, size: 13),
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}
