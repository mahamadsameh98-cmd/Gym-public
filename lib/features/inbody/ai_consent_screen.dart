// The one screen that asks before the picture leaves the phone.
//
// It is shown only after the phone's own reader came up short, it names the
// company the picture goes to, and it says what may happen to it there. «لأ»
// costs him nothing: the numbers are typed in by hand on the screen he was
// going to anyway.

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class AiConsentScreen extends StatelessWidget {
  const AiConsentScreen({super.key});

  /// The question, and nothing that is not the question.
  static const String body =
      'التطبيق مش عارف يقرا التقرير ده من الصورة. لو موافق، الجزء اللي فيه جدول '
      'القياسات هيتصور ويتبعت لخدمة ذكاء اصطناعي من جوجل (Gemini) عشان تقرا '
      'الأرقام، وممكن تُستخدم لتحسين نماذجهم. الجزء اللي فوق الجدول — اللي فيه '
      'اسمك وسنك وبياناتك — بيتقص قبل الإرسال، ولو ماعرفناش نلاقيه الصورة مش '
      'بتتبعت خالص.';

  static const String declineNote =
      'لو قلت لأ، مفيش حاجة بتتبعت، وهتكتب الأرقام بإيدك زي دلوقتي.';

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
              title: 'نقرا التقرير بالذكاء الاصطناعي؟',
              subtitle: 'قرارك، ومرة واحدة في كل صورة',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(body, style: AppText.body(t, size: 14)),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      declineNote,
                      style: AppText.caption(t, size: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                children: <Widget>[
                  AppButton(
                    key: const Key('ai-consent-accept'),
                    label: 'موافق، ابعتها',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppButton(
                    key: const Key('ai-consent-decline'),
                    label: 'لأ، هكتبها بإيدي',
                    tone: AppButtonTone.outline,
                    arrow: false,
                    onPressed: () => Navigator.of(context).pop(false),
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
