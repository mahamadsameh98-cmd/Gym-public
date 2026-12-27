/// A message thread between the member and one provider they are subscribed to.
///
/// Text only. Nothing about pricing goes in a thread: the price, the plan and
/// the cancellation rule live on the booking or the subscription, where the
/// member agreed to them. A thread is for the two people talking.
library;

/// Who wrote a message.
enum ChatParty { member, provider }

/// One message in a thread.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.from,
    required this.body,
    required this.sentAt,
    this.readAt,
    this.offerId,
  });

  final String id;
  final String threadId;
  final ChatParty from;
  final String body;
  final DateTime sentAt;

  /// When the other side opened the thread and saw this message. Null until
  /// then, which is what draws the single tick.
  final DateTime? readAt;

  /// Set when this message carries one of the gym's offers. The body is the
  /// offer as the member reads it; the id is what a screen would use to open
  /// the offer itself.
  final String? offerId;

  bool get isOffer => offerId != null;

  bool get isRead => readAt != null;
  bool get isMine => from == ChatParty.member;

  ChatMessage markedRead(DateTime at) => ChatMessage(
        id: id,
        threadId: threadId,
        from: from,
        body: body,
        sentAt: sentAt,
        readAt: readAt ?? at,
        offerId: offerId,
      );
}

/// Oldest first, newest last.
///
/// A thread reads downward in time whatever order the data layer hands back, so
/// the screen sorts on the timestamp rather than trusting list position.
List<ChatMessage> inThreadOrder(List<ChatMessage> messages) {
  final List<ChatMessage> sorted = List<ChatMessage>.of(messages);
  sorted.sort((ChatMessage a, ChatMessage b) => a.sentAt.compareTo(b.sentAt));
  return sorted;
}

/// A thread as the list shows it: who it is with, and what came last.
class ChatThread {
  const ChatThread({
    required this.id,
    required this.providerId,
    required this.providerName,
    required this.providerRole,
    required this.lastMessage,
    required this.lastAt,
    required this.unreadForMember,
  });

  final String id;
  final String providerId;
  final String providerName;

  /// مدرب or أخصائي تغذية, so the list says which relationship this is.
  final String providerRole;
  final String lastMessage;
  final DateTime lastAt;

  /// How many of the provider's messages the member has not opened yet.
  final int unreadForMember;

  ChatThread copyWith({int? unreadForMember}) => ChatThread(
        id: id,
        providerId: providerId,
        providerName: providerName,
        providerRole: providerRole,
        lastMessage: lastMessage,
        lastAt: lastAt,
        unreadForMember: unreadForMember ?? this.unreadForMember,
      );
}
