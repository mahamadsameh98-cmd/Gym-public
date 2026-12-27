// The member-to-gym chat opens with the subscription and closes with it, and
// the gym can write in it or send one of its offers.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/subscription_store.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/chat.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/models/member_subscription.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MockApiClient> _fresh({SubscriptionStore? subs}) async {
  final MockApiClient api = MockApiClient(
    latency: Duration.zero,
    subscriptionStore: subs,
  );
  await api.setActiveAccount('fresh5@example.com', name: 'عضو جديد');
  return api;
}

Future<void> _subscribe(MockApiClient api, String gymId, String branchId) async {
  await api.createBooking(BookingRequest(
    gymId: gymId,
    branchId: branchId,
    planId: 'm',
    startDate: DateTime.now(),
    paymentMethod: PaymentMethod.atGym,
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('no subscription, no thread with the gym', () async {
    final MockApiClient api = await _fresh();
    final List<ChatThread> threads = await api.chatThreads();
    expect(threads.where((ChatThread t) => t.id.startsWith('ch-gym-')), isEmpty);
    expect(
      () => api.sendChatMessage(threadId: 'ch-gym-iron-house', body: 'مرحبا'),
      throwsStateError,
    );
  });

  test('subscribing opens the thread, and the gym sees the member', () async {
    final MockApiClient api = await _fresh();
    await _subscribe(api, 'iron-house', 'iron-zamalek');

    final List<ChatThread> threads = await api.chatThreads();
    final ChatThread gymThread = threads.firstWhere(
      (ChatThread t) => t.id == 'ch-gym-iron-house',
      orElse: () => throw StateError('no gym thread after subscribing'),
    );
    expect(gymThread.providerRole, 'جيم');

    final List<ChatThread> inbox = await api.gymChatThreads('iron-house');
    expect(inbox, hasLength(1));
    expect(inbox.first.providerRole, 'عضو');
  });

  test('the gym writes, and its offer arrives as a message with the offer id',
      () async {
    final MockApiClient api = await _fresh();
    await _subscribe(api, 'iron-house', 'iron-zamalek');

    await api.sendGymChatMessage(
        threadId: 'ch-gym-iron-house', body: 'أهلاً بيك في الجيم');
    final List<ChatMessage> asMember =
        await api.chatMessages('ch-gym-iron-house');
    expect(asMember.map((ChatMessage m) => m.body), contains('أهلاً بيك في الجيم'));
    expect(asMember.last.from, ChatParty.provider);

    final GymOffer made = await api.createProviderOffer(
      providerId: 'iron-house',
      title: '3 شهور بسعر شهرين',
      subtitle: 'عرض الشتاء',
    );
    final String offerId = made.id;
    await api.sendGymOfferInChat(
        threadId: 'ch-gym-iron-house', offerId: offerId);
    final List<ChatMessage> after =
        await api.chatMessages('ch-gym-iron-house');
    expect(after.last.isOffer, isTrue);
    expect(after.last.offerId, offerId);
  });

  test('a membership that has ended closes the thread', () async {
    final MemorySubscriptionStore store = MemorySubscriptionStore();
    final MockApiClient api = await _fresh(subs: store);
    // A subscription that ran out last month: the member is not subscribed.
    await store.add(MemberSubscription(
      memberId: (await api.currentMember()).id,
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: DateTime.now().subtract(const Duration(days: 60)),
      endsAt: DateTime.now().subtract(const Duration(days: 30)),
    ));

    final List<ChatThread> threads = await api.chatThreads();
    expect(threads.where((ChatThread t) => t.id.startsWith('ch-gym-')), isEmpty);
    expect(await api.gymChatThreads('iron-house'), isEmpty);
    expect(
      () => api.gymChatMessages('ch-gym-iron-house'),
      throwsStateError,
    );
    expect(
      () => api.sendGymChatMessage(
          threadId: 'ch-gym-iron-house', body: 'لسه مشترك؟'),
      throwsStateError,
    );
  });

  test('a cancelled subscription closes it too', () async {
    final MemorySubscriptionStore store = MemorySubscriptionStore();
    final MockApiClient api = await _fresh(subs: store);
    await store.add(MemberSubscription(
      memberId: (await api.currentMember()).id,
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: DateTime.now().subtract(const Duration(days: 5)),
      endsAt: DateTime.now().add(const Duration(days: 25)),
      canceledAt: DateTime.now().subtract(const Duration(days: 1)),
    ));
    expect(
      (await api.chatThreads())
          .where((ChatThread t) => t.id.startsWith('ch-gym-')),
      isEmpty,
    );
  });
}
