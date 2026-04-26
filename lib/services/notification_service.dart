import 'package:flutter/material.dart';
import 'package:awesome_notifications/awesome_notifications.dart';
import '../main.dart';
import '../screens/verification_requests_screen.dart';
import '../screens/post_detail_screen.dart';
import '../services/post_service.dart';
import '../models/post_model.dart';

/// NotificationService menggunakan awesome_notifications
/// sesuai modul kuliah 10. Awesome Notifications
class NotificationService {
  static Future<void> initializeNotification() async {
    await AwesomeNotifications().initialize(
      null,
      [
        NotificationChannel(
          channelGroupKey: 'basic_channel_group',
          channelKey: 'basic_channel',
          channelName: 'Basic notifications',
          channelDescription: 'Notification channel for Lost & Found',
          defaultColor: const Color(0xFF5C6BC0),
          ledColor: Colors.white,
          importance: NotificationImportance.Max,
          channelShowBadge: true,
          playSound: true,
          criticalAlerts: true,
        )
      ],
      channelGroups: [
        NotificationChannelGroup(
          channelGroupKey: 'basic_channel_group',
          channelGroupName: 'Basic notifications group',
        )
      ],
      debug: true,
    );

    // Request notification permissions
    await AwesomeNotifications().isNotificationAllowed().then(
      (isAllowed) {
        if (!isAllowed) {
          AwesomeNotifications().requestPermissionToSendNotifications();
        }
      },
    );

    // Set notification listeners
    await AwesomeNotifications().setListeners(
      onActionReceivedMethod: _onActionReceivedMethod,
      onNotificationCreatedMethod: _onNotificationCreateMethod,
      onNotificationDisplayedMethod: _onNotificationDisplayedMethod,
      onDismissActionReceivedMethod: _onDismissActionReceivedMethod,
    );
  }

  // Listeners
  static Future<void> _onNotificationCreateMethod(
    ReceivedNotification receivedNotification,
  ) async {
    debugPrint('Notification created: ${receivedNotification.title}');
  }

  static Future<void> _onNotificationDisplayedMethod(
    ReceivedNotification receivedNotification,
  ) async {
    debugPrint('Notification displayed: ${receivedNotification.title}');
  }

  static Future<void> _onDismissActionReceivedMethod(
    ReceivedNotification receivedNotification,
  ) async {
    debugPrint('Notification dismissed: ${receivedNotification.title}');
  }

  static Future<void> _onActionReceivedMethod(
    ReceivedNotification receivedNotification,
  ) async {
    debugPrint('Notification action received: ${receivedNotification.title}');
    final payload = receivedNotification.payload;
    if (payload == null || payload.isEmpty) return;

    final route = payload['route'];
    final context = MyApp.navigatorKey.currentContext;
    if (context == null) return;

    if (route == 'verification_requests') {
      final postId = payload['postId'];
      final postItem = payload['postItem'];
      if (postId != null && postItem != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VerificationRequestsScreen(
              postId: postId,
              postItem: postItem,
            ),
          ),
        );
      }
    } else if (route == 'post_detail') {
      final postId = payload['postId'];
      if (postId != null && postId.isNotEmpty) {
        try {
          final doc = await PostService().getPostById(postId);
          if (doc.exists) {
            final post = PostModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
            if (context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PostDetailScreen(post: post),
                ),
              );
            }
          }
        } catch (e) {
          debugPrint('Error fetching post for notification: $e');
        }
      }
    }
  }

  /// Create a notification
  static Future<void> createNotification({
    required final int id,
    required final String title,
    required final String body,
    final String? summary,
    final Map<String, String>? payload,
    final ActionType actionType = ActionType.Default,
    final NotificationLayout notificationLayout = NotificationLayout.Default,
    final NotificationCategory? category,
    final String? bigPicture,
    final List<NotificationActionButton>? actionButtons,
    final bool scheduled = false,
    final Duration? interval,
  }) async {
    assert(!scheduled || (scheduled && interval != null));

    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: id,
        channelKey: 'basic_channel',
        title: title,
        body: body,
        actionType: actionType,
        notificationLayout: notificationLayout,
        summary: summary,
        category: category,
        payload: payload,
        bigPicture: bigPicture,
      ),
      actionButtons: actionButtons,
      schedule: scheduled
          ? NotificationInterval(
              interval: interval,
              timeZone:
                  await AwesomeNotifications().getLocalTimeZoneIdentifier(),
              preciseAlarm: true,
            )
          : null,
    );
  }
}
