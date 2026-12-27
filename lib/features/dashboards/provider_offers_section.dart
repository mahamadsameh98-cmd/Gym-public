import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_offer.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'gym_offer_composer.dart';

/// The offers a provider writes for itself, whatever kind it is.
///
/// One widget for a gym, a coach and a nutrition specialist: the same record,
/// the same store, the same owner switches and the same countdown. Only the id
/// it is given changes.
class ProviderOffersSection extends StatefulWidget {
  const ProviderOffersSection({
    required this.api,
    required this.providerId,
    required this.enabled,
    this.pageNoun = 'صفحة الجيم',
    required this.pricesEnabled,
    required this.durationEnabled,
  });

  final ApiClient api;
  final String providerId;
  final bool enabled;

  /// What the provider's page is called in the copy: a gym has a gym page, a
  /// supplements provider has his own.
  final String pageNoun;

  /// The owner's switches for the two parts of an offer the provider may or may
  /// not be allowed to set. Off means the field is not shown at all.
  final bool pricesEnabled;
  final bool durationEnabled;

  @override
  State<ProviderOffersSection> createState() => ProviderOffersSectionState();
}

class ProviderOffersSectionState extends State<ProviderOffersSection> {
  late Future<List<GymOffer>> _offers =
      widget.api.providerOffers(widget.providerId);
  String? _error;

  /// A countdown that does not move is a decoration, so this rebuilds the list
  /// twice a minute while something is actually counting down. It runs only
  /// when a live offer exists: a provider with no offers, or only finished
  /// ones, has no clock and no timer.
  Timer? _tick;

  void _runClockIfNeeded(List<GymOffer> offers) {
    final bool live = offers
        .any((GymOffer o) => o.hasDuration && !o.isExpiredAt(DateTime.now()));
    if (live && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    } else if (!live && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _error = null;
      _offers = widget.api.providerOffers(widget.providerId);
    });
  }

  Future<void> _compose() async {
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheet) => GymOfferComposerSheet(
        api: widget.api,
        providerId: widget.providerId,
        pricesEnabled: widget.pricesEnabled,
        durationEnabled: widget.durationEnabled,
      ),
    );
    if (saved == true && mounted) {
      _reload();
    }
  }

  Future<void> _remove(GymOffer offer) async {
    try {
      await widget.api.removeProviderOffer(
        providerId: widget.providerId,
        offerId: offer.id,
      );
      if (mounted) _reload();
    } on Exception catch (e) {
      if (mounted) {
        setState(() => _error = e is ProfileFailure ? e.message : '$e');
      }
    }
  }

  /// One offer as the provider sees it: its prices, how long is left, and -
  /// when the time is up - the same offer faded, still here, still removable.
  Widget _offerTile(AppTokens t, GymOffer o) {
    final DateTime now = DateTime.now();
    final bool expired = o.isExpiredAt(now);
    final Duration left = o.remainingAt(now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: expired ? 0.55 : 1,
        child: Container(
          key: Key('gym-offer-${o.id}'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: AppRadius.cardAll,
            border: Border.all(color: t.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child:
                              Text(o.title, style: AppText.label(t, size: 13)),
                        ),
                        if (expired)
                          const Tag(label: 'خلص', tone: TagTone.neutral)
                        else if (o.hasDuration)
                          Tag(
                            label: _countdownLabel(left),
                            tone: TagTone.action,
                          ),
                      ],
                    ),
                    if (o.subtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(o.subtitle,
                            style: AppText.caption(t, size: 13)),
                      ),
                    if (o.hasPrices)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: <Widget>[
                            if (o.priceAfter > 0)
                              Text(
                                egp(o.priceAfter),
                                style: AppText.label(t, size: 13)
                                    .copyWith(color: t.text),
                              ),
                            if (o.priceBefore > 0) ...<Widget>[
                              const SizedBox(width: 8),
                              Text(
                                thousands(o.priceBefore),
                                style: AppText.caption(t, size: 13).copyWith(
                                  color: t.textMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (expired)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'العرض خلص ومش ظاهر للاعبين. لسه في القايمة لحد ما تشيله.',
                          style: AppText.caption(t, size: 13)
                              .copyWith(color: t.textMuted),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: Key('gym-offer-remove-${o.id}'),
                tooltip: 'شيل العرض',
                onPressed: () => _remove(o),
                icon: Icon(Icons.delete_outline, size: 18, color: t.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "فاضل 3 أيام و4 ساعات" - the largest two units, so it reads as time left
  /// rather than a number of minutes.
  String _countdownLabel(Duration left) {
    final int days = left.inDays;
    final int hours = left.inHours % 24;
    final int minutes = left.inMinutes % 60;
    if (days > 0) {
      final String d = countLabel(days, 'أيام', 'يوم', 'يومين');
      return hours > 0
          ? 'فاضل $d و${countLabel(hours, 'ساعات', 'ساعة', 'ساعتين')}'
          : 'فاضل $d';
    }
    if (hours > 0) {
      final String h = countLabel(hours, 'ساعات', 'ساعة', 'ساعتين');
      return minutes > 0
          ? 'فاضل $h و${countLabel(minutes, 'دقايق', 'دقيقة', 'دقيقتين')}'
          : 'فاضل $h';
    }
    return 'فاضل ${countLabel(minutes, 'دقايق', 'دقيقة', 'دقيقتين')}';
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    if (!widget.enabled) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<List<GymOffer>>(
      future: _offers,
      builder: (BuildContext context, AsyncSnapshot<List<GymOffer>> snap) {
        final List<GymOffer> offers = snap.data ?? const <GymOffer>[];
        _runClockIfNeeded(offers);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style:
                      AppText.caption(t, size: 13).copyWith(color: t.danger),
                ),
              ),
            if (offers.isEmpty && snap.connectionState == ConnectionState.done)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'لسه مفيش عرض مكتوب. أول عرض تكتبه هيظهر هنا على '
                  '${widget.pageNoun}، واللي بيشوفه العضو اللي يفتح الصفحة دي.',
                  style: AppText.caption(t, size: 13)
                      .copyWith(color: t.textMuted),
                ),
              ),
            for (final GymOffer o in offers) _offerTile(t, o),
            AppButton(
              key: const Key('gym-offer-compose'),
              label: 'ضيف عرض',
              tone: AppButtonTone.outline,
              arrow: false,
              height: 42,
              onPressed: _compose,
            ),
          ],
        );
      },
    );
  }
}
