import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/member_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/member.dart';

/// A member code is read out at reception. Two members holding one code is a
/// bug: the desk cannot tell who is standing there.
void main() {
  test('two accounts on one device never share a code', () async {
    final MemoryMemberStore store = MemoryMemberStore();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, memberStore: store);

    // Plant a record that already holds the exact code the next account would
    // get from its address. That is what a collision looks like.
    const String secondEmail = 'second@example.com';
    final int wouldBe = secondEmail.hashCode.abs() % 9000 + 1000;
    await store.write(
      'squatter@example.com',
      Member(
        id: 'm-squatter',
        name: 'ساكن',
        memberCode: 'GR-$wouldBe-01',
        homeGymId: '',
        joinedAt: DateTime.now(),
      ),
    );
    await api.setActiveAccount('squatter@example.com', name: 'ساكن');
    final Member squatter = await api.currentMember();

    // A second account whose own serial is taken must move to a free one.
    await api.setActiveAccount(secondEmail, name: 'تاني');
    final Member second = await api.currentMember();

    expect(second.memberCode, isNot(squatter.memberCode));

    // And every record on the device is distinct.
    final List<Member> all = await store.membersOnDevice();
    final Set<String> codes = <String>{for (final Member m in all) m.memberCode};
    expect(codes.length, all.length);
  });

  test('a stored duplicate is repaired when that account is opened', () async {
    final MemoryMemberStore store = MemoryMemberStore();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, memberStore: store);

    await api.setActiveAccount('one@example.com', name: 'واحد');
    final Member one = await api.currentMember();

    // Two records made before the fix, both holding the same code.
    await store.write(
      'two@example.com',
      Member(
        id: 'm-two',
        name: 'اتنين',
        memberCode: one.memberCode,
        homeGymId: '',
        joinedAt: DateTime.now(),
      ),
    );

    await api.setActiveAccount('two@example.com', name: 'اتنين');
    final Member repaired = await api.currentMember();
    expect(repaired.memberCode, isNot(one.memberCode));
    // The repair is written, not only held in memory.
    final Member? stored = await store.read('two@example.com');
    expect(stored!.memberCode, repaired.memberCode);
  });
}
