import 'rest_response.dart';

Future<RestResponse> sendRestRequest(
  Uri uri, {
  required String method,
  String? body,
  String? apiKey,
}) async {
  throw UnsupportedError('REST sync is available in native apps only.');
}
