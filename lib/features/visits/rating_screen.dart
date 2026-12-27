import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// Rating one visit: five stars, an optional note, saved through the data
/// layer. The stars are the only requirement.
class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key, required this.api, required this.visit});

  final ApiClient api;
  final Visit visit;

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  final TextEditingController _note = TextEditingController();
  int _stars = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _stars = widget.visit.rating ?? 0;
    _note.text = widget.visit.note;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_stars == 0 || _busy) {
      return;
    }
    setState(() => _busy = true);
    await widget.api.rateVisit(
      visitId: widget.visit.id,
      stars: _stars,
      note: _note.text.trim(),
    );
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(title: 'قيّم زيارتك', subtitle: widget.visit.gymName),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Column(
                  children: <Widget>[
                    Text('إيه رأيك في الزيارة؟',
                        style: AppText.label(t, size: 14)),
                    const SizedBox(height: AppSpace.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(5, (int i) {
                        final bool on = i < _stars;
                        return GestureDetector(
                          onTap: () => setState(() => _stars = i + 1),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: GymIcon(
                              GymIcons.star,
                              size: 34,
                              color: on ? t.accent : t.borderStrong,
                              filled: on,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      _stars == 0 ? 'اختار من نجمة لخمس' : '$_stars من 5',
                      style: AppText.caption(t, size: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'ملاحظة (اختياري)'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: TextField(
                controller: _note,
                maxLines: 4,
                textAlign: TextAlign.start,
                style: AppText.body(t, size: 13.5),
                decoration: InputDecoration(
                  hintText: 'اكتب حاجة تساعدنا نحسّن',
                  hintStyle: AppText.caption(t, size: 13),
                  filled: true,
                  fillColor: t.card,
                  contentPadding: const EdgeInsets.all(AppSpace.lg),
                  border: OutlineInputBorder(
                    borderRadius: AppRadius.cardAll,
                    borderSide: BorderSide(color: t.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppRadius.cardAll,
                    borderSide: BorderSide(color: t.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppRadius.cardAll,
                    borderSide: BorderSide(color: t.action, width: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.lg,
        ),
        decoration: BoxDecoration(
          color: t.background,
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: AppButton(
            label: _busy ? 'بيتحفظ...' : 'احفظ التقييم',
            arrow: false,
            busy: _busy,
            onPressed: _stars == 0 ? null : _save,
          ),
        ),
      ),
    );
  }
}
