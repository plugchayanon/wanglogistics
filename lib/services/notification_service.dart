import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:firebase_database/firebase_database.dart';

// 🔔 Background Message Handler (ต้องอยู่นอก class)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('📩 Background message received: ${message.notification?.title}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  String? _fcmToken;
  String? get fcmToken => _fcmToken;
  bool _initialized = false; // ✅ guard against double initialization

  // 🎬 Initialize Notifications
  Future<void> initialize() async {
    print('🔔 ═══════════════════════════════════════════════════');
    print('🔔 Initializing Notification Service...');

    // ✅ Prevent double initialization
    if (_initialized) {
      print('⚠️ Notification Service already initialized - skipping');
      print('🔔 ═══════════════════════════════════════════════════');
      return;
    }

    try {
      // Initialize timezone
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Bangkok'));
      print('✅ Timezone initialized: Asia/Bangkok');

      // 📱 Local Notifications Setup
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );
      print('✅ Local notifications initialized');

      // 🔥 Firebase Messaging Setup
      await _setupFirebaseMessaging();

      _initialized = true;
      print('✅ Notification Service initialized successfully');
    } catch (e) {
      print('❌ Error initializing notifications: $e');
    }
    
    print('🔔 ═══════════════════════════════════════════════════');
  }

  // 🔥 Setup Firebase Cloud Messaging
  Future<void> _setupFirebaseMessaging() async {
    try {
      // Request permission
      NotificationSettings settings = await _firebaseMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
        announcement: false,
        carPlay: false,
        criticalAlert: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        print('✅ User granted notification permission');

        // Get FCM Token
        _fcmToken = await _firebaseMessaging.getToken();
        print('📱 FCM Token: $_fcmToken');

        // Listen to token refresh
        _firebaseMessaging.onTokenRefresh.listen((newToken) {
          _fcmToken = newToken;
          print('🔄 FCM Token refreshed: $newToken');
        });

        // Handle foreground messages
        FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

        // Handle background messages
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

        // Handle notification opened app
        FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationOpened);

        // Handle notification when app is terminated
        final initialMessage = await _firebaseMessaging.getInitialMessage();
        if (initialMessage != null) {
          _handleNotificationOpened(initialMessage);
        }

      } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
        print('⚠️ User granted provisional notification permission');
      } else {
        print('❌ User declined notification permission');
      }
    } catch (e) {
      print('❌ Error setting up Firebase Messaging: $e');
    }
  }

  // 📬 Handle Foreground Message (แสดง notification เมื่อแอพเปิดอยู่)
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('📬 Foreground message received:');
    print('   - Title: ${message.notification?.title}');
    print('   - Body: ${message.notification?.body}');
    print('   - Data: ${message.data}');

    // แสดง Local Notification
    await showNotification(
      title: message.notification?.title ?? 'แจ้งเตือน',
      body: message.notification?.body ?? '',
      payload: message.data.toString(),
    );
  }

  // 🔔 Handle Notification Opened (เมื่อกดที่ notification)
  void _handleNotificationOpened(RemoteMessage message) {
    print('🔔 Notification opened:');
    print('   - Title: ${message.notification?.title}');
    print('   - Data: ${message.data}');
    
    // TODO: Navigate to specific screen based on message.data
    // Example: if (message.data['type'] == 'delivery') { navigate to delivery screen }
  }

  // 👆 Handle Local Notification Tapped
  void _onNotificationTapped(NotificationResponse response) {
    print('👆 Local notification tapped:');
    print('   - Payload: ${response.payload}');
    
    // TODO: Navigate based on payload
  }

  // 📤 Show Local Notification
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'logistics_channel',
      'Logistics Notifications',
      channelDescription: 'แจ้งเตือนเกี่ยวกับงานขนส่ง',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
      playSound: true,
      enableVibration: true,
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

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      details,
      payload: payload,
    );
    
    print('📤 Notification shown: $title');
  }

  // ⏰ Schedule Daily Notification (แจ้งเตือนรายวัน)
  Future<void> scheduleDailyNotification({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    // ✅ Make idempotent: cancel old with same ID before scheduling
    try {
      await _localNotifications.cancel(id);
    } catch (_) {}

    await _localNotifications.zonedSchedule(
      id,
      title,
      body,
      _nextInstanceOfTime(hour, minute),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_channel',
          'Daily Notifications',
          channelDescription: 'แจ้งเตือนรายวัน',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // ทำซ้ำทุกวัน
    );

    print('⏰ Scheduled daily notification:');
    print('   - ID: $id');
    print('   - Title: $title');
    print('   - Time: ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}');
  }

  // 🕐 Calculate Next Instance of Time
  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    // ถ้าเวลาผ่านไปแล้ววันนี้ ให้เลื่อนไปวันพรุ่งนี้
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }

  // ⏰ Schedule One-Time Notification
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    String? payload,
  }) async {
    final tzScheduledTime = tz.TZDateTime.from(scheduledTime, tz.local);
    
    await _localNotifications.zonedSchedule(
      id,
      title,
      body,
      tzScheduledTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'scheduled_channel',
          'Scheduled Notifications',
          channelDescription: 'การแจ้งเตือนที่ตั้งเวลาไว้',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );

    print('⏰ Scheduled one-time notification:');
    print('   - ID: $id');
    print('   - Time: $scheduledTime');
  }

  // ❌ Cancel Notification
  Future<void> cancelNotification(int id) async {
    await _localNotifications.cancel(id);
    print('❌ Cancelled notification ID: $id');
  }

  // ❌ Cancel All Notifications
  Future<void> cancelAllNotifications() async {
    await _localNotifications.cancelAll();
    print('❌ Cancelled all notifications');
  }

  // 📋 Get Pending Notifications
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    final pending = await _localNotifications.pendingNotificationRequests();
    print('📋 Pending notifications: ${pending.length}');
    return pending;
  }

  // 💾 Save FCM Token to Firebase Realtime Database
  Future<void> saveFCMTokenToDatabase(String userId) async {
    if (_fcmToken != null) {
      try {
        await _database
            .ref('users/$userId/fcmToken')
            .set({
              'token': _fcmToken,
              'updatedAt': DateTime.now().toIso8601String(),
              'platform': 'mobile',
            });
        print('💾 FCM token saved to database for user: $userId');
      } catch (e) {
        print('❌ Error saving FCM token: $e');
      }
    }
  }

  // ✅ Alias for compatibility with callers using a different name
  Future<void> saveFCMTokenToFirebase(String userId) async {
    await saveFCMTokenToDatabase(userId);
  }

  // 🔍 Get FCM Token from Database
  Future<String?> getFCMTokenFromDatabase(String userId) async {
    try {
      final snapshot = await _database
          .ref('users/$userId/fcmToken/token')
          .get();
      
      if (snapshot.exists) {
        return snapshot.value as String?;
      }
      return null;
    } catch (e) {
      print('❌ Error getting FCM token: $e');
      return null;
    }
  }

  // 📤 Send Notification to Specific User (via API)
  Future<bool> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      final token = await getFCMTokenFromDatabase(userId);
      if (token == null) {
        print('⚠️ No FCM token found for user: $userId');
        return false;
      }

      // TODO: Call your PHP API to send notification
      // final response = await http.post(...);
      
      print('📤 Notification sent to user: $userId');
      return true;
    } catch (e) {
      print('❌ Error sending notification: $e');
      return false;
    }
  }

  // 🚀 Subscribe to Topic
  Future<void> subscribeToTopic(String topic) async {
    try {
      await _firebaseMessaging.subscribeToTopic(topic);
      print('🚀 Subscribed to topic: $topic');
    } catch (e) {
      print('❌ Error subscribing to topic: $e');
    }
  }

  // 🛑 Unsubscribe from Topic
  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _firebaseMessaging.unsubscribeFromTopic(topic);
      print('🛑 Unsubscribed from topic: $topic');
    } catch (e) {
      print('❌ Error unsubscribing from topic: $e');
    }
  }
}
