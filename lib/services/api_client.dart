import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/constants.dart';
import 'socket_exception_stub.dart'
    if (dart.library.io) 'socket_exception_io.dart';

/// A user-friendly wrapper around network errors.
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.technical,
    this.statusCode,
    this.isRateLimit = false,
  });

  final String message;
  final String? technical;
  final int? statusCode;
  final bool isRateLimit;

  @override
  String toString() => technical == null ? message : '$message ($technical)';
}

class ApiClient {
  ApiClient({http.Client? client, Duration? timeout})
      : _client = client ?? http.Client(),
        _timeout = timeout ?? ApiConfig.requestTimeout;

  final http.Client _client;
  final Duration _timeout;

  static Map<String, String> get _headers => kIsWeb
      // Browsers forbid setting User-Agent and reject unallowed CORS headers.
      ? const {'Accept': 'application/json'}
      : const {
          'Accept': 'application/json',
          'User-Agent': 'AurumX/1.0 (Flutter; Android)',
        };

  Future<dynamic> getJson(String url) => _send(url, method: 'GET');

  Future<dynamic> postJson(String url, Map<String, dynamic> body) => _send(
        url,
        method: 'POST',
        body: jsonEncode(body),
      );

  Future<dynamic> _send(
    String url, {
    required String method,
    String? body,
  }) async {
    final uri = Uri.parse(url);
    var attempt = 0;
    while (true) {
      attempt++;
      try {
        final http.Response response;
        if (method == 'POST') {
          response = await _client
              .post(
                uri,
                headers: {..._headers, 'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(_timeout);
        } else {
          response = await _client
              .get(uri, headers: _headers)
              .timeout(_timeout);
        }

        if (response.statusCode == 429) {
          throw ApiException(
            'The data provider is rate-limiting requests. Please wait a moment.',
            statusCode: 429,
            isRateLimit: true,
          );
        }
        if (response.statusCode >= 500) {
          if (attempt < 2) {
            await Future<void>.delayed(const Duration(milliseconds: 350));
            continue;
          }
          throw ApiException(
            'The market data provider is temporarily unavailable.',
            statusCode: response.statusCode,
          );
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw ApiException(
            'The market data provider rejected the request.',
            statusCode: response.statusCode,
          );
        }

        try {
          return jsonDecode(response.body);
        } on FormatException catch (error) {
          throw ApiException(
            'The provider returned an unexpected response.',
            technical: error.message,
          );
        }
      } on ApiException {
        rethrow;
      } on TimeoutException catch (error) {
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
          continue;
        }
        throw ApiException(
          'The market server took too long to respond.',
          technical: error.toString(),
        );
      } on http.ClientException catch (error) {
        throw ApiException(
          'Could not reach the market server. Check your connection.',
          technical: error.message,
        );
      } catch (error) {
        if (isSocketException(error)) {
          throw ApiException(
            'No internet connection. Showing the last saved prices.',
            technical: error.toString(),
          );
        }
        rethrow;
      }
    }
  }

  void close() => _client.close();
}
