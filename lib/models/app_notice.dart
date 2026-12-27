/// Local inbox scopes. Server-side authorization is required before any
/// production client may request another account or provider's inbox.
enum NoticeRole { member, gym, coach, nutritionist, admin }

class NoticeScope {
  const NoticeScope(this.role, this.id);
  final NoticeRole role;
  final String id;
  String get key => '${role.name}:$id';
}

class AppNotice {
  const AppNotice(
      {required this.id,
      required this.title,
      required this.body,
      required this.at,
      this.read = false,
      this.gymId});

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final bool read;

  /// The gym this notice is about, when tapping it should open that gym. A
  /// notice with no gym is a notice with nowhere to go, and the inbox does not
  /// pretend otherwise.
  final String? gymId;

  AppNotice asRead() => AppNotice(
      id: id, title: title, body: body, at: at, read: true, gymId: gymId);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'body': body,
        'at': at.toIso8601String(),
        'read': read,
        if (gymId != null) 'gymId': gymId,
      };

  factory AppNotice.fromJson(Map<String, dynamic> data) => AppNotice(
        id: data['id'] as String,
        title: data['title'] as String,
        body: data['body'] as String,
        at: DateTime.parse(data['at'] as String),
        read: data['read'] == true,
        gymId: data['gymId'] is String ? data['gymId'] as String : null,
      );
}
