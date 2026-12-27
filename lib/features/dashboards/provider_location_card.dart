import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';

/// A provider's own location, which is what the nearby list ranks on.
///
/// The provider sets it for itself; the platform owner may set it too. Without
/// one there is no distance, and the nearby list says nothing rather than
/// guessing one.
class ProviderLocationCard extends StatefulWidget {
  const ProviderLocationCard({
    super.key,
    required this.api,
    required this.providerId,
  });

  final ApiClient api;
  final String providerId;

  @override
  State<ProviderLocationCard> createState() => _ProviderLocationCardState();
}

class _ProviderLocationCardState extends State<ProviderLocationCard> {
  bool _hasLocation = false;
  bool _busy = false;
  String _error = '';
  String _saved = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ({double lat, double lng})? pin =
        await widget.api.providerLocation(widget.providerId);
    if (!mounted) {
      return;
    }
    setState(() => _hasLocation = pin != null);
  }

  Future<void> _useMyLocation() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
      _saved = '';
    });
    final ({double lat, double lng})? fix =
        await widget.api.setProviderLocationFromDevice(widget.providerId);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (fix == null) {
        // Refused, the service is off, or no fix arrived: the old location
        // stays, and nothing is stored in its place.
        _error = _hasLocation
            ? 'مقدرناش نجيب موقعك دلوقتي، فمكانك القديم زي ما هو.'
            : 'مقدرناش نجيب موقعك. اتأكد إن الموقع مفتوح وإنك سامح بالتطبيق.';
      } else {
        _hasLocation = true;
        _saved = 'مكانك اتسجل.';
      }
    });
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
            Text('مكانك على الخريطة', style: AppText.label(t, size: 13.5)),
            const SizedBox(height: 4),
            Text(
              _hasLocation
                  ? 'مكانك مسجل، والأعضاء بيلاقوك في «قريب منك».'
                  : 'سجّل مكانك عشان الأعضاء يلاقوك في «قريب منك».',
              key: const Key('provider-location-state'),
              style: AppText.meta(t, size: 13),
            ),
            const SizedBox(height: 10),
            AppButton(
              key: const Key('provider-location-use-device'),
              label: _busy ? 'بنجيب موقعك…' : 'استخدم موقعي الحالي',
              arrow: false,
              expand: false,
              onPressed: _busy ? null : _useMyLocation,
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error,
                    key: const Key('provider-location-error'),
                    style: AppText.meta(t, size: 13)
                        .copyWith(color: t.danger)),
              ),
            if (_saved.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_saved,
                    key: const Key('provider-location-saved'),
                    style:
                        AppText.meta(t, size: 13).copyWith(color: t.action)),
              ),
          ],
        ),
      ),
    );
  }
}
