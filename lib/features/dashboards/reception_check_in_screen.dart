import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class ReceptionCheckInScreen extends StatefulWidget {
  const ReceptionCheckInScreen(
      {super.key,
      required this.api,
      required this.gymId,
      required this.onCheckIn});
  final ApiClient api;
  final String gymId;
  final VoidCallback onCheckIn;

  @override
  State<ReceptionCheckInScreen> createState() => _ReceptionCheckInScreenState();
}

class _ReceptionCheckInScreenState extends State<ReceptionCheckInScreen> {
  final _phone = TextEditingController();
  List<DoorMember>? _rows;
  String? _message;
  bool _working = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_working) return;
    final query = _phone.text.trim();
    if (RegExp(r'[0-9\u0660-\u0669\u06F0-\u06F9]').allMatches(query).length <
        4) {
      setState(() {
        _rows = null;
        _message = 'اكتب 4 أرقام على الأقل من الموبايل.';
      });
      return;
    }
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      final rows = await widget.api.findDoorMembers(widget.gymId, query);
      if (mounted)
        setState(() {
          _rows = rows;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _message = 'البحث ماكملش. جرّب تاني.';
          _rows = null;
        });
    } finally {
      if (mounted)
        setState(() {
          _working = false;
        });
    }
  }

  Future<void> _check(DoorMember person) async {
    if (_working) return;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      final visit =
          await widget.api.receptionCheckIn(widget.gymId, person.bookingId);
      widget.onCheckIn();
      final rows =
          await widget.api.findDoorMembers(widget.gymId, _phone.text.trim());
      if (mounted)
        setState(() {
          _rows = rows;
          _message =
              'اتسجّل دخول ${person.name} الساعة ${clockTime(visit.startedAt)}.';
        });
    } on ProfileFailure catch (e) {
      if (mounted)
        setState(() {
          _message = e.message;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _message = 'مقدرناش نسجّل الدخول. جرّب تاني.';
        });
    } finally {
      if (mounted)
        setState(() {
          _working = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    final rows = _rows;
    const pad = EdgeInsets.fromLTRB(16, 4, 16, 8);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: ListView(children: <Widget>[
          const ScreenHeader(
              title: 'سجّل دخول بالموبايل',
              subtitle: 'دخول الاستقبال من غير كود'),
          Padding(
              padding: pad,
              child: SurfaceCard(
                  child: Column(children: <Widget>[
                AppTextField(
                    controller: _phone,
                    hint: '4 أرقام أو أكتر',
                    label: 'رقم موبايل العضو',
                    keyboardType: TextInputType.phone),
                const SizedBox(height: 12),
                AppButton(
                    label: 'دوّر',
                    onPressed: _working ? null : _search,
                    busy: _working),
              ]))),
          if (_message != null)
            Padding(
                padding: pad,
                child: SurfaceCard(
                    child: Text(_message!, style: AppText.body(t)))),
          if (rows != null && rows.isEmpty)
            Padding(
                padding: pad,
                child: SurfaceCard(
                    child: Text(
                        'مفيش عضو بالرقم ده عنده اشتراك في الجيم ده على الجهاز.',
                        style: AppText.body(t)))),
          if (rows != null)
            for (final person in rows)
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                        Text(person.name, style: AppText.h2(t, size: 17)),
                        const SizedBox(height: 5),
                        Text('آخر 4 أرقام: ${person.lastDigits}',
                            style: AppText.meta(t)),
                        const SizedBox(height: 5),
                        Text(person.status, style: AppText.body(t)),
                        if (person.canCheckIn) ...<Widget>[
                          const SizedBox(height: 10),
                          AppButton(
                              label: 'سجّل الدخول',
                              arrow: false,
                              onPressed:
                                  _working ? null : () => _check(person)),
                        ],
                      ]))),
        ])));
  }
}
