import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import '../../features/prestamos/domain/entities/asset_loan.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    tz.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(initSettings);
  }

  Future<void> requestPermission() async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {}
    try {
      await androidPlugin?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  Future<bool> scheduleNotification(AssetLoan loan) async {
    final scheduledDate = tz.TZDateTime.from(loan.returnDate, tz.local);

    if (scheduledDate.isBefore(tz.TZDateTime.now(tz.local))) return false;

    const androidDetails = AndroidNotificationDetails(
      'asset_loan_channel_alarm',
      'Alarmas de Devolución',
      channelDescription: 'Alarma de devolución de activos prestados',
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      fullScreenIntent: true,
      visibility: NotificationVisibility.public,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final notifId = loan.id.hashCode.abs() % 2147483647;

    try {
      await _plugin.zonedSchedule(
        notifId,
        '📦 Devolución Pendiente',
        '${loan.assetType.emoji} ${loan.assetType.label} de ${loan.userName} debe devolverse hoy.',
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      return true;
    } catch (e) {
      print('Error al programar alarma: $e');
      return false;
    }
  }

  Future<void> cancelNotification(String loanId) async {
    final notifId = loanId.hashCode.abs() % 2147483647;
    await _plugin.cancel(notifId);
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
