import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/platform_hit.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../gym_profile/gym_profile_screen.dart';
import 'provider_review_screen.dart';

class PlatformSearchScreen extends StatefulWidget {
  const PlatformSearchScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<PlatformSearchScreen> createState() => _PlatformSearchScreenState();
}

class _PlatformSearchScreenState extends State<PlatformSearchScreen> {
  final _input = TextEditingController();
  Future<List<PlatformHit>>? _result;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String _label(PlatformHitKind kind) => switch (kind) {
        PlatformHitKind.member => 'الأعضاء',
        PlatformHitKind.gym => 'الجيمات',
        PlatformHitKind.booking => 'الاشتراكات',
        PlatformHitKind.provider => 'مقدمو الخدمة',
      };

  Future<void> _open(PlatformHit hit) async {
    if (hit.kind == PlatformHitKind.gym && hit.gymId != null) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) =>
              GymProfileScreen(api: widget.api, gymId: hit.gymId!)));
      return;
    }
    if (hit.applicationId != null) {
      final admin = await widget.api.adminDashboard();
      if (!mounted) return;
      final item = admin.applications
          .where((a) => a.id == hit.applicationId)
          .firstOrNull;
      if (item != null) {
        await Navigator.of(context).push(MaterialPageRoute<bool>(
            builder: (_) =>
                ProviderReviewScreen(api: widget.api, application: item)));
        if (mounted) _search();
        return;
      }
    }
    if (!mounted) return;
    await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(hit.title),
              content: Text(hit.subtitle),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('قفل'))
              ],
            ));
  }

  void _search() => setState(() {
        _result = widget.api.searchPlatform(_input.text);
      });

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder<List<PlatformHit>>(
          future: _result,
          builder: (context, snap) => ListView(children: <Widget>[
            const ScreenHeader(
                title: 'بحث المنصة',
                subtitle: 'دور في السجلات الموجودة على الجهاز'),
            Padding(
                padding: const EdgeInsets.all(16),
                child: SurfaceCard(
                    child: Column(children: <Widget>[
                  AppTextField(
                      controller: _input,
                      label: 'اسم أو رقم',
                      hint: 'عضو، جيم، اشتراك أو مقدم خدمة'),
                  const SizedBox(height: 10),
                  AppButton(label: 'دوّر', onPressed: _search),
                ]))),
            if (_result != null && snap.connectionState != ConnectionState.done)
              Center(child: CircularProgressIndicator(color: t.action))
            else if (snap.hasError)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child:
                      Text('البحث ماكملش. جرّب تاني.', style: AppText.body(t)))
            else if (snap.data?.isEmpty == true)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('مفيش نتيجة. جرّب اسم أو رقم تاني.',
                      style: AppText.body(t)))
            else
              for (final kind in PlatformHitKind.values) ...<Widget>[
                if (snap.data?.any((hit) => hit.kind == kind) ?? false)
                  SectionHeader(title: _label(kind)),
                for (final hit in (snap.data ?? const <PlatformHit>[])
                    .where((hit) => hit.kind == kind))
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: SurfaceCard(
                        onTap: () => _open(hit),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(hit.title, style: AppText.h2(t, size: 16)),
                              const SizedBox(height: 4),
                              Text(hit.subtitle, style: AppText.meta(t)),
                            ]),
                      )),
              ],
          ]),
        )));
  }
}
