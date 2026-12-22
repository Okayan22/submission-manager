import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

import 'rest_response.dart';

Future<RestResponse> sendRestRequest(
  Uri uri, {
  required String method,
  String? body,
  String? apiKey,
}) async {
  final client = BrowserClient();
  try {
    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json';
    if (apiKey != null && apiKey.isNotEmpty) {
      request.headers['X-API-Key'] = apiKey;
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = body;
    }

    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 5));
    final responseBody = await response.stream.bytesToString().timeout(
      const Duration(seconds: 5),
    );
    return RestResponse(statusCode: response.statusCode, body: responseBody);
  } finally {
    client.close();
  }
}
