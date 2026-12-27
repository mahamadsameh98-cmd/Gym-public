import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The member's code, as large as the screen will draw it.
///
/// A code on a card is read by a camera at a door, often at arm's length and in
/// poor light. The card's own code is 84 pixels; this is the same symbol at the
/// width of the screen, dark on white, which is the best a phone can offer a
/// reader. A tap anywhere goes back, because the reason he opened this is to
/// show it, not to read it.
///
/// What it does not do: raise the screen's brightness. That needs a platform
/// channel this build does not carry, and a white screen at the brightness he
/// already has is honest about what it is.
class MemberCodeScreen extends StatelessWidget {
  const MemberCodeScreen({super.key, required this.code, this.name = ''});

  /// The value encoded, and printed under the code so it can be typed at a
  /// desk whose reader will not take it.
  final String code;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        key: const Key('member-code-dismiss'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).maybePop(),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final double side =
                  math.min(c.maxWidth, c.maxHeight) * 0.86;
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    QrImageView(
                      key: const Key('member-code-large'),
                      data: code,
                      version: QrVersions.auto,
                      size: side,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Colors.black,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Colors.black,
                      ),
                      // The quiet zone scales with the code: a big symbol with
                      // a hairline margin still will not scan.
                      padding: EdgeInsets.all(side * 0.06),
                      gapless: true,
                      semanticsLabel: 'كود العضو',
                    ),
                    const SizedBox(height: 10),
                    if (name.isNotEmpty)
                      Text(
                        name,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 4),
                    SelectableText(
                      code,
                      key: const Key('member-code-value'),
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 16,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'دوس في أي حاجة عشان ترجع',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
