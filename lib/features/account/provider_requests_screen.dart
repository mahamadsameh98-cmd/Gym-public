// The member's side of a scan: the gyms that asked, and the one tap that makes
// the relationship real.
//
// Nothing here is automatic. A scan writes a request; this screen is where the
// member sees who asked and decides. Until he does, the gym knows nothing about
// him, and the request sits unread by anyone else.

import 'package:flutter/material.dart';

import '../../data/ledger/provider_links_repository.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class ProviderRequestsScreen extends StatefulWidget {
  const ProviderRequestsScreen({
    super.key,
    required this.uid,
    required this.name,
    required this.code,
    required this.links,
  });

  /// The account accepting. His uid is what the confirmation writes.
  final String uid;

  /// The name the gym will see once he accepts. His to give, and the only thing
  /// the gym learns about him.
  final String name;

  /// The member's own code, as his account shows it. Only its hash is used.
  final String code;
  final ProviderLinksApi links;

  @override
  State<ProviderRequestsScreen> createState() => _ProviderRequestsScreenState();
}

class _ProviderRequestsScreenState extends State<ProviderRequestsScreen> {
  late Future<List<ProviderLink>> _pending = _load();
  String _error = '';
  bool _busy = false;

  /// His account document carries the hash of his code before the read: the
  /// rules compare it, and a member whose document has no hash yet would be
  /// refused the list of requests waiting on him. A failure here is not fatal:
  /// the read below is what tells him whether it worked.
  Future<List<ProviderLink>> _load() async {
    try {
      await widget.links.publishCodeHash(uid: widget.uid, code: widget.code);
    } catch (_) {
      // No Firebase, or nothing to write yet: fall through to the read.
    }
    return widget.links.pendingForHash(providerLinkHashOf(widget.code));
  }

  Future<void> _accept(ProviderLink link) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.links.confirm(
          link: link, uid: widget.uid, name: widget.name);
      if (!mounted) {
        return;
      }
      setState(() {
        _pending = _load();
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _error = 'مقدرناش نسجّل موافقتك. جرّب تاني.');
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
        child: FutureBuilder<List<ProviderLink>>(
          future: _pending,
          builder: (BuildContext context,
              AsyncSnapshot<List<ProviderLink>> snap) {
            final List<ProviderLink>? rows = snap.data;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(
                  title: 'طلبات الجيمات',
                  subtitle: 'اللي مسحوا كودك وعايزين يربطوك',
                ),
                if (rows == null)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Text(
                      snap.hasError
                          ? 'مقدرناش نجيب الطلبات دلوقتي.'
                          : 'بنجيب الطلبات…',
                      style: AppText.body(t, size: 13),
                    ),
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      child: Text(
                        'مفيش طلبات دلوقتي. لو جيم مسح كودك، الطلب هيظهر هنا '
                        'وإنت اللي تقرر.',
                        key: const Key('provider-requests-empty'),
                        style: AppText.body(t, size: 13),
                      ),
                    ),
                  )
                else
                  for (final ProviderLink link in rows)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              link.providerName.isEmpty
                                  ? 'مقدم خدمة'
                                  : link.providerName,
                              style: AppText.label(t, size: 14),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'مسح كودك وعايز يربطك بحسابه. مش هيشوف حاجة عنك '
                              'غير لما توافق.',
                              style: AppText.body(t, size: 13),
                            ),
                            const SizedBox(height: 10),
                            AppButton(
                              key: Key('provider-request-accept-${link.providerId}'),
                              label: 'أوافق',
                              arrow: false,
                              onPressed: _busy ? null : () => _accept(link),
                            ),
                          ],
                        ),
                      ),
                    ),
                if (_error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Text(_error,
                        style:
                            AppText.meta(t, size: 13).copyWith(color: t.danger)),
                  ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }
}
