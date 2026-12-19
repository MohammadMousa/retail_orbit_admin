import '../services/api_client.dart';

/// Employee display names by username, in the interface language. Empty when
/// the signed-in user may not read employees; callers then show the username.
Future<Map<String, String>> staffNamesByUsername(String token) async {
  try {
    return {for (final e in await ApiClient().getEmployees(token)) e.username: e.displayName};
  } catch (_) {
    return {};
  }
}
