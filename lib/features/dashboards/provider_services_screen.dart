import 'package:flutter/material.dart';

import '../../data/training/coach_services_store.dart';
import '../../models/coach_session.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// What the coach sells: the list of offers a member sees on his page and books
/// from.
///
/// One list, one place to write it. The public profile and the booking flow
/// both read what is saved here, so a price cannot exist in two places and
/// drift; and a service that would confuse a member is refused where he typed
/// it, with the reason, rather than saved and discovered later.
class ProviderServicesScreen extends StatefulWidget {
  const ProviderServicesScreen({
    super.key,
    required this.providerId,
    this.store,
  });

  final String providerId;

  /// Injected in tests; the screen makes its own when this is null.
  final CoachServicesStore? store;

  @override
  State<ProviderServicesScreen> createState() => _ProviderServicesScreenState();
}

class _ProviderServicesScreenState extends State<ProviderServicesScreen> {
  late final CoachServicesStore _store =
      widget.store ?? PrefsCoachServicesStore();
  List<CoachSessionOffer> _offers = <CoachSessionOffer>[];
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<CoachSessionOffer> rows = await _store.offers(widget.providerId);
    if (!mounted) {
      return;
    }
    setState(() {
      _offers = rows;
      _ready = true;
    });
  }

  Future<void> _edit([CoachSessionOffer? existing]) async {
    final CoachSessionOffer? result = await showModalBottomSheet<CoachSessionOffer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext _) => _ServiceEditor(
        providerId: widget.providerId,
        existing: existing,
        nextId: 's-${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    final List<CoachSessionOffer> next = <CoachSessionOffer>[
      for (final CoachSessionOffer o in _offers)
        if (o.id != result.id) o,
      result,
    ];
    await _store.save(widget.providerId, next);
    if (mounted) {
      setState(() => _offers = next);
    }
  }

  Future<void> _remove(CoachSessionOffer offer) async {
    final List<CoachSessionOffer> next = <CoachSessionOffer>[
      for (final CoachSessionOffer o in _offers)
        if (o.id != offer.id) o,
    ];
    await _store.save(widget.providerId, next);
    if (mounted) {
      setState(() => _offers = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    const EdgeInsets pad = EdgeInsets.fromLTRB(16, 0, 16, 8);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          children: <Widget>[
            const ScreenHeader(
              title: 'خدماتي',
              subtitle: 'اللي بيظهر للاعب على صفحتك، وهو اللي بيشترك منه',
            ),
            if (!_ready)
              const Padding(
                padding: pad,
                child: SizedBox(
                    height: 40,
                    child: Center(child: CircularProgressIndicator())),
              )
            else ...<Widget>[
              if (_offers.isEmpty)
                Padding(
                  padding: pad,
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('لسه مفيش خدمات', style: AppText.title(t, size: 15)),
                        const SizedBox(height: 6),
                        Text(
                          'أول خدمة تكتبها هي اللي اللاعب هيشوفها على صفحتك. '
                          'حصة واحدة بسعرها، أو باقة بعدد حصص ومدة.',
                          style: AppText.meta(t, size: 13),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final CoachSessionOffer offer in _offers)
                  Padding(
                    padding: pad,
                    child: _ServiceRow(
                      key: Key('service-${offer.id}'),
                      offer: offer,
                      onEdit: () => _edit(offer),
                      onRemove: () => _remove(offer),
                    ),
                  ),
              Padding(
                padding: pad,
                child: AppButton(
                  key: const Key('service-add'),
                  label: 'أضف خدمة',
                  expand: true,
                  onPressed: () => _edit(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One service, as the coach wrote it.
class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    super.key,
    required this.offer,
    required this.onEdit,
    required this.onRemove,
  });

  final CoachSessionOffer offer;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool pack = offer.kind == SessionKind.pack;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  offer.title,
                  style: AppText.title(t, size: 15),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              // The price, in the coach's own numbers: total, and what a
              // single session comes out at when it is a pack.
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '${ltr('${offer.price}')} ج.م',
                    style: AppText.title(t, size: 15).copyWith(color: t.action),
                  ),
                  if (offer.sessions > 1)
                    Text(
                      '${ltr('${offer.perSession}')} ج.م للحصة',
                      style: AppText.caption(t, size: 11),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              // Emerald for the kind, in the list as in the editor. Gold is
              // reserved for what is premium, and a package is not.
              _Pill(
                text: pack ? 'باقة' : 'حصة واحدة',
                tone: pack ? t.action : t.textMuted,
              ),
              if (pack)
                _Pill(
                  text: offer.sessions == 1
                      ? 'حصة واحدة'
                      : '${ltr('${offer.sessions}')} حصص',
                  tone: t.textMuted,
                ),
              if (pack && offer.durationDays != null)
                _Pill(
                  text: '${ltr('${offer.durationDays}')} يوم',
                  tone: t.textMuted,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              AppButton(
                key: Key('service-edit-${offer.id}'),
                label: 'تعديل',
                tone: AppButtonTone.outline,
                expand: false,
                arrow: false,
                onPressed: onEdit,
              ),
              const SizedBox(width: 8),
              AppButton(
                key: Key('service-remove-${offer.id}'),
                label: 'امسح',
                tone: AppButtonTone.destructive,
                expand: false,
                arrow: false,
                onPressed: onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.tone});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        style: AppText.caption(t, size: 11).copyWith(color: tone),
      ),
    );
  }
}

/// The form a service is written in.
///
/// The rule is shown where the numbers are, not in a dialog after a save: the
/// coach sees what is wrong with the row while he is still typing it.
class _ServiceEditor extends StatefulWidget {
  const _ServiceEditor({
    required this.providerId,
    required this.existing,
    required this.nextId,
  });

  final String providerId;
  final CoachSessionOffer? existing;
  final String nextId;

  @override
  State<_ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends State<_ServiceEditor> {
  late final TextEditingController _title =
      TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _sessions = TextEditingController(
      text: '${widget.existing?.sessions ?? 1}');
  late final TextEditingController _price = TextEditingController(
      text: widget.existing == null ? '' : '${widget.existing!.price}');
  late final TextEditingController _days = TextEditingController(
      text: widget.existing?.durationDays?.toString() ?? '');
  late SessionKind _kind = widget.existing?.kind ?? SessionKind.single;
  String? _problem;

  @override
  void dispose() {
    _title.dispose();
    _sessions.dispose();
    _price.dispose();
    _days.dispose();
    super.dispose();
  }

  CoachSessionOffer get _offer => CoachSessionOffer(
        id: widget.existing?.id ?? widget.nextId,
        kind: _kind,
        title: _title.text.trim(),
        sessions: int.tryParse(_sessions.text.trim()) ?? 0,
        price: int.tryParse(_price.text.trim()) ?? 0,
        durationDays: int.tryParse(_days.text.trim()),
      );

  void _save() {
    final CoachSessionOffer offer = _offer;
    final String? problem = CoachServiceRules.problem(offer);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(offer);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: t.elevated,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: <Widget>[
              Text(
                widget.existing == null ? 'خدمة جديدة' : 'تعديل الخدمة',
                style: AppText.title(t, size: 16),
              ),
              const SizedBox(height: 12),
              AppTextField(
                key: const Key('service-title'),
                controller: _title,
                label: 'اسم الخدمة',
                hint: 'مثال: باقة 8 حصص',
                onChanged: (_) => setState(() => _problem = null),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final SessionKind kind in SessionKind.values)
                    ChoiceChip(
                      key: Key('service-kind-${kind.name}'),
                      label: Text(kind == SessionKind.single
                          ? 'حصة واحدة'
                          : 'باقة حصص'),
                      selected: _kind == kind,
                      // Emerald when chosen. The theme's second colour is the
                      // gold, and gold in this app means premium, so a chosen
                      // option wearing it would say something it does not mean.
                      selectedColor: t.action,
                      backgroundColor: t.surface,
                      side: BorderSide(
                        color: _kind == kind ? t.action : t.border,
                      ),
                      labelStyle: AppText.label(t, size: 13).copyWith(
                        color: _kind == kind ? t.onAction : t.text,
                      ),
                      onSelected: (_) => setState(() {
                        _kind = kind;
                        _problem = null;
                        if (kind == SessionKind.single) {
                          _sessions.text = '1';
                          _days.text = '';
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              AppTextField(
                key: const Key('service-sessions'),
                controller: _sessions,
                label: 'عدد الحصص',
                hint: '1',
                keyboardType: TextInputType.number,
                // The digits stay left-to-right, but they line up under the
                // label on the right: an Arabic form reads right to left, and
                // a number pinned to the far edge looks detached from its own
                // field.
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                onChanged: (_) => setState(() => _problem = null),
              ),
              const SizedBox(height: 12),
              AppTextField(
                key: const Key('service-price'),
                controller: _price,
                label: 'السعر الكلي (ج.م)',
                hint: 'مثال: 1200',
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                onChanged: (_) => setState(() => _problem = null),
              ),
              if (_kind == SessionKind.pack) ...<Widget>[
                const SizedBox(height: 12),
                AppTextField(
                  key: const Key('service-days'),
                  controller: _days,
                  label: 'مدة الباقة (يوم)',
                  hint: 'مثال: 30',
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                  onChanged: (_) => setState(() => _problem = null),
                ),
              ],
              if (_problem != null) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.error_outline, size: 16, color: t.danger),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _problem!,
                        key: const Key('service-problem'),
                        style: AppText.meta(t, size: 12)
                            .copyWith(color: t.danger),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                key: const Key('service-save'),
                label: 'احفظ',
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
