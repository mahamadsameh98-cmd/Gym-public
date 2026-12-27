// Item 18: one dispatcher for every notice. Today it raises the device
// notification itself, with the default sound; a remote sender attaches to the
// same place later and receives the same payload.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/notifications/notice_dispatcher.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppNotice _notice() => AppNotice(
    id: 'n-1', title: 'عنوان', body: 'نص', at: DateTime(2026, 12, 13));

class _FakeNotifier implements DeviceNotifier {
  final List<String> ids = <String>[];
  final List<String> titles = <String>[];
  final List<String> bodies = <String>[];

  @override
  Future<void> show({
    required String id,
    required String title,
    required String body,
  }) async {
    ids.add(id);
    titles.add(title);
    bodies.add(body);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a notice reaches the device once, and a remote sender gets the same',
      () async {
    final _FakeNotifier local = _FakeNotifier();
    final _FakeNotifier remote = _FakeNotifier();
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      notices: NoticeDispatcher(local: local, remote: remote),
    );
    for (final String g in <String>['offers', 'prices', 'duration', 'expiring']) {
      await api.setProviderGrant(providerId: 'p-iron', grant: g, enabled: true);
    }
    await api.createProviderOffer(
      providerId: 'iron-house',
      title: 'أسبوع بسعر أقل',
      subtitle: 'لأول 20 مشترك',
      priceBefore: 2000,
      priceAfter: 1500,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );

    await api.sendOfferToExpiringMember(
        gymId: 'iron-house', memberId: 'GR-4821-77');

    expect(local.titles.single, 'عرض من أيرون هاوس');
    expect(local.bodies.single, contains('1,500'));
    expect(remote.titles.single, local.titles.single);
    expect(remote.ids.single, local.ids.single);
  });

  test('with no remote sender the local one still fires alone', () async {
    final _FakeNotifier local = _FakeNotifier();
    final NoticeDispatcher dispatcher = NoticeDispatcher(local: local);
    await dispatcher.dispatch(_notice());
    expect(local.titles, <String>['عنوان']);
  });
}
