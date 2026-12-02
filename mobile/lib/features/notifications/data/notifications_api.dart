import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/app_notification.dart';

class NotificationsApi {
  NotificationsApi(this.client);
  final ApiClient client;

  Future<NotificationPage> list(String token, {String? before}) async {
    final path = Uri(
      path: '/notifications',
      queryParameters: {'limit': '20', 'before': ?before},
    ).toString();
    final value = await client.request('GET', path, token: token);
    try {
      return NotificationPage.fromJson(value);
    } on FormatException {
      throw const ApiException(
        'The backend returned invalid notification data.',
      );
    }
  }

  Future<int> unreadCount(String token) async {
    final value = await client.request(
      'GET',
      '/notifications/unread-count',
      token: token,
    );
    if (value is! Map<String, dynamic> ||
        value['count'] is! int ||
        (value['count'] as int) < 0) {
      throw const ApiException('The backend returned an invalid unread count.');
    }
    return value['count'] as int;
  }

  Future<void> markRead(String token, String id) async {
    await client.request('PATCH', '/notifications/$id/read', token: token);
  }

  Future<void> remove(String token, String id) async {
    await client.request('DELETE', '/notifications/$id', token: token);
  }
}
