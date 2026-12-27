import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../models/app_notice.dart';

/// What shows a notice on the device itself.
///
/// One method, so a real push sender can be attached later in one place: the
/// dispatcher hands it the same payload it hands the local channel today.
abstract class DeviceNotifier {
  Future<void> show({required String id, required String title, required String body});
}

/// A notifier that does nothing, for tests and for a device that cannot notify.
class NoopDeviceNotifier implements DeviceNotifier {
  @override
  Future<void> show({required String id, required String title, required String body}) async {}
}

/// Local notifications through the platform, with the device's default sound.
///
/// There is no server, so nothing is pushed: the app itself raises the
/// notification when it writes the notice. When a backend exists, the remote
/// sender is added beside this one in [NoticeDispatcher], and the payload is
/// the same.
class LocalDeviceNotifier implements DeviceNotifier {
  LocalDeviceNotifier();

  static const String _channelId = 'gymreach_notices';
  static const String _channelName = 'إشعارات';
  static const String _channelDescription =
      'إشعارات الاشتراكات والعروض ونقاط الجيم.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  int _sequence = 0;

  Future<void> _init() async {
    if (_ready) {
      return;
    }
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
    );
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      ),
    );
    await androidPlugin?.requestNotificationsPermission();
    _ready = true;
  }

  @override
  Future<void> show({
    required String id,
    required String title,
    required String body,
  }) async {
    try {
      await _init();
      _sequence++;
      await _plugin.show(
        id: _sequence,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            // No sound file is named: the device's default sound plays.
          ),
          iOS: DarwinNotificationDetails(presentSound: true),
        ),
        payload: id,
      );
    } on Exception {
      // A device that refuses notifications must not fail the action that
      // wrote the notice: the inbox row is the record, this is the alert.
    }
  }
}

/// One way in for every notice the app raises.
///
/// Today it delivers locally. A remote sender attaches here later, receiving
/// the same payload, and nothing that raises a notice has to change.
class NoticeDispatcher {
  NoticeDispatcher({DeviceNotifier? local, this.remote})
      : local = local ?? NoopDeviceNotifier();

  final DeviceNotifier local;

  /// A server-side sender, once there is a server to send from. Null today.
  final DeviceNotifier? remote;

  Future<void> dispatch(AppNotice notice) async {
    await local.show(id: notice.id, title: notice.title, body: notice.body);
    final DeviceNotifier? far = remote;
    if (far != null) {
      await far.show(id: notice.id, title: notice.title, body: notice.body);
    }
  }
}
