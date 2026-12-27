import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// One branch's permissions, under the gym's own.
///
/// A branch can only narrow: a capability the owner never opened to the gym is
/// not on this list at all, so nothing here can widen anything. The branch's
/// open/closed state is shown as its own fact, set apart from these switches.
class BranchPermissionsScreen extends StatefulWidget {
  const BranchPermissionsScreen({
    super.key,
    required this.api,
    required this.gymId,
    required this.branch,
    required this.gymGrants,
  });

  final ApiClient api;
  final String gymId;
  final GymBranch branch;

  /// The capabilities the gym itself has, in the order the owner lists them.
  final List<ProviderGrant> gymGrants;

  @override
  State<BranchPermissionsScreen> createState() =>
      _BranchPermissionsScreenState();
}

class _BranchPermissionsScreenState extends State<BranchPermissionsScreen> {
  late final TextEditingController _name =
      TextEditingController(text: widget.branch.name);
  late final TextEditingController _address =
      TextEditingController(text: widget.branch.address);
  late final TextEditingController _phone =
      TextEditingController(text: widget.branch.phone);
  final TextEditingController _equipmentField = TextEditingController();
  List<String> _equipment = const <String>[];
  bool _hasPlace = false;
  late bool _open = widget.branch.openNow;
  bool _toggling = false;
  bool _saving = false;
  bool _locating = false;
  bool _saved = false;
  String _detailsError = '';
  String _placeError = '';

  Future<void> _loadEquipment() async {
    final List<String> items =
        await widget.api.branchEquipment(widget.branch.id);
    if (!mounted) {
      return;
    }
    setState(() => _equipment = items);
  }

  Future<void> _saveDetails() async {
    if (_saving) {
      return;
    }
    setState(() {
      _saving = true;
      _detailsError = '';
      _saved = false;
    });
    try {
      await widget.api.updateBranch(
        branchId: widget.branch.id,
        name: _name.text,
        address: _address.text,
        phone: _phone.text,
      );
      if (!mounted) {
        return;
      }
      setState(() => _saved = true);
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _detailsError = e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  /// One fix from the device. A refused or empty fix keeps the old place and
  /// says so; a coordinate is never typed.
  Future<void> _useMyLocation() async {
    if (_locating) {
      return;
    }
    setState(() {
      _locating = true;
      _placeError = '';
    });
    final ({double lat, double lng})? fix =
        await widget.api.setBranchLocationFromDevice(widget.branch.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _locating = false;
      if (fix == null) {
        _placeError = _hasPlace
            ? 'مقدرناش نجيب موقعك دلوقتي، فمكان الفرع القديم زي ما هو.'
            : 'مقدرناش نجيب موقعك. اتأكد إن الموقع مفتوح وإنك سامح للتطبيق.';
      } else {
        _hasPlace = true;
      }
    });
  }

  Future<void> _toggleOpen(bool next) async {
    if (_toggling) {
      return;
    }
    setState(() => _toggling = true);
    try {
      await widget.api.setBranchOpen(
        gymId: widget.gymId,
        branchId: widget.branch.id,
        open: next,
      );
      if (mounted) {
        setState(() => _open = next);
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _detailsError = e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _toggling = false);
      }
    }
  }

  Future<void> _addEquipment() async {
    final String item = _equipmentField.text.trim();
    if (item.isEmpty) {
      return;
    }
    await widget.api.addBranchEquipment(widget.branch.id, item);
    _equipmentField.clear();
    await _loadEquipment();
  }

  Future<void> _removeEquipment(String item) async {
    await widget.api.removeBranchEquipment(widget.branch.id, item);
    await _loadEquipment();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _equipmentField.dispose();
    super.dispose();
  }

  final Map<String, bool> _allowed = <String, bool>{};
  bool _ready = false;
  final Set<String> _busy = <String>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _hasPlace = widget.branch.lat != null && widget.branch.lng != null;
    _loadEquipment();
    _load();
  }

  Future<void> _load() async {
    try {
      final Map<String, Map<String, bool>> all =
          await widget.api.branchGrants(widget.gymId);
      final Map<String, bool> rows = all[widget.branch.id] ?? <String, bool>{};
      if (!mounted) {
        return;
      }
      setState(() {
        for (final ProviderGrant g in widget.gymGrants) {
          _allowed[g.key] = rows[g.key] ?? true;
        }
        _ready = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _ready = true);
      }
    }
  }

  Future<void> _toggle(ProviderGrant grant, bool value) async {
    setState(() {
      _busy.add(grant.key);
      _error = null;
    });
    final bool before = _allowed[grant.key] ?? true;
    setState(() => _allowed[grant.key] = value);
    try {
      await widget.api.setBranchGrant(
        gymId: widget.gymId,
        branchId: widget.branch.id,
        grant: grant.key,
        enabled: value,
      );
    } on ProfileFailure catch (e) {
      if (mounted) {
        setState(() {
          _allowed[grant.key] = before;
          _error = e.message;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _allowed[grant.key] = before;
          _error = 'مقدرناش نحفظ صلاحية الفرع.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy.remove(grant.key));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool narrowed =
        _allowed.entries.any((MapEntry<String, bool> e) => !e.value);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          children: <Widget>[
            ScreenHeader(
              title: widget.branch.name,
              subtitle: 'صلاحيات الفرع',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SurfaceCard(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('حالة الفرع',
                              style: AppText.label(t, size: 13.5)),
                          const SizedBox(height: 3),
                          Text(
                            _open
                                ? 'الفرع فاتح للأعضاء. اقفله من هنا وهو يقفل عندهم على طول.'
                                : 'الفرع مقفول. افتحه من هنا وهو يرجع للأعضاء على طول.',
                            style: AppText.caption(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                    // The switch works here: the branch's own page is where the
                    // gym opens and closes it, and the member sees the change.
                    Switch(
                      key: const Key('branch-open-switch'),
                      value: _open,
                      activeThumbColor: Colors.white,
                      activeTrackColor: t.action,
                      onChanged: _toggling ? null : _toggleOpen,
                    ),
                  ],
                ),
              ),
            ),
            // The branch's own record, written by the gym: name, address,
            // phone, the place from the map, and the machines it lists.
            const SectionHeader(title: 'بيانات الفرع'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SurfaceCard(
                child: Column(
                  children: <Widget>[
                    TextField(
                      key: const Key('branch-name'),
                      controller: _name,
                      style: AppText.body(t, size: 14),
                      decoration: const InputDecoration(
                        labelText: 'اسم الفرع',
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      key: const Key('branch-address'),
                      controller: _address,
                      style: AppText.body(t, size: 14),
                      decoration: const InputDecoration(
                        labelText: 'العنوان',
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      key: const Key('branch-phone'),
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      // A number reads left to right even in a right-to-left
                      // form, so its groups keep the order they were written.
                      textDirection: TextDirection.ltr,
                      style: AppText.body(t, size: 14),
                      decoration: const InputDecoration(
                        labelText: 'رقم الفرع',
                        border: InputBorder.none,
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        key: const Key('branch-save'),
                        label: _saving ? 'بيتحفظ…' : 'احفظ البيانات',
                        arrow: false,
                        expand: false,
                        onPressed: _saving ? null : _saveDetails,
                      ),
                    ),
                    if (_saved)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('اتحفظ.',
                            key: const Key('branch-saved'),
                            style: AppText.meta(t, size: 13)
                                .copyWith(color: t.action)),
                      ),
                    if (_detailsError.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(_detailsError,
                            key: const Key('branch-error'),
                            style: AppText.meta(t, size: 13)
                                .copyWith(color: t.danger)),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('مكان الفرع', style: AppText.label(t, size: 13.5)),
                    const SizedBox(height: 4),
                    Text(
                      _hasPlace
                          ? 'المكان مسجل، والأعضاء بيلاقوا الفرع في «قريب منك».'
                          : 'سجّل مكان الفرع عشان يبان في «قريب منك».',
                      key: const Key('branch-place-state'),
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    AppButton(
                      key: const Key('branch-use-location'),
                      label: _locating ? 'بنجيب موقعك…' : 'استخدم موقعي الحالي',
                      arrow: false,
                      expand: false,
                      onPressed: _locating ? null : _useMyLocation,
                    ),
                    if (_placeError.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(_placeError,
                            key: const Key('branch-place-error'),
                            style: AppText.meta(t, size: 13)
                                .copyWith(color: t.danger)),
                      ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'الأجهزة'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (_equipment.isEmpty)
                      Text('لسه مفيش أجهزة مسجلة للفرع.',
                          key: const Key('branch-equipment-empty'),
                          style: AppText.meta(t, size: 13)),
                    for (final String item in _equipment)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(item,
                                  style: AppText.label(t, size: 13)),
                            ),
                            InkWell(
                              key: Key('branch-equipment-remove-$item'),
                              onTap: () => _removeEquipment(item),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Text('امسح',
                                    style: AppText.meta(t, size: 13)
                                        .copyWith(color: t.danger)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    TextField(
                      key: const Key('branch-equipment-field'),
                      controller: _equipmentField,
                      style: AppText.body(t, size: 14),
                      decoration: const InputDecoration(
                        labelText: 'اسم الجهاز',
                        border: InputBorder.none,
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        key: const Key('branch-equipment-add'),
                        label: 'أضف جهاز',
                        tone: AppButtonTone.outline,
                        arrow: false,
                        expand: false,
                        onPressed: _addEquipment,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text('الصلاحيات', style: AppText.h2(t, size: 15)),
                        const Spacer(),
                        Tag(
                          label: narrowed ? 'مقلّم' : 'زي الجيم',
                          tone: narrowed ? TagTone.neutral : TagTone.action,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الفرع يقدر يقلّم بس، مش يوسّع. اللي الجيم مش واخده من الإدارة مش موجود هنا أصلًا.',
                      style: AppText.caption(t, size: 13),
                    ),
                    if (_ready)
                      for (final ProviderGrant g in widget.gymGrants)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(g.label,
                                    style: AppText.body(t, size: 13.5)),
                              ),
                              Switch(
                                key: Key('branch-grant-${g.key}'),
                                value: _allowed[g.key] ?? true,
                                onChanged: _busy.contains(g.key)
                                    ? null
                                    : (bool v) => _toggle(g, v),
                              ),
                            ],
                          ),
                        ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(_error!,
                          style: AppText.caption(t, size: 13)
                              .copyWith(color: t.accent)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
