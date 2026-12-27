// The gym's own page: the name the member reads, the line under it, and the
// area. It is his to change, and what he changes is what the member sees.
//
// The photo and the cover are on the dashboard's own card, which writes through
// the same document; this screen is the words.

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/providers/provider_pages_repository.dart';
import '../gym_profile/gym_profile_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class GymPageEditorScreen extends StatefulWidget {
  const GymPageEditorScreen({
    super.key,
    required this.gymId,
    required this.pages,
    this.api,
    this.initialName = '',
    this.initialSpecialties = '',
    this.initialArea = '',
  });

  final String gymId;
  final ProviderPagesRepository pages;

  /// The app's data, for the one thing on this screen that is not an edit: a
  /// look at the page as a member reads it. Null in a test that only edits.
  final ApiClient? api;
  final String initialName;
  final String initialSpecialties;
  final String initialArea;

  @override
  State<GymPageEditorScreen> createState() => _GymPageEditorScreenState();
}

class _GymPageEditorScreenState extends State<GymPageEditorScreen> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _specialties =
      TextEditingController(text: widget.initialSpecialties);
  late final TextEditingController _area =
      TextEditingController(text: widget.initialArea);
  bool _busy = false;
  String _message = '';

  @override
  void dispose() {
    _name.dispose();
    _specialties.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _message = 'الاسم مينفعش يبقى فاضي.');
      return;
    }
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await widget.pages.savePage(
        widget.gymId,
        name: name,
        specialties: _specialties.text.trim(),
        area: _area.text.trim(),
      );
      if (!mounted) {
        return;
      }
      setState(() => _message = 'اتحفظ. ده اللي العضو هيشوفه.');
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _message = 'مقدرناش نحفظ. جرّب تاني.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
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
            const ScreenHeader(
              title: 'صفحة الجيم',
              subtitle: 'اللي العضو بيقراه عنك',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppTextField(
                      controller: _name,
                      label: 'اسم الجيم',
                      hint: 'مثال: أيرون هاوس',
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _specialties,
                      label: 'السطر اللي تحت الاسم',
                      hint: 'مثال: حديد · كارديو · كروس فيت',
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _area,
                      label: 'المنطقة',
                      hint: 'مثال: المعادي',
                    ),
                    const SizedBox(height: 14),
                    AppButton(
                      key: const Key('gym-page-save'),
                      label: 'احفظ',
                      arrow: false,
                      onPressed: _busy ? null : _save,
                    ),
                    if (_message.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        _message,
                        key: const Key('gym-page-message'),
                        style: AppText.meta(t, size: 13),
                      ),
                    ],
                    // What he is writing is only worth writing if he can see
                    // it as the member does. This opens the real page, not a
                    // copy drawn to look like it, and it opens it read-only:
                    // the owner sees exactly what the member sees, and the
                    // editing stays here.
                    if (widget.api != null) ...<Widget>[
                      const SizedBox(height: 12),
                      AppButton(
                        key: const Key('gym-page-preview'),
                        label: 'شوف صفحتك زي ما العضو شايفها',
                        tone: AppButtonTone.outline,
                        arrow: false,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext _) => GymProfileScreen(
                                api: widget.api!,
                                gymId: widget.gymId,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'اللي محفوظ بس. اللي لسه ماحفظتوش مش بيبان فيها.',
                        style: AppText.meta(t, size: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
