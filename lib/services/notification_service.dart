import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/contact_model.dart';

class NotificationService {
  NotificationService();

  static const AndroidNotificationChannel _reminderChannel =
      AndroidNotificationChannel(
    'follow_up_reminders',
    'Follow-up reminders',
    description: 'Reminders for contact follow-ups and networking tasks.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) {
      _initialized = true;
      return;
    }

    tz.initializeTimeZones();
    await _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_reminderChannel);
    await androidPlugin?.requestNotificationsPermission();

    final iosPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    await iosPlugin?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    _initialized = true;
  }

  Future<void> syncScheduledReminders(Iterable<ContactModel> contacts) async {
    await initialize();
    if (!_initialized || kIsWeb) {
      return;
    }

    final activeIds = <int>{};
    final now = DateTime.now();

    for (final contact in contacts) {
      final reminderAt = contact.reminderAt;
      if (reminderAt == null || !reminderAt.isAfter(now)) {
        await cancelReminder(contact.id);
        continue;
      }

      final notificationId = _notificationIdFor(contact.id);
      activeIds.add(notificationId);
      await _plugin.zonedSchedule(
        notificationId,
        'Follow up with ${_displayNameFor(contact)}',
        _bodyFor(contact),
        tz.TZDateTime.from(reminderAt, tz.local),
        NotificationDetails(
          android: AndroidNotificationDetails(
            _reminderChannel.id,
            _reminderChannel.name,
            channelDescription: _reminderChannel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: contact.id,
      );
    }

    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if (!activeIds.contains(request.id)) {
        await _plugin.cancel(request.id);
      }
    }
  }

  Future<void> cancelReminder(String contactId) async {
    await initialize();
    if (!_initialized || kIsWeb) {
      return;
    }
    await _plugin.cancel(_notificationIdFor(contactId));
  }

  int _notificationIdFor(String contactId) {
    return contactId.hashCode & 0x7fffffff;
  }

  String _displayNameFor(ContactModel contact) {
    final name = contact.name.trim();
    if (name.isNotEmpty) {
      return name;
    }
    final company = contact.company.trim();
    return company.isNotEmpty ? company : 'your contact';
  }

  String _bodyFor(ContactModel contact) {
    final label = contact.reminderLabel.trim();
    if (label.isNotEmpty) {
      return label;
    }

    final company = contact.company.trim();
    if (company.isNotEmpty) {
      return 'Reach out and continue the conversation with $company.';
    }

    return 'Check in and continue the follow-up.';
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final timezoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }
  }
}
