import 'rest_response.dart';
import 'rest_client_stub.dart'
    if (dart.library.io) 'rest_client_io.dart'
    if (dart.library.js_interop) 'rest_client_web.dart'
    as platform;

export 'rest_response.dart';

Future<RestResponse> sendRestRequest(
  Uri uri, {
  required String method,
  String? body,
  String? apiKey,
}) => platform.sendRestRequest(uri, method: method, body: body, apiKey: apiKey);
