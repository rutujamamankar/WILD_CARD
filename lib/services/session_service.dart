import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Manages local ranger session persistence across Android activity lifecycles.
class SessionService {
  static const String _sessionFileName = 'ranger_session.json';

  static Future<File> _getSessionFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_sessionFileName');
  }

  /// Saves the current ranger's authenticated session.
  static Future<void> saveSession({
    required String email,
    required String name,
  }) async {
    try {
      final file = await _getSessionFile();
      final data = {
        'isLoggedIn': true,
        'email': email,
        'name': name,
        'timestamp': DateTime.now().toIso8601String(),
      };
      await file.writeAsString(jsonEncode(data), flush: true);
      debugPrint('[SessionService] Session saved for $email ($name).');
    } catch (e) {
      debugPrint('[SessionService] Failed to save session: $e');
    }
  }

  /// Retrieves the saved ranger session.
  static Future<Map<String, dynamic>> getSession() async {
    try {
      final file = await _getSessionFile();
      if (!await file.exists()) {
        return {'isLoggedIn': false, 'email': '', 'name': ''};
      }
      final content = await file.readAsString();
      final data = jsonDecode(content) as Map<String, dynamic>;
      return {
        'isLoggedIn': data['isLoggedIn'] == true,
        'email': data['email']?.toString() ?? '',
        'name': data['name']?.toString() ?? '',
      };
    } catch (e) {
      debugPrint('[SessionService] Failed to read session: $e');
      return {'isLoggedIn': false, 'email': '', 'name': ''};
    }
  }

  /// Clears the saved session on user sign out.
  static Future<void> clearSession() async {
    try {
      final file = await _getSessionFile();
      if (await file.exists()) {
        await file.delete();
        debugPrint('[SessionService] Session cleared.');
      }
    } catch (e) {
      debugPrint('[SessionService] Failed to clear session: $e');
    }
  }
}
