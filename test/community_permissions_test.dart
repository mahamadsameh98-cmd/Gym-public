import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/community_group.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

const owner = 'member@example.com';
final nope = isA<GroupNotice>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  test(
      'platform group requests, moderator permission, suspension and session scoping',
      () async {
    final api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set(owner);
    await api.setActiveAccount(owner);
    final id = await api.createCommunityGroup(
        'حديد', 'team', CommunityScope.platform, '');
    await api.setActiveAccount('one@example.com');
    final one = (await api.currentMember()).id;
    // Discovery is open to any signed-in member: a group nobody can find is a
    // group nobody can join. Premium is not what makes a group visible.
    expect((await api.communityGroups(search: 'حديد')).single.id, id);
    await expectLater(
        api.createCommunityGroup('عادي', 'team', CommunityScope.platform, ''),
        throwsA(nope));
    // And the request is his own document, not the owner's.
    await api.requestCommunityJoin(id);
    expect((await api.communityGroups()).single.join, GroupDecision.pending);
    expect((await api.communityGroups()).single.memberCount, 0);
    await expectLater(api.decideCommunityJoin(id, one, true), throwsA(nope));
    await OwnerRecord().set(owner);
    await api.setActiveAccount(owner);
    await api.decideCommunityJoin(id, one, true);
    await api.setCommunityModerator(id, one);
    await api.setActiveAccount('one@example.com');
    await api.editCommunityGroup(id, 'تمرين حديد', 'training');
    // Suspending a group is the platform owner's alone, so the refusal comes
    // from the owner gate before the group's own rules are reached.
    await expectLater(
        api.suspendCommunityGroup(id, true), throwsA(isA<StateError>()));
    await api.setActiveAccount('two@example.com');
    // A group that is not suspended is visible to every signed-in member, and
    // this one is not his: he can see it and ask, he is not in it.
    expect((await api.communityGroups()).single.join, GroupDecision.none);
    await OwnerRecord().set(owner);
    await api.setActiveAccount(owner);
    await api.suspendCommunityGroup(id, true);
    await api.setActiveAccount('one@example.com');
    expect(await api.communityGroups(), isEmpty);
    await expectLater(
        api.editCommunityGroup(id, 'تعديل', 'gym'), throwsA(nope));
  });
  test('gym manager needs explicit grant and cannot cross its assigned gym',
      () async {
    final api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set(owner);
    await api.setActiveAccount(owner);
    final invite = await api.inviteProvider(
      phone: '01012345678',
        name: 'مدير',
        email: 'gym@example.com',
        kind: ProviderKind.gym,
        placement: '');
    await api.setActiveAccount('gym@example.com');
    expect(await api.canCreateCommunityGroup(), isFalse);
    await expectLater(
        api.grantCommunityCreation(invite.providerId, 'iron-house'),
        throwsA(nope));
    await OwnerRecord().set(owner);
    await api.setActiveAccount(owner);
    await api.grantCommunityCreation(invite.providerId, 'iron-house');
    await api.setActiveAccount('gym@example.com');
    expect(await api.communityCreationScope(), 'iron-house');
    await expectLater(
        api.createCommunityGroup(
            'جيم تاني', 'gym', CommunityScope.gym, 'body-lab'),
        throwsA(nope));
    final id = await api.createCommunityGroup(
        'جروب الجيم', 'gym', CommunityScope.gym, 'iron-house');
    await api.setActiveAccount('client@example.com');
    api.grant(Grant.premium);
    expect(await api.communityGroups(), isEmpty);
    await api.createBooking(BookingRequest(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        planId: 'm',
        startDate: DateTime.now(),
        paymentMethod: PaymentMethod.atGym));
    expect((await api.communityGroups()).single.id, id);
    await OwnerRecord().set(owner);
    await api.setActiveAccount(owner);
    await api.grantCommunityCreation(invite.providerId, null);
    await api.setActiveAccount('gym@example.com');
    await expectLater(
        api.editCommunityGroup(id, 'مش مسموح', 'gym'), throwsA(nope));
    api.clearActiveAccount();
    await expectLater(
        api.createCommunityGroup(
            'مش مسجل', 'gym', CommunityScope.gym, 'iron-house'),
        throwsA(nope));
  });
}
