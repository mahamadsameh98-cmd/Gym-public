import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';

/// «المظهر»: the one switch that changes how the app looks, on its own screen
/// so the profile page stays a list of doors.
class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key, this.onToggleTheme});

  final VoidCallback? onToggleTheme;

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const ScreenHeader(title: 'المظهر'),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.md,
                AppSpace.lg,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'الوضع الحالي: ${t.label}',
                    style: AppText.body(t, size: 14),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  AppButton(
                    key: const Key('appearance-switch'),
                    label: t.switchLabel,
                    tone: AppButtonTone.outline,
                    arrow: false,
                    height: 46,
                    onPressed: () {
                      widget.onToggleTheme?.call();
                      setState(() {});
                    },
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
