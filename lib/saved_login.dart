import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SavedLogin {
  SavedLogin(String base)
      : key = 'tender.credentials.${Uri.encodeComponent(base)}';
  final String key;
  static const vault = FlutterSecureStorage();
  static bool get available =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<(String, String)?> read() async {
    if (!available) return null;
    final raw = await vault.read(key: key);
    if (raw == null) return null;
    final value = jsonDecode(raw);
    return (
      (value['username'] ?? value['email']) as String,
      value['password'] as String
    );
  }

  Future<void> save(String username, String password) => vault.write(
      key: key,
      value: jsonEncode({'username': username, 'password': password}));
  Future<void> forget() async {
    if (available) await vault.delete(key: key);
  }
}
