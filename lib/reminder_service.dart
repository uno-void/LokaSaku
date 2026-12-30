import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// 100% offline local daily reminder scheduler for Android.
class ReminderService {
  ReminderService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static const int _dailyReminderId = 101;

  static Future<void> _ensureInit() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    tz_data.initializeTimeZones();
    _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidSettings),
    );
    _initialized = true;
  }

  static void _configureLocalTimezone() {
    final offset = DateTime.now().timeZoneOffset;
    // Pick a timezone matching the device's current UTC offset (e.g. WIB +7 -> Etc/GMT-7).
    final hours = offset.inHours;
    if (offset.inMinutes % 60 == 0 && hours >= -12 && hours <= 14) {
      final etcName = hours == 0
          ? 'Etc/UTC'
          : (hours > 0 ? 'Etc/GMT-$hours' : 'Etc/GMT+${hours.abs()}');
      try {
        tz.setLocalLocation(tz.getLocation(etcName));
        return;
      } catch (_) {}
    }
    tz.setLocalLocation(tz.UTC);
  }

  static Future<bool> syncDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      await _ensureInit();
      if (!enabled) {
        await _plugin.cancel(id: _dailyReminderId);
        return true;
      }

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      if (granted == false) return false;

      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'lokasaku_daily',
          'Pengingat Harian',
          channelDescription: 'Pengingat offline untuk mencatat keuangan harian',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          subText: 'Pengingat Harian',
          color: Color(0xFF38BDF8),
          styleInformation: BigTextStyleInformation(
            'Luangkan 1 menit untuk mencatat pemasukan & pengeluaran hari ini agar saldo dan target tabunganmu tetap akurat.',
            contentTitle: 'Waktunya Catat Keuangan',
            summaryText: 'LokaSaku · Offline',
          ),
        ),
      );

      await _plugin.zonedSchedule(
        id: _dailyReminderId,
        title: 'Waktunya Catat Keuangan',
        body: 'Luangkan 1 menit untuk mencatat keuangan hari ini di LokaSaku.',
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
