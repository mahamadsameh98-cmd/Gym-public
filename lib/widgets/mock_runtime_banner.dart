import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../data/mock_api_client.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Says, on the face of the app, that the screens are running on the in-memory
/// client while a Firebase project is actually present.
///
/// That combination is the one that lies: the account is real, the project is
/// real, and everything the member does is written to memory and lost on the
/// next launch. Nobody looking at the screen could tell, so the screen says it
/// until the last screen is off the mock.
class MockRuntimeBanner extends StatelessWidget {
  const MockRuntimeBanner({
    super.key,
    this.firebasePresent,
    this.onMock,
    this.memoryOnly = true,
  });

  /// Injected by tests. Null means: ask Firebase whether a project is up.
  final bool? firebasePresent;

  /// Injected by tests. Null means: ask the client the app was given.
  final bool? onMock;

  /// Whether the screen this sits on really writes to memory only.
  ///
  /// The banner used to ignore this and appear over every screen in the app, on
  /// every build: a member read a red bar saying his work was not saved while
  /// he was looking at a screen whose numbers live on the phone, or at a plan
  /// list that comes from Firestore. A warning that is always on is a warning
  /// nobody reads, and the one screen where it is true stops being believed.
  /// The shell says, per tab, whether that tab's data survives.
  final bool memoryOnly;

  static bool _firebase() {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool project = firebasePresent ?? _firebase();
    final bool mock = onMock ?? false;
    if (!project || !mock || !memoryOnly) {
      return const SizedBox.shrink();
    }
    final AppTokens t = TokensScope.of(context);
    return Container(
      key: const Key('mock-runtime-banner'),
      width: double.infinity,
      color: t.danger,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.sm,
      ),
      child: Text(
        'الحساب حقيقي والـFirebase شغّال، لكن الشاشة دي لسه بتكتب في الذاكرة '
        'وبس: اللي بتعمله هنا مش محفوظ على السيرفر.',
        textAlign: TextAlign.center,
        style: AppText.caption(t, size: 12).copyWith(color: t.onAction),
      ),
    );
  }
}

/// True when the app was handed the in-memory client.
bool apiIsMock(Object api) => api is MockApiClient;
