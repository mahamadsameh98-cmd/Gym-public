// Two ways to order «تقدّمي», drawn from the app's own parts, for the owner to
// choose between. A mock-up, not a change to the screen.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/gym_icons.dart';
import 'package:gym_reach/theme/tokens.dart';

const Key _shotKey = Key('shot');

Future<void> _loadFonts() async {
  final FontLoader montserrat = FontLoader('Montserrat');
  for (final String f in <String>[
    'assets/fonts/Montserrat-Regular.ttf',
    'assets/fonts/Montserrat-SemiBold.ttf',
    'assets/fonts/Montserrat-Bold.ttf',
  ]) {
    montserrat.addFont(rootBundle.load(f));
  }
  await montserrat.load();

  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/tmp/sdk/flutter';
  final File iconFont = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(
        Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())));
    await icons.load();
  }

  final FontLoader arabic = FontLoader('Noto Sans Arabic');
  for (final String f in <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]) {
    arabic.addFont(rootBundle.load(f));
  }
  await arabic.load();
}

Widget _screen(AppTokens t, Widget body) => RepaintBoundary(
      key: _shotKey,
      child: TokensScope(
        tokens: t,
        child: MaterialApp(
          theme: buildAppTheme(t),
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: t.background,
            body: SafeArea(
              bottom: false,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: body,
              ),
            ),
          ),
        ),
      ),
    );

Future<void> _shoot(WidgetTester tester, String name) async {
  // Fixed pumps, not pumpAndSettle: a progress bar keeps a ticker alive and
  // settling would wait for an animation that never ends.
  await tester.pump(const Duration(milliseconds: 60));
  await tester.pump(const Duration(milliseconds: 240));
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: 2);
  final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
  final File out = File('/downloads/shots/$name');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(png!.buffer.asUint8List());
  // ignore: avoid_print
  print('wrote ${out.path} ${image.width}x${image.height}');
}

Widget _pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: child,
    );

Widget _header(AppTokens t, {required Widget trailing, String subtitle = 'آخر 4 أسابيع'}) =>
    Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
      child: Row(
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('تقدّمي', style: AppText.h2(t, size: 24)),
              const SizedBox(height: 2),
              Text(subtitle, style: AppText.caption(t, size: 12.5)),
            ],
          ),
          const Spacer(),
          trailing,
        ],
      ),
    );

Widget _card(AppTokens t, Widget child, {Color? colour, EdgeInsets? padding}) =>
    Container(
      padding: padding ?? const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: colour ?? t.card,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.border),
      ),
      child: child,
    );

Widget _heroCard(AppTokens t, Widget child) => Container(
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: child,
    );

Widget _chip(AppTokens t, GymIconData icon, String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm, vertical: AppSpace.md),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: AppRadius.smAll,
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                GymIcon(icon, size: 14, color: t.textFaint),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(value,
                      style: AppText.label(t, size: 16).copyWith(
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures()
                          ])),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(label, style: AppText.caption(t, size: 11.5)),
          ],
        ),
      ),
    );

Widget _sectionTitle(AppTokens t, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.sm),
      child: Text(text, style: AppText.label(t, size: 14)),
    );

/// The 4-week bars, as the screen draws them today.
Widget _bars(AppTokens t) {
  const List<int> weeks = <int>[2, 3, 2, 3];
  const int peak = 3;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: List<Widget>.generate(weeks.length, (int i) {
      final int w = weeks.length - 1 - i;
      final int count = weeks[w];
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            children: <Widget>[
              Text('$count', style: AppText.label(t, size: 12.5)),
              const SizedBox(height: 6),
              Container(
                height: 18 + (72 * count / peak),
                decoration: BoxDecoration(
                  color: w == weeks.length - 1 ? t.action : t.actionSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
              const SizedBox(height: 6),
              Text(w == weeks.length - 1 ? 'هذا الأسبوع' : 'أسبوع ${weeks.length - w}',
                  style: AppText.caption(t, size: 11.5),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }),
  );
}

Widget _recordRow(AppTokens t, GymIconData icon, String title, String detail) =>
    Row(
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: t.actionSoft,
            borderRadius: BorderRadius.circular(AppRadius.xs),
          ),
          child: Center(child: GymIcon(icon, size: 17, color: t.action)),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: AppText.label(t, size: 13.5)),
              const SizedBox(height: 2),
              Text(detail, style: AppText.caption(t, size: 11.5)),
            ],
          ),
        ),
        GymIcon(GymIcons.chevron, size: 16, color: t.textFaint),
      ],
    );


/// The chosen layout with the ring carrying the goal instead of the week.
///
/// Numbers are Latin and no sign is printed: «زاد» and «نزل» say the direction
/// in words, so nothing can flip in an RTL paragraph.
Widget _variantB(AppTokens t, {required bool gaining}) {
  final double done = gaining ? 1.2 : 3.8;
  final double total = gaining ? 3.0 : 6.0;
  final double left = total - done;
  final String goalName = gaining ? 'بناء عضل' : 'خسارة دهون';
  final String unit = gaining ? 'كجم عضل' : 'كجم';
  final String inner = gaining ? '1.2 / 3' : '3.8 / 6';
  return ListView(
    padding: EdgeInsets.zero,
    children: <Widget>[
      _header(
        t,
        subtitle: 'الأسبوع الرابع من التحدي',
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: t.actionSoft,
            borderRadius: AppRadius.pillAll,
          ),
          child: Row(
            children: <Widget>[
              GymIcon(GymIcons.flame, size: 14, color: t.action),
              const SizedBox(width: 6),
              Text('12 يوم',
                  style: AppText.caption(t, size: 12).copyWith(color: t.action)),
            ],
          ),
        ),
      ),
      _pad(_heroCard(t, Row(
        children: <Widget>[
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(
                    value: done / total,
                    strokeWidth: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                  ),
                ),
                // The cluster is Latin digits and a slash: kept LTR so the
                // order cannot be rewritten by the paragraph direction.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(inner,
                          style: AppText.label(t, size: 18)
                              .copyWith(color: Colors.white)),
                      Text('كجم',
                          style: AppText.caption(t, size: 10.5).copyWith(
                              color: Colors.white.withValues(alpha: 0.8))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('هدفك: $goalName',
                    style: AppText.label(t, size: 15)
                        .copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                Text('فاضل ${left.toStringAsFixed(1)} $unit',
                    style: AppText.caption(t, size: 12).copyWith(
                        color: Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: AppSpace.md),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppRadius.pillAll,
                  ),
                  child: Text('قياس جديد',
                      style: AppText.button(t, size: 13)
                          .copyWith(color: t.background)),
                ),
              ],
            ),
          ),
        ],
      ))),
      _sectionTitle(t, 'آخر 8 أسابيع'),
      _pad(_card(
        t,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              height: 46,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  // Newest on the right, the way the four-week bars read.
                  for (final (int i, int v) in <int>[3, 3, 4, 3, 2, 3, 2, 1].indexed)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Container(
                          height: 8 + (34 * v / 4),
                          decoration: BoxDecoration(
                            color: i == 0 ? t.action : t.actionSoft,
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text('متوسط 2.6 زيارة في الأسبوع  ·  الأخضر هو الأسبوع ده',
                style: AppText.caption(t, size: 11.5)),
          ],
        ),
      )),
      _sectionTitle(t, 'أرقامك'),
      _pad(Row(
        children: <Widget>[
          Expanded(
            child: _card(
              t,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('الوزن', style: AppText.caption(t, size: 11.5)),
                  const SizedBox(height: 4),
                  Text('82.4', style: AppText.h2(t, size: 22)),
                  Text('نزل 0.4 كجم الشهر ده',
                      style: AppText.caption(t, size: 11)
                          .copyWith(color: t.success)),
                ],
              ),
              padding: const EdgeInsets.all(AppSpace.md),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: _card(
              t,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('الدهون', style: AppText.caption(t, size: 11.5)),
                  const SizedBox(height: 4),
                  Text('22.1%', style: AppText.h2(t, size: 22)),
                  Text('نزلت 1.2% الشهر ده',
                      style: AppText.caption(t, size: 11)
                          .copyWith(color: t.success)),
                ],
              ),
              padding: const EdgeInsets.all(AppSpace.md),
            ),
          ),
        ],
      )),
      const SizedBox(height: AppSpace.sm),
      _pad(Row(
        children: <Widget>[
          Expanded(
            child: _card(
              t,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('العضلات', style: AppText.caption(t, size: 11.5)),
                  const SizedBox(height: 4),
                  Text('34.1', style: AppText.h2(t, size: 22)),
                  Text('زاد 0.6 كجم الشهر ده',
                      style: AppText.caption(t, size: 11)
                          .copyWith(color: t.success)),
                ],
              ),
              padding: const EdgeInsets.all(AppSpace.md),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: _card(
              t,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('نقاط اللياقة', style: AppText.caption(t, size: 11.5)),
                  const SizedBox(height: 4),
                  Text('74', style: AppText.h2(t, size: 22)),
                  Text('زادت 3 الشهر ده',
                      style: AppText.caption(t, size: 11)
                          .copyWith(color: t.success)),
                ],
              ),
              padding: const EdgeInsets.all(AppSpace.md),
            ),
          ),
        ],
      )),
      _sectionTitle(t, 'آخر قياس'),
      _pad(_card(
        t,
        Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.actionSoft,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Center(child: GymIcon(GymIcons.chart, size: 17, color: t.action)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('إن بودي، قبل 3 أيام', style: AppText.label(t, size: 13.5)),
                  const SizedBox(height: 2),
                  Text('الوزن 82.4 كجم  ·  الدهون 22.1%  ·  العضلات 34.1 كجم',
                      style: AppText.caption(t, size: 11.5)),
                ],
              ),
            ),
            GymIcon(GymIcons.chevron, size: 16, color: t.textFaint),
          ],
        ),
        padding: const EdgeInsets.all(AppSpace.md),
      )),
      const SizedBox(height: AppSpace.lg),
      _pad(Row(
        children: <Widget>[
          for (final GymIconData icon in <GymIconData>[
            GymIcons.flame,
            GymIcons.dumbbell,
            GymIcons.star,
            GymIcons.heart,
          ])
            Padding(
              padding: const EdgeInsets.only(left: AppSpace.sm),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  border: Border.all(color: t.border),
                ),
                child: Center(child: GymIcon(icon, size: 18, color: t.textFaint)),
              ),
            ),
          const Spacer(),
          Text('كل الأوسمة',
              style: AppText.caption(t, size: 12.5).copyWith(color: t.action)),
          const SizedBox(width: 4),
          // Directional: the glyph mirrors itself for RTL instead of being
          // typed the wrong way round.
          GymIcon(GymIcons.chevron, size: 14, color: t.action),
        ],
      )),
      const SizedBox(height: AppSpace.xxl),
    ],
  );
}

Future<void> _renderB(WidgetTester tester,
    {required bool gaining, required String name}) async {
  await tester.runAsync(_loadFonts);
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  const AppTokens t = NavyTokens();
  await tester.pumpWidget(_screen(t, _variantB(t, gaining: gaining)));
  await _shoot(tester, name);
}

void main() {
  testWidgets('progress mock A, at 2x', (WidgetTester tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const AppTokens t = NavyTokens();

    await tester.pumpWidget(_screen(
      t,
      ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          _header(
            t,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: AppRadius.pillAll,
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.clock, size: 14, color: t.textFaint),
                  const SizedBox(width: 6),
                  Text('السجل', style: AppText.caption(t, size: 12)),
                ],
              ),
            ),
          ),
          _pad(_heroCard(t, Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('هدفك: خسارة دهون',
                  style: AppText.caption(t, size: 12.5)
                      .copyWith(color: Colors.white.withValues(alpha: 0.75))),
              const SizedBox(height: AppSpace.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text('3.8',
                      style: AppText.h1(t, size: 44)
                          .copyWith(color: Colors.white)),
                  const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('كجم نزلت',
                        style: AppText.label(t, size: 14)
                            .copyWith(color: Colors.white)),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('من 86.2 إلى 82.4',
                        style: AppText.caption(t, size: 12).copyWith(
                            color: Colors.white.withValues(alpha: 0.8))),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: 0.63,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text('فاضل 2.2 كجم  ·  آخر قياس: إن بودي، 3 أيام',
                  style: AppText.caption(t, size: 11.5)
                      .copyWith(color: Colors.white.withValues(alpha: 0.75))),
            ],
          ))),
          const SizedBox(height: AppSpace.md),
          _pad(Row(
            children: <Widget>[
              _chip(t, GymIcons.flame, '12', 'يوم متتالية'),
              const SizedBox(width: AppSpace.sm),
              _chip(t, GymIcons.check, '14', 'زيارة الشهر'),
              const SizedBox(width: AppSpace.sm),
              _chip(t, GymIcons.clock, '9', 'ساعة تمرين'),
            ],
          )),
          _sectionTitle(t, 'الزيارات بالأسبوع'),
          _pad(_card(t, _bars(t))),
          _sectionTitle(t, 'آخر التغييرات'),
          _pad(_card(
            t,
            Column(
              children: <Widget>[
                _recordRow(t, GymIcons.chart, 'قياس إن بودي',
                    'الوزن 82.4 كجم  ·  الدهون 22.1٪  ·  قبل 3 أيام'),
                const SizedBox(height: AppSpace.md),
                Divider(height: 1, color: t.border),
                const SizedBox(height: AppSpace.md),
                _recordRow(t, GymIcons.dumbbell, 'تمرين أمس',
                    '62 دقيقة  ·  جولدز جيم المعادي'),
              ],
            ),
          )),
          const SizedBox(height: AppSpace.lg),
          _pad(Center(
            child: Text('الأوسمة وكل الأرقام  ‹',
                style: AppText.caption(t, size: 13).copyWith(color: t.action)),
          )),
          const SizedBox(height: AppSpace.xxl),
        ],
      ),
    ));
    await _shoot(tester, 'progress-a-2x.png');
  });

  testWidgets('progress mock B, at 2x', (WidgetTester tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    const AppTokens t = NavyTokens();

    await tester.pumpWidget(_screen(
      t,
      ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          _header(
            t,
            subtitle: 'الأسبوع الرابع من التحدي',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: t.actionSoft,
                borderRadius: AppRadius.pillAll,
              ),
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.flame, size: 14, color: t.action),
                  const SizedBox(width: 6),
                  Text('12 يوم',
                      style: AppText.caption(t, size: 12)
                          .copyWith(color: t.action)),
                ],
              ),
            ),
          ),
          _pad(_heroCard(t, Row(
            children: <Widget>[
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: 84,
                      height: 84,
                      child: CircularProgressIndicator(
                        value: 0.75,
                        strokeWidth: 7,
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text('3/4',
                            style: AppText.label(t, size: 20)
                                .copyWith(color: Colors.white)),
                        Text('زيارات',
                            style: AppText.caption(t, size: 10.5).copyWith(
                                color: Colors.white.withValues(alpha: 0.8))),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('هذا الأسبوع',
                        style: AppText.label(t, size: 15)
                            .copyWith(color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('زيارة واحدة وتكمل هدف الأسبوع',
                        style: AppText.caption(t, size: 12).copyWith(
                            color: Colors.white.withValues(alpha: 0.8))),
                    const SizedBox(height: AppSpace.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: AppRadius.pillAll,
                      ),
                      child: Text('سجّل زيارة',
                          style: AppText.button(t, size: 13)
                              .copyWith(color: t.background)),
                    ),
                  ],
                ),
              ),
            ],
          ))),
          _sectionTitle(t, 'آخر 8 أسابيع'),
          _pad(_card(
            t,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: 46,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      // Newest on the right, the way the four-week bars read.
                      for (final (int i, int v)
                          in <int>[3, 3, 4, 3, 2, 3, 2, 1].indexed)
                        Expanded(
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 3),
                            child: Container(
                              height: 8 + (34 * v / 4),
                              decoration: BoxDecoration(
                                color: i == 0 ? t.action : t.actionSoft,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.xs),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text('متوسط 2.6 زيارة في الأسبوع  ·  أحسن أسبوع: 4  ·  الأخضر هو الأسبوع ده',
                    style: AppText.caption(t, size: 11.5)),
              ],
            ),
          )),
          _sectionTitle(t, 'أرقامك'),
          _pad(Row(
            children: <Widget>[
              Expanded(
                child: _card(
                  t,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('الوزن', style: AppText.caption(t, size: 11.5)),
                      const SizedBox(height: 4),
                      Text('82.4', style: AppText.h2(t, size: 22)),
                      Text('نزل 0.4 كجم الشهر ده',
                          style: AppText.caption(t, size: 11)
                              .copyWith(color: t.success)),
                    ],
                  ),
                  padding: const EdgeInsets.all(AppSpace.md),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: _card(
                  t,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('الدهون', style: AppText.caption(t, size: 11.5)),
                      const SizedBox(height: 4),
                      Text('22.1٪', style: AppText.h2(t, size: 22)),
                      Text('نزلت 1.2٪ الشهر ده',
                          style: AppText.caption(t, size: 11)
                              .copyWith(color: t.success)),
                    ],
                  ),
                  padding: const EdgeInsets.all(AppSpace.md),
                ),
              ),
            ],
          )),
          const SizedBox(height: AppSpace.sm),
          _pad(Row(
            children: <Widget>[
              Expanded(
                child: _card(
                  t,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('العضلات', style: AppText.caption(t, size: 11.5)),
                      const SizedBox(height: 4),
                      Text('34.1', style: AppText.h2(t, size: 22)),
                      Text('زاد 0.6 كجم الشهر ده',
                          style: AppText.caption(t, size: 11)
                              .copyWith(color: t.success)),
                    ],
                  ),
                  padding: const EdgeInsets.all(AppSpace.md),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: _card(
                  t,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('نقاط اللياقة',
                          style: AppText.caption(t, size: 11.5)),
                      const SizedBox(height: 4),
                      Text('74', style: AppText.h2(t, size: 22)),
                      Text('زادت 3 الشهر ده',
                          style: AppText.caption(t, size: 11)
                              .copyWith(color: t.success)),
                    ],
                  ),
                  padding: const EdgeInsets.all(AppSpace.md),
                ),
              ),
            ],
          )),
          _sectionTitle(t, 'هدفك'),
          _pad(_card(
            t,
            Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: 0.63,
                      minHeight: 6,
                      backgroundColor: t.actionSoft,
                      valueColor: AlwaysStoppedAnimation<Color>(t.action),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Text('3.8 من 6 كجم',
                    style: AppText.caption(t, size: 11.5)),
              ],
            ),
            padding: const EdgeInsets.all(AppSpace.md),
          )),
          const SizedBox(height: AppSpace.lg),
          _pad(Row(
            children: <Widget>[
              for (final GymIconData icon in <GymIconData>[
                GymIcons.flame,
                GymIcons.dumbbell,
                GymIcons.star,
                GymIcons.heart,
              ])
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.sm),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      border: Border.all(color: t.border),
                    ),
                    child: Center(
                        child: GymIcon(icon, size: 18, color: t.textFaint)),
                  ),
                ),
              const Spacer(),
              Text('كل الأوسمة  ›',
                  style: AppText.caption(t, size: 12.5)
                      .copyWith(color: t.action)),
            ],
          )),
          const SizedBox(height: AppSpace.xxl),
        ],
      ),
    ));
    await _shoot(tester, 'progress-b-2x.png');
  });

  testWidgets('progress B with the goal in the ring: losing', (WidgetTester tester) async {
    await _renderB(tester, gaining: false, name: 'progress-b-goal-loss-2x.png');
  });

  testWidgets('progress B with the goal in the ring: gaining', (WidgetTester tester) async {
    await _renderB(tester, gaining: true, name: 'progress-b-goal-gain-2x.png');
  });
}
