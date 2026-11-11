import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../firebase_options.dart';
import '../router/app_router.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode) {
      debugPrint('FCM Background message: ${message.messageId}');
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('FCM Background error: $e');
    }
  }
}

final fcmNotificationServiceProvider = Provider<FCMNotificationService>((ref) {
  final service = FCMNotificationService(ref);
  service.initialize();
  return service;
});

class FCMNotificationService {
  final Ref _ref;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  FCMNotificationService(this._ref);

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      if (!kIsWeb) {
        FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

        // Setup Local Notifications for Foreground display on Android/iOS
        const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
        const initSettings = InitializationSettings(
          android: androidSettings,
          iOS: DarwinInitializationSettings(),
        );

        await _localNotifications.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: (response) {
            if (response.payload != null) {
              try {
                final data = jsonDecode(response.payload!) as Map<String, dynamic>;
                _handleNotificationNavigation(data);
              } catch (e) {
                if (kDebugMode) debugPrint('Error decoding notification payload: $e');
              }
            }
          },
        );

        // Create Android Notification Channel
        const androidChannel = AndroidNotificationChannel(
          'plaza_high_importance_channel',
          'Plaza Alerts & Messages',
          description: 'Notifications for new chat messages, offers, and verification updates.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );

        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        if (androidPlugin != null) {
          await androidPlugin.createNotificationChannel(androidChannel);
        }
      }

      // Request Permission
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // Get Token
        final token = await messaging.getToken();
        if (token != null) {
          await syncTokenToDatabase(token);
        }

        // Listen for token refresh
        messaging.onTokenRefresh.listen((newToken) async {
          await syncTokenToDatabase(newToken);
        });

        // Listen for foreground messages
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          _showForegroundNotification(message);
        });

        // Listen for background-to-foreground notification clicks
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          _handleNotificationNavigation(message.data);
        });

        // Handle initial message when app opened from terminated state
        final initialMessage = await messaging.getInitialMessage();
        if (initialMessage != null) {
          _handleNotificationNavigation(initialMessage.data);
        }
      }

      _isInitialized = true;
      _listenForAuthChanges();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService initialization error: $e');
      }
    }
  }

  String? _cachedToken;

  void _listenForAuthChanges() {
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn || data.session?.user != null) {
        if (_cachedToken != null) {
          syncTokenToDatabase(_cachedToken!);
        } else if (!kIsWeb) {
          try {
            FirebaseMessaging.instance.getToken().then((tok) {
              if (tok != null) syncTokenToDatabase(tok);
            }).catchError((_) {});
          } catch (_) {}
        }
      }
    });
  }

  Future<void> syncTokenToDatabase(String token) async {
    _cachedToken = token;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        await Supabase.instance.client
            .from('profiles')
            .update({'fcm_token': token})
            .eq('id', user.id);
        if (kDebugMode) {
          debugPrint('FCM Token synced to Supabase profile: $token');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating FCM token in Supabase: $e');
      }
    }
  }

  void _showForegroundNotification(RemoteMessage message) {
    if (kIsWeb) return;
    final notification = message.notification;
    final data = message.data;

    if (notification != null) {
      _localNotifications.show(
        id: notification.hashCode,
        title: notification.title ?? 'Plaza Notification',
        body: notification.body ?? '',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'plaza_high_importance_channel',
            'Plaza Alerts & Messages',
            channelDescription: 'Notifications for new chat messages, offers, and verification updates.',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: jsonEncode(data),
      );
    }
  }

  void _handleNotificationNavigation(Map<String, dynamic> data) {
    final router = _ref.read(routerProvider);
    final type = data['type'] as String?;

    if (type == 'chat' || data.containsKey('chat_id')) {
      final chatId = data['chat_id'] as String?;
      if (chatId != null && chatId.isNotEmpty) {
        router.push('/chat/$chatId');
      } else {
        router.go('/chat');
      }
    } else if (type == 'offer') {
      final chatId = data['chat_id'] as String?;
      if (chatId != null && chatId.isNotEmpty) {
        router.push('/chat/$chatId');
      } else {
        router.go('/chat');
      }
    } else if (type == 'verification') {
      router.push('/verification');
    } else if (type == 'listing') {
      final listingId = data['listing_id'] as String?;
      final listingType = data['listing_type'] as String?;
      if (listingId != null && listingId.isNotEmpty) {
        if (listingType == 'marketplace') {
          router.push('/marketplace/$listingId');
        } else {
          router.push('/listing/$listingId');
        }
      }
    } else {
      router.push('/notifications');
    }
  }
}
