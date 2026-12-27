import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/api_client.dart';
import '../../data/entitlements/entitlements.dart';
import '../../models/measurements.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/premium_badge.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The weekly measurement sheet: the figure the member measures against, then
/// the six numbers, each next to last week's so a change is visible while it is
/// being written.
class MeasurementsScreen extends StatefulWidget {
  const MeasurementsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends State<MeasurementsScreen> {
  late Future<MeasurementSheet> _sheet = widget.api.measurements();
  final Map<MeasurePoint, TextEditingController> _fields =
      <MeasurePoint, TextEditingController>{
    for (final MeasurePoint p in MeasurePoint.values)
      p: TextEditingController(),
  };
  bool _saving = false;
  bool _saved = false;

  @override
  void dispose() {
    for (final TextEditingController c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final Map<MeasurePoint, double> values = <MeasurePoint, double>{};
    for (final MapEntry<MeasurePoint, TextEditingController> e
        in _fields.entries) {
      final double? v = double.tryParse(e.value.text.trim());
      if (v != null) {
        values[e.key] = v;
      }
    }
    if (values.length < MeasurePoint.values.length) {
      return;
    }
    setState(() => _saving = true);
    await widget.api.saveMeasurements(values);
    if (!mounted) {
      return;
    }
    for (final TextEditingController c in _fields.values) {
      c.clear();
    }
    setState(() {
      _saving = false;
      _saved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return EntitlementGate(
      api: widget.api,
      feature: Feature.measurements,
      title: 'القياسات',
      subtitle: 'من طبقة المتابعة',
      builder: (BuildContext _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<MeasurementSheet>(
          future: _sheet,
          builder:
              (BuildContext context, AsyncSnapshot<MeasurementSheet> snap) {
            final MeasurementSheet? sheet = snap.data;
            if (sheet == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _sheet = widget.api.measurements();
                }),
              );
            }
            final MeasurementWeek? last = sheet.last;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                ScreenHeader(
                  title: 'القياسات',
                  subtitle: '${sheet.nextLabel} · كل أسبوع',
                  trailing: const PremiumBadge(),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        _figure(t, sheet.isFemale),
                        const SizedBox(height: AppSpace.md),
                        Text(
                          'قيس على نفس النقطة كل أسبوع، من غير ما تشد الشريط.',
                          style: AppText.caption(t, size: 13),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Column(
                    children: <Widget>[
                      for (final MeasurePoint p in MeasurePoint.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              AppTextField(
                                controller: _fields[p]!,
                                label: '${p.label} (${p.unit})',
                                hint: last?.of(p) == null
                                    ? null
                                    : 'الأسبوع اللي فات ${_num(last!.of(p)!)}',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9.]'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      AppButton(
                        label: _saved ? 'اتسجلت' : 'سجّل قياسات الأسبوع',
                        busy: _saving,
                        onPressed: _saving || _saved ? null : _save,
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        'بعد ما تسجل، بتوصل لأخصائي التغذية قبل مكالمة المتابعة.',
                        style: AppText.meta(t, size: 13),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpace.xxl),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _num(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  /// The figure the member measures against: a silhouette with the six points
  /// marked on the body's edge, each name beside its point so the tape goes
  /// where the name is.
  Widget _figure(AppTokens t, bool female) {
    const double cx = 170;
    return SizedBox(
      height: 252,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            top: 4,
            left: cx - 105,
            child: CustomPaint(
              size: const Size(210, 240),
              painter: _BodyPainter(
                fill: t.actionSoft,
                line: t.action.withValues(alpha: 0.45),
                female: female,
              ),
            ),
          ),
          _mark(t, 'الصدر', y: 74, dx: 41, side: 1),
          _mark(t, 'الوسط', y: 116, dx: 31, side: 1),
          _mark(t, 'الأرداف', y: 148, dx: 40, side: 1),
          _mark(t, 'الفخذ', y: 196, dx: 33, side: 1),
          _mark(t, 'الذراع', y: 96, dx: -57, side: -1),
        ],
      ),
    );
  }

  /// One marked point: a dot on the body's edge with its name outside it. The
  /// two are laid out by hand inside a fixed box, so the dot lands on the edge
  /// no matter which way the row would flow.
  Widget _mark(AppTokens t, String label,
      {required double y, required double dx, required int side}) {
    const double cx = 170;
    const double labelWidth = 64;
    final bool toRight = side == 1;
    return Positioned(
      top: y,
      left: toRight ? cx + dx : cx + dx - 68,
      child: SizedBox(
        width: 77,
        height: 16,
        child: Stack(
          children: <Widget>[
            Positioned(
              left: toRight ? 0 : 68,
              top: 4,
              child: Container(
                width: 9,
                height: 9,
                decoration:
                    BoxDecoration(color: t.accent, shape: BoxShape.circle),
              ),
            ),
            Positioned(
              left: toRight ? 13 : 0,
              top: 0,
              width: labelWidth,
              child: Text(
                label,
                textAlign: toRight ? TextAlign.left : TextAlign.right,
                style: AppText.meta(t, size: 13).copyWith(color: t.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws one silhouette: head, torso tapering to the waist and out to the hips,
/// arms off the shoulders, legs off the hips. One shape, so nothing floats.
class _BodyPainter extends CustomPainter {
  _BodyPainter({
    required this.fill,
    required this.line,
    required this.female,
  });

  final Color fill;
  final Color line;
  final bool female;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double shoulder = female ? 34 : 43;
    final double waist = female ? 23 : 28;
    final double hip = female ? 45 : 37;
    final Paint body = Paint()
      ..color = fill
      ..style = PaintingStyle.fill;
    final Paint edge = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // head and neck
    canvas.drawCircle(Offset(cx, 22), 17, body);
    canvas.drawCircle(Offset(cx, 22), 17, edge);
    canvas.drawRect(Rect.fromLTRB(cx - 7, 34, cx + 7, 48), body);

    // torso: shoulders, in at the waist, out at the hips
    final Path torso = Path()
      ..moveTo(cx - shoulder, 50)
      ..quadraticBezierTo(cx - shoulder - 2, 82, cx - waist, 116)
      ..quadraticBezierTo(cx - hip + 6, 134, cx - hip, 152)
      ..lineTo(cx + hip, 152)
      ..quadraticBezierTo(cx + hip - 6, 134, cx + waist, 116)
      ..quadraticBezierTo(cx + shoulder + 2, 82, cx + shoulder, 50)
      ..close();
    canvas.drawPath(torso, body);
    canvas.drawPath(torso, edge);

    // arms and legs, drawn from the shape so they meet it
    for (final double side in <double>[-1, 1]) {
      final double armX = cx + side * (shoulder + 7);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(armX - 7, 54, armX + 7, 146),
          const Radius.circular(7),
        ),
        body,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(armX - 7, 54, armX + 7, 146),
          const Radius.circular(7),
        ),
        edge,
      );
      final double legX = cx + side * 20;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(legX - 11, 150, legX + 11, 240),
          const Radius.circular(9),
        ),
        body,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(legX - 11, 150, legX + 11, 240),
          const Radius.circular(9),
        ),
        edge,
      );
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.female != female || old.fill != fill || old.line != line;
}
