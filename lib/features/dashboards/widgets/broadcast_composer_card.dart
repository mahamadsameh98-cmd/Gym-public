import 'package:flutter/material.dart';

import '../../../data/api_client.dart';
import '../../../models/broadcast.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_field.dart';
import '../../../widgets/surface_card.dart';

/// One message, one audience.
///
/// The audience is a single choice with no "all" option, so the screen cannot
/// send one blast to everyone. What went out is listed underneath, with how
/// many inboxes each send reached.
class BroadcastComposerCard extends StatefulWidget {
  const BroadcastComposerCard({super.key, required this.api});

  final ApiClient api;

  @override
  State<BroadcastComposerCard> createState() => _BroadcastComposerCardState();
}

class _BroadcastComposerCardState extends State<BroadcastComposerCard> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  BroadcastAudience? _audience;
  late Future<List<Broadcast>> _sent = widget.api.broadcasts();
  String _error = '';
  String _done = '';

  Future<void> _send() async {
    final BroadcastAudience? audience = _audience;
    if (audience == null) {
      setState(() => _error = 'اختار مين اللي هيوصله: جيمات، أعضاء، ولا مدربين.');
      return;
    }
    try {
      final Broadcast sent = await widget.api.sendBroadcast(
        audience: audience,
        title: _title.text,
        body: _body.text,
      );
      if (!mounted) return;
      setState(() {
        _error = '';
        _done = 'اتبعتت لـ${sent.audience.label} · ${sent.recipients} صندوق.';
        _title.clear();
        _body.clear();
        _sent = widget.api.broadcasts();
      });
    } on StateError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on ArgumentError catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'اكتب العنوان والنص.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('رسالة لمجموعة واحدة بس',
                style: AppText.label(t, size: 13.5)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final BroadcastAudience a in BroadcastAudience.values)
                  ChoiceChip(
                    key: Key('broadcast-audience-${a.name}'),
                    label: Text(a.label),
                    selected: _audience == a,
                    onSelected: (_) => setState(() => _audience = a),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            AppTextField(
              key: const Key('broadcast-title'),
              controller: _title,
              label: 'العنوان',
            ),
            const SizedBox(height: 8),
            AppTextField(
              key: const Key('broadcast-body'),
              controller: _body,
              label: 'الرسالة',
            ),
            const SizedBox(height: 10),
            AppButton(
              key: const Key('broadcast-send'),
              label: 'ابعت',
              arrow: false,
              expand: false,
              onPressed: _send,
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error,
                    key: const Key('broadcast-error'),
                    style: AppText.meta(t, size: 13).copyWith(color: t.danger)),
              ),
            if (_done.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_done,
                    key: const Key('broadcast-done'),
                    style: AppText.meta(t, size: 13).copyWith(color: t.action)),
              ),
            FutureBuilder<List<Broadcast>>(
              future: _sent,
              builder: (BuildContext context,
                  AsyncSnapshot<List<Broadcast>> snap) {
                final List<Broadcast>? rows = snap.data;
                if (rows == null || rows.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Divider(height: 20, color: t.border),
                    Text('اللي اتبعت', style: AppText.meta(t, size: 13)),
                    for (final Broadcast b in rows)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${b.title} · ${b.audience.label} · ${b.recipients} صندوق',
                          style: AppText.meta(t, size: 13),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
