import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/conversation.dart';
import '../models/user.dart';
import 'sse_client.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  String baseUrl;
  String? token;

  ApiClient({required this.baseUrl, this.token});

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null && token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  String _extractError(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return 'Permintaan gagal (status ${res.statusCode}).';
  }

  Future<bool> checkHealth() async {
    try {
      final res = await http
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<({String token, UserModel user})> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await http
        .post(
          _uri('/auth/register'),
          headers: _headers(),
          body: jsonEncode({
            'name': name,
            'email': email,
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 201) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (
      token: data['access_token'] as String,
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<({String token, UserModel user})> login({
    required String email,
    required String password,
  }) async {
    final res = await http
        .post(
          _uri('/auth/login'),
          headers: _headers(),
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (
      token: data['access_token'] as String,
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<UserModel> me() async {
    final res = await http
        .get(_uri('/auth/me'), headers: _headers(jsonBody: false))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    return UserModel.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<ConversationModel>> listConversations() async {
    final res = await http
        .get(_uri('/conversations'), headers: _headers(jsonBody: false))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    return list
        .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ConversationModel> createConversation({
    String title = 'Percakapan Baru',
  }) async {
    final res = await http
        .post(
          _uri('/conversations'),
          headers: _headers(),
          body: jsonEncode({'title': title}),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 201) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    return ConversationModel.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<ConversationModel> getConversation(String id) async {
    final res = await http
        .get(_uri('/conversations/$id'), headers: _headers(jsonBody: false))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    return ConversationModel.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<ConversationModel> renameConversation(String id, String title) async {
    final res = await http
        .patch(
          _uri('/conversations/$id'),
          headers: _headers(),
          body: jsonEncode({'title': title}),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
    return ConversationModel.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteConversation(String id) async {
    final res = await http
        .delete(_uri('/conversations/$id'), headers: _headers(jsonBody: false))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 204) {
      throw ApiException(_extractError(res), statusCode: res.statusCode);
    }
  }

  Stream<SseEvent> streamMessage({
    required String conversationId,
    required String content,
    http.Client? client,
  }) async* {
    final httpClient = client ?? http.Client();
    try {
      final request = http.Request(
        'POST',
        _uri('/conversations/$conversationId/stream'),
      );
      request.headers.addAll(_headers());
      request.headers['Accept'] = 'text/event-stream';
      request.body = jsonEncode({'content': content});

      final streamedResponse =
          await httpClient.send(request).timeout(const Duration(seconds: 30));

      if (streamedResponse.statusCode != 200) {
        final body = await streamedResponse.stream.bytesToString();
        String message = 'Gagal mengirim pesan (${streamedResponse.statusCode}).';
        try {
          final parsed = jsonDecode(body);
          if (parsed is Map && parsed['detail'] != null) {
            message = parsed['detail'].toString();
          }
        } catch (_) {}
        yield SseEvent(
          event: 'error',
          data: {'message': message, 'retryable': true},
        );
        return;
      }

      yield* parseSseStream(streamedResponse.stream);
    } on TimeoutException {
      yield const SseEvent(
        event: 'error',
        data: {
          'message': 'Koneksi timeout. Periksa server dan coba lagi.',
          'retryable': true,
        },
      );
    } catch (_) {
      yield const SseEvent(
        event: 'error',
        data: {
          'message': 'Tidak dapat terhubung ke server. Pastikan URL backend benar.',
          'retryable': true,
        },
      );
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }
}
