import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../core/errors/api_failure.dart';

/// Thin HTTP client that talks to the Render backend. Adds the Bearer token
/// when one is provided, normalises errors into [ApiFailure], and rejects
/// with a typed error on non-2xx responses.
class ApiClient {
  ApiClient({required this.tokenProvider, http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  /// Hard ceiling on any single request. Without this, an unreachable backend
  /// (e.g. Render free-tier spun down, or a black-holed host) hangs on the OS
  /// TCP connect timeout — minutes — which freezes the UI.
  static const _timeout = Duration(seconds: 15);

  /// Returns the current access token, or null if not signed in. Read on every
  /// request so a fresh login (or logout) takes effect immediately.
  final Future<String?> Function() tokenProvider;

  Map<String, String> _headers(String? token, {bool jsonBody = false}) {
    return {
      'accept': 'application/json',
      if (jsonBody) 'content-type': 'application/json',
      if (token != null) 'authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final base = Uri.parse(ApiConfig.baseUrl);
    final cleanedPath = path.startsWith('/') ? path : '/$path';
    final qp = <String, String>{};
    if (query != null) {
      query.forEach((k, v) {
        if (v != null) qp[k] = v.toString();
      });
    }
    return base.replace(
      path: '${base.path}$cleanedPath',
      queryParameters: qp.isEmpty ? null : qp,
    );
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final token = await tokenProvider();
    return _run(() => _client
        .get(_uri(path, query), headers: _headers(token))
        .timeout(_timeout));
  }

  Future<dynamic> post(String path, {Object? body}) async {
    final token = await tokenProvider();
    return _run(() => _client
        .post(
          _uri(path),
          headers: _headers(token, jsonBody: true),
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(_timeout));
  }

  Future<dynamic> patch(String path, {Object? body}) async {
    final token = await tokenProvider();
    return _run(() => _client
        .patch(
          _uri(path),
          headers: _headers(token, jsonBody: true),
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(_timeout));
  }

  Future<dynamic> delete(String path) async {
    final token = await tokenProvider();
    return _run(() => _client
        .delete(_uri(path), headers: _headers(token))
        .timeout(_timeout));
  }

  /// Runs an HTTP call and converts ANY transport-layer failure (timeout,
  /// dropped connection, unreachable host, etc.) into a typed [ApiFailure].
  ///
  /// This is the single point that keeps the UI from freezing: without it, a
  /// sleeping Render instance or a dead network throws a raw
  /// `TimeoutException`/`SocketException` that callers only partially catch,
  /// leaving `AuthStatus.loading` stuck forever.
  Future<dynamic> _run(Future<http.Response> Function() request) async {
    try {
      final res = await request();
      return _decode(res);
    } on ApiFailure {
      rethrow; // already normalised (non-2xx response)
    } on TimeoutException {
      throw const ApiFailure(
        status: 0,
        code: 'timeout',
        message:
            'The server took too long to respond. It may be starting up — '
            'please try again in a moment.',
      );
    } on SocketException catch (e) {
      throw ApiFailure(
        status: 0,
        code: 'no_connection',
        message:
            'Could not reach the server. Check your internet connection and '
            'try again. (${e.message})',
      );
    } on http.ClientException catch (e) {
      throw ApiFailure(
        status: 0,
        code: 'network_error',
        message:
            'Network error: ${e.message}. Please check your connection and '
            'try again.',
      );
    }
  }

  dynamic _decode(http.Response res) {
    final code = res.statusCode;
    final raw = res.body.isEmpty ? null : utf8.decode(res.bodyBytes);
    if (code >= 200 && code < 300) {
      if (raw == null) return null;
      return jsonDecode(raw);
    }
    Map<String, dynamic>? errorBody;
    try {
      final decoded = raw == null ? null : jsonDecode(raw);
      if (decoded is Map<String, dynamic>) errorBody = decoded;
    } catch (_) {}
    throw ApiFailure(
      status: code,
      code: errorBody?['error'] as String? ?? 'http_$code',
      message: errorBody?['message'] as String? ?? 'Request failed (HTTP $code).',
      details: errorBody?['details'],
    );
  }
}