import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../training/rest_timer.dart';

/// The phone's own alarm for the end of a rest.
///
/// A Dart timer stops when the app is suspended, so the ring cannot come from
/// the app being open. This hands the moment to the system: the phone rings at
/// that time whether the app is in front, in the background, or closed, and
/// with the screen locked.
class LocalRestAlarm implements RestAlarm {
  LocalRestAlarm({
    FlutterLocalNotificationsPlugin? plugin,
    this.channelId = defaultChannelId,
    this.channelName = 'مؤقت الراحة',
    this.channelDescription = 'بيرن لما وقت الراحة بين الجولات يخلص.',
    this.notificationId = 4401,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// One channel per kind of ring: a member who silences the rest timer has
  /// not asked to silence his water reminders.
  final String channelId;
  final String channelName;
  final String channelDescription;
  final int notificationId;

  static const String defaultChannelId = 'gymreach_rest';

  bool _ready = false;

  /// Whether the phone will actually ring. False when the member has not given
  /// the notification permission: the countdown still runs on the screen, and
  /// the card says it will not ring while the app is away.
  bool canRing = false;

  Future<void> _init() async {
    if (_ready) {
      return;
    }
    tzdata.initializeTimeZones();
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
      AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    final bool? granted = await androidPlugin?.requestNotificationsPermission();
    canRing = granted ?? true;
    _ready = true;
  }

  @override
  Future<void> schedule(DateTime when,
      {required String title, required String body}) async {
    try {
      await _init();
      await _plugin.zonedSchedule(
        id: notificationId,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            category: AndroidNotificationCategory.alarm,
          ),
          iOS: const DarwinNotificationDetails(presentSound: true),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      canRing = true;
    } on Object {
      // A phone that refuses notifications or exact alarms still gets a rest
      // timer on the screen; what it loses is the ring while the app is away.
      canRing = false;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _init();
      await _plugin.cancel(id: notificationId);
    } on Object {
      // Nothing scheduled, nothing to take back.
    }
  }
}
