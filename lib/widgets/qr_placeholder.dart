import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The member's code, drawn as a real QR.
///
/// It used to be a painted pattern that only looked like a QR: deterministic,
/// pretty, and unscannable. It is now a real code, because the card is what a
/// provider will point a camera at.
///
/// The code is not a secret and must not behave like one. A member shows it on
/// his card, so anyone who photographs it has it. What a scan returns is decided
/// by the server: the provider's own relationship with that member, authorised
/// by the provider's account, and nothing else. A stranger with the code gets a
/// name he could have read off the card and nothing more.
class QrPlaceholder extends StatelessWidget {
  const QrPlaceholder({
    super.key,
    required this.data,
    this.size = 148,
    this.caption,
  });

  final String data;
  final double size;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: AppRadius.cardAll,
            color: Colors.white,
            border: Border.all(color: t.border),
          ),
          // Dark modules on white, with the quiet zone the spec asks for.
          //
          // This drew light modules on the dark card and had its quiet zone
          // set to zero, under a comment claiming the opposite. Both are why a
          // reader returned nothing: a QR is dark-on-light, and without a
          // margin of empty modules at its edge a camera cannot find where the
          // code starts. The symbol was always a real one, drawn in a way that
          // no scanner reads.
          child: QrImageView(
            data: data,
            version: QrVersions.auto,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: Colors.black,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Colors.black,
            ),
            padding: const EdgeInsets.all(10),
            gapless: true,
            semanticsLabel: 'كود العضو',
          ),
        ),
        if (caption != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(caption!, style: AppText.meta(t, size: 13)),
        ],
      ],
    );
  }
}
