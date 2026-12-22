import 'dart:convert';
import 'dart:io';

import 'rest_response.dart';

Future<RestResponse> sendRestRequest(
  Uri uri, {
  required String method,
  String? body,
  String? apiKey,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  try {
    final request = await client
        .openUrl(method, uri)
        .timeout(const Duration(seconds: 5));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (apiKey != null && apiKey.isNotEmpty) {
      request.headers.set('X-API-Key', apiKey);
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(body);
    }
    final response = await request.close().timeout(const Duration(seconds: 5));
    final responseBody = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 5));
    return RestResponse(statusCode: response.statusCode, body: responseBody);
  } finally {
    client.close(force: true);
  }
}
