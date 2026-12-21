import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'tender_repository.dart';

const defaultApi = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://tenderai.ampecportal.com',
);

class Member {
  const Member(this.id, this.name, this.email);
  final int id;
  final String name;
  final String email;
}

/// Only an active process holds session credentials. Never persist passwords,
/// tokens or a privileged integration key in preferences or a build flag.
class Session extends ChangeNotifier {
  Session({http.Client? client, String baseUrl = defaultApi})
      : _client = client ?? http.Client(),
        base = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  final http.Client _client;
  final String base;
  Member? user;
  String? message;
  String? _access, _refresh;
  Future<void>? _rotating;
  bool _closed = false;
  int _epoch = 0;

  Future<Map<String, dynamic>> _send(
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.tryParse('$base$path');
    if (url == null ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        (url.scheme != 'https' &&
            !(kDebugMode &&
                url.scheme == 'http' &&
                [
                  'localhost',
                  '127.0.0.1',
                  '10.0.2.2',
                  '::1',
                ].contains(url.host)))) {
      throw const RepositoryException(
        'Use an HTTPS API address or the local debug server.',
      );
    }
    final request = http.Request(body == null ? 'GET' : 'POST', url)
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    try {
      final res = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      final status = res.statusCode;
      if (status < 200 || status >= 300) {
        final reason = switch (status) {
          401 => path.endsWith('/login')
              ? 'Incorrect username or password.'
              : 'Please sign in again.',
          403 => 'Your account does not have permission to do that.',
          404 => 'Record or API route unavailable. Refresh and try again.',
          413 =>
            'The saved selection is too large. Reduce your selection and retry.',
          429 => 'Too many attempts. Please wait a few minutes.',
          400 when path.endsWith('/reset-password') =>
            'The reset code is invalid or expired.',
          400 => 'Check the information and try again.',
          _ => 'Server unavailable (HTTP $status). Please try again.',
        };
        throw RepositoryException(reason, statusCode: status);
      }
      return decodeObject(utf8.decode(res.bodyBytes));
    } on TimeoutException {
      throw const RepositoryException(
        'The server took too long. Please retry.',
      );
    } on http.ClientException {
      if (kIsWeb && kDebugMode) {
        final origin = Uri.base.origin;
        if (Uri.base.host == '127.0.0.1' ||
            (Uri.base.host == 'localhost' && Uri.base.port != 5173)) {
          throw RepositoryException(
            'Cannot connect from $origin. Restart Flutter Web at http://localhost:5173.',
          );
        }
        throw RepositoryException(
          'Could not reach ${url.host}. Check your connection and whether the API permits $origin.',
        );
      }
      throw const RepositoryException(
        'Cannot reach Tender Mate. Check your connection and API server.',
      );
    } on FormatException {
      throw const RepositoryException(
        'Unexpected response. Check the API address.',
      );
    }
  }

  void _accept(Map<String, dynamic> data, int epoch) {
    if (_closed || epoch != _epoch) {
      throw const RepositoryException('Session ended.');
    }
    final pair = data['result'];
    if (pair is! Map ||
        pair['user'] is! Map ||
        pair['access_token'] is! String ||
        pair['refresh_token'] is! String ||
        pair['user']['id'] is! int ||
        pair['user']['name'] is! String ||
        pair['user']['email'] is! String) {
      throw const RepositoryException(
        'The server returned an invalid session.',
      );
    }
    final account = pair['user'];
    if (user != null && account['id'] != user!.id) {
      throw const RepositoryException('The signed-in account changed.');
    }
    user = Member(account['id'], account['name'], account['email']);
    _access = pair['access_token'];
    _refresh = pair['refresh_token'];
  }

  Future<void> login(String username, String password) async {
    final identity = username.trim();
    final epoch = ++_epoch;
    final data = await _send(
      '/api/auth/login',
      body: {
        (identity.contains('@') ? 'email' : 'username'): identity,
        'password': password,
      },
    );
    _accept(data, epoch);
    message = null;
    notifyListeners();
  }

  Future<void> requestReset(String email) async {
    await _send('/api/auth/forgot-password', body: {'email': email.trim()});
  }

  Future<void> reset(String code, String password) async {
    await _send(
      '/api/auth/reset-password',
      body: {'token': code.trim(), 'new_password': password},
    );
  }

  void _clear(String? notice) {
    if (_closed) return;
    ++_epoch;
    user = null;
    _access = null;
    _refresh = null;
    _rotating = null;
    message = notice;
    notifyListeners();
  }

  Future<void> _rotate(int epoch) async {
    try {
      final data = await _send(
        '/api/auth/refresh',
        body: {'refresh_token': _refresh},
      );
      _accept(data, epoch);
    } catch (_) {
      // Retrying a consumed rotating grant can revoke the whole session.
      if (epoch == _epoch) _clear('Your session ended. Please sign in again.');
      rethrow;
    } finally {
      if (epoch == _epoch) _rotating = null;
    }
  }

  Future<Map<String, dynamic>> api(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = _access;
    final epoch = _epoch;
    if (token == null) throw const RepositoryException('Please sign in.');
    try {
      return await _send(path, token: token, body: body);
    } on RepositoryException catch (e) {
      if (e.statusCode != 401 || epoch != _epoch) rethrow;
      if (token == _access) await (_rotating ??= _rotate(epoch));
      if (epoch != _epoch || _access == null) rethrow;
      try {
        return await _send(path, token: _access, body: body);
      } on RepositoryException catch (second) {
        if (second.statusCode == 401 && epoch == _epoch) {
          _clear('Please sign in again.');
        }
        rethrow;
      }
    }
  }

  Future<void> logout() async {
    final epoch = _epoch;
    String? notice;
    try {
      await api('/api/auth/logout', body: {});
    } catch (_) {
      notice =
          'Signed out on this device. Server sign-out could not be confirmed.';
    } finally {
      if (epoch == _epoch) _clear(notice);
    }
  }

  @override
  void dispose() {
    _closed = true;
    ++_epoch;
    _client.close();
    super.dispose();
  }
}
