/// The tabs a gym's dashboard can show.
///
/// Which of them a given gym sees is the platform's setting, not the gym's: an
/// owner or a super admin turns a tab on for that gym. The enum is the whole
/// list; the setting decides the row.
library;

import 'package:flutter/material.dart';

import '../theme/gym_icons.dart';

enum GymDashTab {
  home('الرئيسية', GymIcons.home),
  team('الفريق', GymIcons.person),
  clients('العملاء', GymIcons.person),
  subscriptions('الاشتراكات', GymIcons.ticket),
  offers('العروض', GymIcons.flame),
  scan('سكان', GymIcons.qr),
  profile('البروفايل', GymIcons.card),
  revenue('الإيرادات', GymIcons.chart);

  const GymDashTab(this.label, this.icon);

  final String label;
  final GymIconData icon;

  /// The order the row is drawn in, whatever the setting turns on.
  static const List<GymDashTab> order = <GymDashTab>[
    GymDashTab.home,
    GymDashTab.team,
    GymDashTab.clients,
    GymDashTab.subscriptions,
    GymDashTab.offers,
    GymDashTab.scan,
    GymDashTab.profile,
    GymDashTab.revenue,
  ];
}

/// The platform's answer for one gym: which tabs are on.
///
/// A tab the platform has not decided yet is on for the default row, so a gym
/// that nobody has configured still gets a usable dashboard rather than an
/// empty one.
class GymDashTabSettings {
  const GymDashTabSettings({required this.enabled, this.decidedBy = ''});

  final Set<GymDashTab> enabled;

  /// Who set it: «المالك» or «الإدارة». Shown so the gym knows why a tab is
  /// missing rather than assuming a bug.
  final String decidedBy;

  bool shows(GymDashTab tab) => enabled.contains(tab);

  /// Everything, which is what a gym sees until the platform says otherwise.
  static const GymDashTabSettings all = GymDashTabSettings(
    enabled: <GymDashTab>{
      GymDashTab.home,
      GymDashTab.team,
      GymDashTab.clients,
      GymDashTab.subscriptions,
      GymDashTab.offers,
      GymDashTab.scan,
      GymDashTab.profile,
      GymDashTab.revenue,
    },
    decidedBy: 'الإدارة',
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enabled': <String>[for (final GymDashTab t in enabled) t.name],
        'decidedBy': decidedBy,
      };

  static GymDashTabSettings fromJson(Object? json) {
    if (json is! Map) {
      return all;
    }
    final Object? list = json['enabled'];
    final Object? by = json['decidedBy'];
    if (list is! List) {
      return all;
    }
    final Set<GymDashTab> tabs = <GymDashTab>{
      for (final Object? name in list)
        for (final GymDashTab t in GymDashTab.values)
          if (t.name == name) t,
    };
    return GymDashTabSettings(
      enabled: tabs,
      decidedBy: by is String ? by : 'الإدارة',
    );
  }
}
