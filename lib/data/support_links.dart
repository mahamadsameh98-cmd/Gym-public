import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where someone goes when they need the platform itself: the platform's own
/// WhatsApp, opened on the device.
///
/// The number is in one place, [_platformWhatsApp], and a build can replace it
/// with `--dart-define=ADMIN_WHATSAPP=...` without touching code. No screen
/// ever prints it: the button opens the chat and says nothing.
///
/// The link can be a full `https://wa.me/<number>` or a masked
/// `https://wa.me/message/...` short link. A number in a wa.me link opens
/// WhatsApp directly; a short link opens through the browser, which hands it to
/// WhatsApp.
class SupportLinks {
  const SupportLinks._();

  /// The platform's own WhatsApp: his number, given by him. It sits here and
  /// nowhere else, and it is never printed on a screen.
  static const String _platformWhatsApp = 'https://wa.me/201000000000';

  /// The target this build was given, or the platform's own. An empty value
  /// hides the button: that state is stated here rather than implied.
  static const String buildTarget = String.fromEnvironment(
    'ADMIN_WHATSAPP',
    defaultValue: _platformWhatsApp,
  );

  /// A test's stand-in for a configured target, so both states can be tested
  /// without building twice.
  @visibleForTesting
  static String? testTarget;

  /// The link the button opens.
  static String get adminWeb => (testTarget ?? buildTarget).trim();

  /// Whether there is anywhere to send him. False means the button is absent.
  static bool get adminConfigured => adminWeb.isNotEmpty;

  /// The number inside a plain wa.me link, or empty for a masked short link.
  static String get adminPhone {
    final Uri? uri = Uri.tryParse(adminWeb);
    if (uri == null || !uri.host.endsWith('wa.me')) {
      return '';
    }
    final String digits = uri.pathSegments.isEmpty
        ? ''
        : uri.pathSegments.first.replaceAll(RegExp(r'[^0-9]'), '');
    // A short link's path is a word, not a number.
    return digits.length >= 8 ? digits : '';
  }

  /// Opens WhatsApp with the platform's chat: the app itself when the target
  /// carries a number, the link otherwise. No webview either way, and false
  /// when there is nowhere to go or nothing could open it.
  static Future<bool> openAdmin() async {
    if (!adminConfigured) {
      return false;
    }
    final String phone = adminPhone;
    if (phone.isNotEmpty) {
      try {
        if (await launchUrl(Uri.parse('whatsapp://send?phone=$phone'),
            mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (_) {
        // No WhatsApp on this device: fall through to the link.
      }
    }
    final Uri? web = Uri.tryParse(adminWeb);
    if (web == null) {
      return false;
    }
    try {
      return await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
