// The cancellation sentence says one thing: the member's own cancellation
// inside the window is refunded in full. It does not speak for the coach.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/coach_session.dart';

void main() {
  test('the rule is the member\'s cancellation and nothing else', () {
    const CoachPolicy policy = CoachPolicy();
    expect(policy.refundRule,
        'إلغاء قبل 24 ساعة من الحصة بيرجّع المبلغ كامل.');
    // No clause about the coach, in either of the two flags' states.
    for (final CoachPolicy p in <CoachPolicy>[
      const CoachPolicy(coachCancelRefunds: true),
      const CoachPolicy(coachCancelRefunds: false),
    ]) {
      expect(p.refundRule.contains('المدرب'), isFalse,
          reason: 'the sentence must not speak for the coach');
    }
  });
}
