import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/expiring_member.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The members whose subscription is close to its last day.
///
/// The count on the dashboard opens this list: a number the provider cannot
/// act on is a number that only worries him. Each row is one member with the
/// plan and the last day, which is what a message before the end needs.
class ExpiringMembersScreen extends StatefulWidget {
  const ExpiringMembersScreen({
    super.key,
    required this.api,
    required this.providerId,
    required this.providerName,
  });

  final ApiClient api;
  final String providerId;
  final String providerName;

  @override
  State<ExpiringMembersScreen> createState() => _ExpiringMembersScreenState();
}

class _ExpiringMembersScreenState extends State<ExpiringMembersScreen> {
  late Future<List<ExpiringMember>> _rows =
      widget.api.expiringMembers(widget.providerId);

  final Set<String> _busy = <String>{};
  final Map<String, String> _messages = <String, String>{};
  final Map<String, String> _errors = <String, String>{};

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<ExpiringMember>>(
          future: _rows,
          builder:
              (BuildContext context, AsyncSnapshot<List<ExpiringMember>> snap) {
            final List<ExpiringMember> rows =
                snap.data ?? const <ExpiringMember>[];
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: 'اللي قرب يخلص',
                  subtitle: widget.providerName,
                ),
                if (snap.connectionState != ConnectionState.done)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Center(
                        child: CircularProgressIndicator(color: t.action)),
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      child: Text(
                        'مفيش حد اشتراكه قرب يخلص في الأسبوعين الجايين.',
                        style: AppText.body(t, size: 13),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: Column(
                      children: <Widget>[
                        for (final ExpiringMember m in rows) _row(t, m),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _sendOffer(ExpiringMember m) async {
    setState(() {
      _busy.add(m.id);
      _messages.remove(m.id);
      _errors.remove(m.id);
    });
    try {
      await widget.api
          .sendOfferToExpiringMember(gymId: widget.providerId, memberId: m.id);
      if (!mounted) {
        return;
      }
      setState(() =>
          _messages[m.id] = 'العرض وصل لصندوق إشعارات ${m.name} جوه التطبيق.');
    } on ProfileFailure catch (e) {
      if (mounted) {
        setState(() => _errors[m.id] = e.message);
      }
    } on Object {
      if (mounted) {
        setState(() => _errors[m.id] = 'مقدرناش نبعت العرض.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy.remove(m.id));
      }
    }
  }

  Widget _row(AppTokens t, ExpiringMember m) {
    final int days = m.daysLeftAt(DateTime.now());
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(m.name, style: AppText.label(t, size: 13.5)),
                    const SizedBox(height: 2),
                    Text(
                      '${m.planName} · آخر يوم ${dayMonth(m.lastDay)}',
                      style: AppText.meta(t, size: 13),
                    ),
                  ],
                ),
              ),
              Tag(
                label: countLabel(days, 'أيام', 'يوم', 'يومين'),
                tone: days <= 3 ? TagTone.danger : TagTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          AppButton(
            key: Key('send-offer-${m.id}'),
            label: 'ابعتله العرض',
            tone: AppButtonTone.outline,
            busy: _busy.contains(m.id),
            onPressed: () => _sendOffer(m),
          ),
          if (_errors[m.id] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_errors[m.id]!,
                  style:
                      AppText.caption(t, size: 13).copyWith(color: t.accent)),
            ),
          if (_messages[m.id] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child:
                  Text(_messages[m.id]!, style: AppText.caption(t, size: 13)),
            ),
        ],
      ),
    );
  }
}
