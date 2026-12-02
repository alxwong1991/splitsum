import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/group_summary.dart';

class SummariesApi {
  SummariesApi(this.client);
  final ApiClient client;

  Future<GroupSummary> group(String token, String groupId) async {
    final Object? value;
    try {
      value = await client.request(
        'GET',
        '/groups/$groupId/summary',
        token: token,
      );
    } on ApiException catch (failure) {
      if (failure.status == 404) {
        throw const ApiException(
          'This group is unavailable or your access has changed.',
          status: 404,
        );
      }
      rethrow;
    }
    try {
      final summary = GroupSummary.fromJson(value);
      if (summary.groupId != groupId) {
        throw const FormatException('Invalid summary group.');
      }
      return summary;
    } on FormatException {
      throw const ApiException('The backend returned invalid summary data.');
    }
  }
}
