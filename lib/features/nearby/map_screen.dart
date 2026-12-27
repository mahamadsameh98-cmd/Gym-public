import 'package:flutter/material.dart';

import '../../app_version.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../data/api_client.dart';
import '../../models/nearby.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The map: where he is, and the gyms and coaches that have a pin of their own.
///
/// Tiles are OpenStreetMap's, drawn by flutter_map, with the attribution the
/// tiles require on the map itself. Nothing here is billed and nothing talks to
/// Google. A place with no pin is left off rather than dropped somewhere
/// plausible: a marker in the wrong street is worse than no marker.
/// One place the map was opened for, from a page that already knows where it
/// is: a branch on the gym's profile. Without it the map opens on the member's
/// own position, which is the wrong answer when he has just tapped a branch in
/// another part of town.
class MapFocus {
  const MapFocus({required this.point, required this.label, this.detail = ''});

  final LatLng point;
  final String label;
  final String detail;
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.api, this.focus});

  final ApiClient api;

  /// The place the map was opened for. The nearby pins stay: they are still
  /// true, and a member who came to see one branch may find another he wants.
  final MapFocus? focus;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late Future<NearbyResult> _nearby = widget.api.nearby();
  late Future<LocationConsent> _consent = widget.api.locationConsent();
  final MapController _map = MapController();
  bool _busy = false;
  String _error = '';
  NearbyItem? _selected;

  /// The card asking for a location is dismissible: he may want to pan the map
  /// and read it before he decides, and a panel he cannot close is in the way.
  bool _askHidden = false;

  /// What the tile server is told about us: the app, the package and the
  /// version, which is the distinct and stable identifier the tiles' policy
  /// asks for. No address and no number: a contact is optional there, and
  /// nobody's personal address belongs in a header sent to a third party on
  /// every map load.
  static const String _tileUserAgent =
      // The version comes from the build, not from a literal: a typed one
      // said 2.0.92 on a build that was 2.0.93.
      'FormaRadar/$appVersion (com.gymreach.gym_reach)';

  /// Cairo, only as the place the map opens on before it knows where he is.
  static const LatLng _cairo = LatLng(30.0444, 31.2357);

  Future<void> _enable() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    final ({double lat, double lng})? fix =
        await widget.api.setMemberLocationFromDevice();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (fix == null) {
        _error = 'مقدرناش نجيب موقعك. اتأكد إن الموقع مفتوح وإنك سامح للتطبيق.';
      } else {
        _nearby = widget.api.nearby();
        _consent = widget.api.locationConsent();
        _map.move(LatLng(fix.lat, fix.lng), 14);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Object?>>(
          future: Future.wait<Object?>(<Future<Object?>>[_nearby, _consent]),
          builder:
              (BuildContext context, AsyncSnapshot<List<Object?>> snap) {
            final NearbyResult? nearby = snap.data?[0] as NearbyResult?;
            final LocationConsent? consent =
                snap.data?[1] as LocationConsent?;
            return Column(
              children: <Widget>[
                const ScreenHeader(
                  title: 'الخريطة',
                  subtitle: 'الجيمات والمدربين اللي عندهم مكان مسجل',
                ),
                Expanded(
                  child: nearby == null || consent == null
                      ? Center(child: CircularProgressIndicator(color: t.action))
                      : Stack(
                          children: <Widget>[
                            FlutterMap(
                              mapController: _map,
                              options: MapOptions(
                                initialCenter: widget.focus?.point ??
                                    (consent.hasPosition
                                        ? LatLng(consent.lat!, consent.lng!)
                                        : _cairo),
                                // A branch is a building, not a district: the
                                // map opens close enough to see the street it
                                // is on rather than the ring road near it.
                                initialZoom: widget.focus != null
                                    ? 16
                                    : (consent.hasPosition ? 13 : 11),
                                minZoom: 4,
                                maxZoom: 18,
                                onTap: (_, __) =>
                                    setState(() => _selected = null),
                              ),
                              children: <Widget>[
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  // The tiles' policy asks who is asking: an
                                  // app name and an address they can reach if
                                  // our traffic ever misbehaves. Without it the
                                  // map can be throttled or blocked, which
                                  // would look like our bug on his phone.
                                  userAgentPackageName:
                                      'com.gymreach.gym_reach',
                                  tileProvider: NetworkTileProvider(
                                    headers: <String, String>{
                                      'User-Agent': _tileUserAgent,
                                    },
                                  ),
                                  maxNativeZoom: 19,
                                ),
                                MarkerLayer(markers: <Marker>[
                                  if (widget.focus != null)
                                    Marker(
                                      point: widget.focus!.point,
                                      width: 38,
                                      height: 38,
                                      child: Container(
                                        key: const Key('map-focus-pin'),
                                        decoration: BoxDecoration(
                                          color: t.action,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: t.surface, width: 2),
                                        ),
                                        child: GymIcon(GymIcons.pin,
                                            size: 18, color: t.surface),
                                      ),
                                    ),
                                  if (consent.hasPosition)
                                    Marker(
                                      point: LatLng(
                                          consent.lat!, consent.lng!),
                                      width: 22,
                                      height: 22,
                                      child: _pin(t, mine: true),
                                    ),
                                  for (final NearbyItem item in nearby.items)
                                    if (item.hasPin)
                                      Marker(
                                        point: LatLng(item.lat!, item.lng!),
                                        width: 34,
                                        height: 34,
                                        child: GestureDetector(
                                          key: Key('map-pin-${item.id}'),
                                          onTap: () => setState(
                                              () => _selected = item),
                                          child: _pin(t, mine: false),
                                        ),
                                      ),
                                ]),
                                // The credit the tiles ask for, said in words
                                // on the map itself: a collapsed info button
                                // is not the attribution the licence means.
                                const Align(
                                  alignment: Alignment.bottomLeft,
                                  child: Padding(
                                    padding: EdgeInsets.all(4),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                          color: Colors.white70),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 2),
                                        child: Text(
                                          '© OpenStreetMap contributors',
                                          key: Key('map-attribution'),
                                          textDirection: TextDirection.ltr,
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.black87),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (widget.focus != null)
                              Positioned(
                                left: 16,
                                right: 16,
                                top: 8,
                                child: SurfaceCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(widget.focus!.label,
                                          key: const Key('map-focus-label'),
                                          style: AppText.h2(t, size: 15)),
                                      if (widget.focus!.detail.isNotEmpty) ...<
                                          Widget>[
                                        const SizedBox(height: 2),
                                        Text(widget.focus!.detail,
                                            style: AppText.meta(t, size: 13)),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            if (!consent.hasPosition &&
                                !_askHidden &&
                                widget.focus == null)
                              Positioned(
                                left: 16,
                                right: 16,
                                top: 8,
                                child: SurfaceCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              'إحنا مش عارفين إنت فين، فالخريطة مفتوحة على القاهرة. '
                                              'لو سمحت لنا بالموقع، نوريك اللي جنبك.',
                                              key: const Key('map-unlocated-note'),
                                              style: AppText.meta(t, size: 13),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          InkWell(
                                            key: const Key('map-ask-close'),
                                            onTap: () => setState(
                                                () => _askHidden = true),
                                            child: Padding(
                                              padding: const EdgeInsets.all(2),
                                              child: Icon(Icons.close,
                                                  size: 16,
                                                  color: t.textMuted),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      AppButton(
                                        key: const Key('map-enable'),
                                        label: _busy
                                            ? 'بنجيب موقعك…'
                                            : 'استخدم موقعي الحالي',
                                        arrow: false,
                                        expand: false,
                                        onPressed: _busy ? null : _enable,
                                      ),
                                      if (_error.isNotEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 8),
                                          child: Text(_error,
                                              key: const Key('map-error'),
                                              style: AppText.meta(t, size: 13)
                                                  .copyWith(color: t.danger)),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_selected != null)
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: 16,
                                child: _card(t, _selected!),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pin(AppTokens t, {required bool mine}) => Container(
        decoration: BoxDecoration(
          color: mine ? t.action : t.surface,
          shape: BoxShape.circle,
          border: Border.all(color: mine ? t.surface : t.action, width: 2),
        ),
        child: mine
            ? Icon(Icons.my_location, size: 16, color: t.surface)
            : GymIcon(GymIcons.pin, size: 16, color: t.action),
      );

  Widget _card(AppTokens t, NearbyItem item) => SurfaceCard(
        key: Key('map-card-${item.id}'),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(item.name, style: AppText.h2(t, size: 15)),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Tag(
                          label: item.kind == NearbyKind.gym ? 'جيم' : 'مدرب',
                          tone: TagTone.neutral),
                      const SizedBox(width: 6),
                      if (item.distanceKm != null)
                        Text('${item.distanceKm!.toStringAsFixed(1)} كم',
                            style: AppText.meta(t, size: 13)),
                    ],
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () => setState(() => _selected = null),
              child: Icon(Icons.close, size: 18, color: t.textMuted),
            ),
          ],
        ),
      );
}
