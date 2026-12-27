/// Who wrote a message in the platform's thread with one gym.
enum ChatSide { owner, gym }

/// One message between the platform owner and one gym.
class PlatformChatMessage {
  const PlatformChatMessage({
    required this.id,
    required this.gymId,
    required this.side,
    required this.body,
    required this.at,
  });

  final String id;
  final String gymId;
  final ChatSide side;

  /// Decrypted for the reader. What is stored on the device is the cipher's
  /// output, never this.
  final String body;
  final DateTime at;
}
