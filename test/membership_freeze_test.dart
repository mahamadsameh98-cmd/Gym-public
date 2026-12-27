import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/membership_freeze.dart';

void main() {
  test('a gym without a cap offers no freeze and no label', () {
    expect(const FreezePolicy().offered, isFalse);
    expect(const FreezePolicy(maxDays: 0).offered, isFalse);
    expect(const FreezePolicy().label, '');
    expect(const FreezePolicy().reject(1), isNotNull);
  });
  test('a request from one day through the gym cap is accepted', () {
    const policy = FreezePolicy(maxDays: 7);
    expect(policy.reject(1), isNull);
    expect(policy.reject(7), isNull);
    expect(policy.reject(8), isNotNull);
    expect(policy.reject(0), isNotNull);
    expect(policy.reject(null), isNotNull);
  });
  test('the label uses the gym number with Arabic day grammar', () {
    expect(const FreezePolicy(maxDays: 1).label, 'تجميد العضوية حتى 1 يوم');
    expect(const FreezePolicy(maxDays: 2).label, 'تجميد العضوية حتى 2 يومين');
    expect(const FreezePolicy(maxDays: 7).label, 'تجميد العضوية حتى 7 أيام');
    expect(const FreezePolicy(maxDays: 14).label, 'تجميد العضوية حتى 14 يوم');
  });
}
