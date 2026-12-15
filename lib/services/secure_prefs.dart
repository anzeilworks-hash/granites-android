import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores sensitive session tokens in Android KeyStore AES-GCM via MethodChannel,
/// falling back cleanly in headless unit-test environments without a platform channel.
class SecurePrefs {
  static const MethodChannel _channel = MethodChannel(
    'in.anzeilworks.granites_android/secure_store',
  );

  static String _fallbackKey(String key) => 'secure_fallback_$key';

  static Future<String?> read(String key) async {
    try {
      return await _channel.invokeMethod<String>('read', {'key': key});
    } on MissingPluginException {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_fallbackKey(key));
    }
  }

  static Future<void> write(String key, String value) async {
    try {
      await _channel.invokeMethod<void>('write', {'key': key, 'value': value});
    } on MissingPluginException {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_fallbackKey(key), value);
    }
  }

  static Future<void> delete(String key) async {
    try {
      await _channel.invokeMethod<void>('delete', {'key': key});
    } on MissingPluginException {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_fallbackKey(key));
    }
  }
}
