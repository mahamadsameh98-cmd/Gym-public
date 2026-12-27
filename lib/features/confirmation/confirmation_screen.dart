import 'package:flutter/material.dart';

import '../../app_shell.dart';
import '../../models/booking.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/qr_placeholder.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The end of the journey: the booking code, a QR placeholder, and what
/// happens next.
class ConfirmationScreen extends StatelessWidget {
  const ConfirmationScreen({super.key, required this.booking});

  final Booking booking;

  void _goToCard(BuildContext context) {
    AppTabs.open(context, 2);
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  void _goHome(BuildContext context) {
    AppTabs.open(context, 0);
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: <Widget>[
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: t.tint,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.action),
                ),
                child: GymIcon(GymIcons.check,
                    size: 30, color: t.action, strokeWidth: 2.2),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text('تم الاشتراك', style: AppText.title(t, size: 22)),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                'الكود ده اللي هتعرضه في ${booking.branchName}',
                style: AppText.meta(t),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 18),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 18,
              ),
              child: Column(
                children: <Widget>[
                  Tag(label: booking.status.label, tone: TagTone.action),
                  const SizedBox(height: 14),
                  QrPlaceholder(
                    data: booking.qrPayload,
                    size: 168,
                    caption: 'كود تجريبي · مش متسجل في بوابة',
                  ),
                  const SizedBox(height: 14),
                  Text(
                    booking.code,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${booking.gymName} · ${booking.branchName}',
                    style: AppText.meta(t, size: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('إيه اللي بعد كده', style: AppText.title(t, size: 17)),
            const SizedBox(height: 10),
            _nextStep(
              t,
              number: '1',
              title: 'افتح عضوياتي',
              body: 'الكود محفوظ في التطبيق، مش محتاج تصوّره.',
            ),
            _nextStep(
              t,
              number: '2',
              title: 'روح الفرع في يوم البداية',
              body:
                  '${fullDate(booking.startDate)} · ${weekdayName(booking.startDate)}',
            ),
            _nextStep(
              t,
              number: '3',
              title: booking.paymentMethod == PaymentMethod.atGym
                  ? 'ادفع في الاستقبال'
                  : 'مفيش حاجة تدفعها في الفرع',
              body: booking.paymentMethod == PaymentMethod.atGym
                  ? '${egp(booking.amount)} كاش أو كارت في الاستقبال.'
                  : 'دفعت ${egp(booking.amount)} دفع تجريبي، مفيش فلوس بتتحول.',
            ),
            const SizedBox(height: 18),
            SurfaceCard(
              child: Column(
                children: <Widget>[
                  KeyValueRow(label: 'الخطة', value: booking.planName),
                  KeyValueRow(
                    label: 'من',
                    value: fullDate(booking.startDate),
                  ),
                  KeyValueRow(
                    label: 'لحد',
                    value: fullDate(booking.endsOn),
                  ),
                  KeyValueRow(label: 'الدفع', value: booking.paymentLabel),
                  const Divider(height: 22),
                  KeyValueRow(
                    label: 'الإجمالي',
                    value: egp(booking.amount),
                    emphasise: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'شوف عضوياتي',
              onPressed: () => _goToCard(context),
            ),
            const SizedBox(height: 10),
            AppButton(
              label: 'رجوع للرئيسية',
              tone: AppButtonTone.outline,
              onPressed: () => _goHome(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nextStep(
    AppTokens t, {
    required String number,
    required String title,
    required String body,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: t.surface,
              border: Border.all(color: t.border),
            ),
            child: Text(
              number,
              style: TextStyle(
                color: t.action,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(body, style: AppText.meta(t, size: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
