import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_button.dart';
import 'surface_card.dart';

/// What a screen shows while it is waiting for its own data.
///
/// A screen that draws a spinner whenever its data is null cannot tell a slow
/// answer from a failed one, so a throw looks exactly like work in progress and
/// the screen spins for ever. Every awaited screen ends in one of two states
/// instead: the spinner while it is still waiting, or one sentence and a way to
/// try again. The sentence is the refusal itself when the platform gave a
/// reason, and a plain one when it did not.
class AwaitingPanel extends StatelessWidget {
  const AwaitingPanel({
    super.key,
    required this.error,
    required this.onRetry,
  });

  /// Null while the screen is still waiting; a sentence once it is not going to
  /// get the data.
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final String? sentence = error;
    if (sentence == null) {
      return Center(child: CircularProgressIndicator(color: t.action));
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(sentence, style: AppText.body(t)),
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: 'حاول تاني',
                tone: AppButtonTone.outline,
                height: 40,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sentence a failed load is allowed to show.
///
/// A refusal that carries its own reason - the account is not the owner, the
/// device is not the gym's - is shown as it was given, because the reason is
/// the useful part. Everything else gets one plain sentence: a stack trace on
/// a member's screen is noise, and a silent spinner is worse.
String loadSentence(Object error) {
  if (error is StateError) {
    return error.message;
  }
  if (error is TimeoutException) {
    return 'الطلب اتأخر ومردّش في الوقت. حاول تاني بعد شوية.';
  }
  return 'مقدرناش نجيب البيانات دلوقتي. اتأكد من الاتصال وحاول تاني.';
}
