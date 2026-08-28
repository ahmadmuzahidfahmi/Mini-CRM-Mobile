import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';

/// Thrown whenever the API returns a non-2xx response, or the request
/// fails outright (timeout, no connection). Carries the status code so
/// screens can react differently to e.g. 401 (session expired) vs
/// 422 (validation error) vs 500 (server error).
class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final Map<String, dynamic>? errors; // Laravel validation error bag, if any

  ApiException(this.message, {this.statusCode, this.errors});

  @override
  String toString() => message;
}

/// Thin wrapper around the http package. Every request automatically:
///  - attaches the stored Sanctum bearer token, if one exists
///  - sets the right headers for a Laravel JSON API
///  - times out rather than hanging forever
///  - throws a typed ApiException instead of a raw exception on failure
class ApiClient {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'auth_token';

  Future<String?> get _token async => _storage.read(key: _tokenKey);

  Future<void> saveToken(String token) => _storage.write(key: _tokenKey, value: token);
  Future<bool> get hasToken async => (await _token) != null;

  Future<void> clearToken() async {
    await _storage.delete(key: _tokenKey);
  }

  Future<Map<String, String>> _headers({bool withAuth = true}) async {
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    if (withAuth) {
      final token = await _token;
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  Future<dynamic> get(String url) async {
    try {
      final response = await http
          .get(Uri.parse(url), headers: await _headers())
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Could not reach the server. Check your connection and API URL.\n($e)');
    }
  }

  /// Walks every page of a Laravel paginated index endpoint (the standard
  /// `{ data: [...], meta: { last_page, ... } }` shape every resource
  /// collection in this API returns) and concatenates all rows.
  ///
  /// None of the list endpoints support server-side search/sort (only a
  /// handful of exact-match filters like `company_id`/`status`), so screens
  /// that need search/sort/derived stats (Dashboard, Calendar, Kanban) pull
  /// everything client-side rather than paging through the UI.
  Future<List<dynamic>> getAllPages(String baseUrl) async {
    final results = <dynamic>[];
    var page = 1;

    while (true) {
      final separator = baseUrl.contains('?') ? '&' : '?';
      final response = await get('$baseUrl${separator}page=$page');
      final data = (response['data'] as List<dynamic>?) ?? const [];
      results.addAll(data);

      final meta = response['meta'] as Map<String, dynamic>?;
      final lastPage = meta != null ? (meta['last_page'] as num?)?.toInt() ?? 1 : 1;
      if (data.isEmpty || page >= lastPage) break;
      page++;
    }

    return results;
  }

  Future<dynamic> post(String url, Map<String, dynamic> body, {bool withAuth = true}) async {
    try {
      final response = await http
          .post(Uri.parse(url), headers: await _headers(withAuth: withAuth), body: jsonEncode(body))
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Could not reach the server. Check your connection and API URL.\n($e)');
    }
  }

  Future<dynamic> put(String url, Map<String, dynamic> body) async {
    try {
      final response = await http
          .put(Uri.parse(url), headers: await _headers(), body: jsonEncode(body))
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Could not reach the server. Check your connection and API URL.\n($e)');
    }
  }

  Future<dynamic> delete(String url) async {
    try {
      final response = await http
          .delete(Uri.parse(url), headers: await _headers())
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Could not reach the server. Check your connection and API URL.\n($e)');
    }
  }

  /// Multipart POST for file uploads. [fields] are plain text form fields,
  /// [files] the attached files. Uses a longer timeout than JSON calls
  /// since uploads can be large. Returns the decoded JSON body.
  Future<dynamic> postMultipart(
    String url, {
    required Map<String, String> fields,
    required List<http.MultipartFile> files,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(url));
      final token = await _token;
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.headers['Accept'] = 'application/json';
      request.fields.addAll(fields);
      request.files.addAll(files);

      final streamed = await request.send().timeout(const Duration(seconds: 60));
      return _handleResponse(await http.Response.fromStream(streamed));
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Upload failed. Check your connection and try again.\n($e)');
    }
  }

  /// GET that returns the raw response (bytes intact) — for binary
  /// downloads where the body isn't JSON. Still runs error responses
  /// through the normal handler so a 401/404 throws a typed ApiException.
  Future<http.Response> getRaw(String url) async {
    try {
      final response = await http
          .get(Uri.parse(url), headers: await _headers())
          .timeout(const Duration(seconds: 60));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      _handleResponse(response); // throws for the error status
      throw ApiException('Download failed (status ${response.statusCode}).',
          statusCode: response.statusCode);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Download failed. Check your connection.\n($e)');
    }
  }

  dynamic _handleResponse(http.Response response) {
    final statusCode = response.statusCode;

    dynamic decoded;
    try {
      decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    } catch (_) {
      // Server returned something that isn't JSON at all — e.g. a raw
      // Laravel HTML error page, which happens if the base URL is wrong
      // and you're hitting a non-API route by mistake.
      throw ApiException(
        'Server returned an unexpected response (status $statusCode). '
        'Double-check ApiConfig.baseUrl is correct.',
        statusCode: statusCode,
      );
    }

    if (statusCode >= 200 && statusCode < 300) {
      return decoded;
    }

    if (statusCode == 401) {
      throw ApiException('Session expired. Please log in again.', statusCode: 401);
    }

    if (statusCode == 403) {
      throw ApiException(
        (decoded is Map && decoded['message'] != null)
            ? decoded['message']
            : 'You don\'t have permission to do that.',
        statusCode: 403,
      );
    }

    if (statusCode == 422) {
      final errors = (decoded is Map && decoded['errors'] is Map)
          ? Map<String, dynamic>.from(decoded['errors'])
          : null;
      throw ApiException(
        (decoded is Map && decoded['message'] != null) ? decoded['message'] : 'Validation failed.',
        statusCode: 422,
        errors: errors,
      );
    }

    throw ApiException(
      (decoded is Map && decoded['message'] != null)
          ? decoded['message']
          : 'Something went wrong (status $statusCode).',
      statusCode: statusCode,
    );
  }
}
