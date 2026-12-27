// A thread reads downward in time, whatever order the data layer hands back.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/chat.dart';

ChatMessage _msg(String id, int hour) => ChatMessage(
      id: id,
      threadId: 't',
      from: ChatParty.provider,
      body: id,
      sentAt: DateTime(2026, 12, 10, hour),
    );

void main() {
  test('an unsorted thread is ordered oldest first', () {
    final List<ChatMessage> unsorted = <ChatMessage>[
      _msg('c', 21),
      _msg('a', 17),
      _msg('d', 23),
      _msg('b', 19),
    ];
    final List<ChatMessage> ordered = inThreadOrder(unsorted);
    expect(ordered.map((ChatMessage m) => m.id).toList(), <String>[
      'a',
      'b',
      'c',
      'd',
    ]);
    // The caller's list is left alone.
    expect(unsorted.first.id, 'c');
  });
}
