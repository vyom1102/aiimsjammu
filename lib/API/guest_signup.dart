import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import 'RefreshTokenAPI.dart';
import 'device_id.dart';

class GuestSignup {
  static const _password = 'Guest-AIIMS';

  /// Restores a guest account after app data has been removed or the app was
  /// reinstalled. A failed sign-in leaves storage untouched so Guest Entry can
  /// collect a name for a new account.
  static Future<bool> signInExistingGuest({
    http.Client? client,
    Future<String> Function()? deviceId,
  }) async {
    try {
      final username = await (deviceId ?? DeviceId.get)();
      final uri = Uri.parse('${AppConfig.baseUrl}/auth/signin2');
      final headers = {
        'Content-Type': 'application/json',
        'x-access-token': AppConfig.Authorization,
      };
      final body = EncryptedbodyForApi({
        'username': username,
        'password': _password,
        'appName': 'Aiims Jammu Navigation',
        'appId': AppConfig.appID,
      });
      final response = await (client == null
          ? http.post(uri, headers: headers, body: body)
          : client.post(uri, headers: headers, body: body))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return false;

      final data = json.decode(response.body) as Map<String, dynamic>;
      final payload = data['payload'] as Map<String, dynamic>?;
      final accessToken = data['accessToken'] as String?;
      final refreshToken = data['refreshToken'] as String?;
      final userId = payload?['userId'] as String?;
      if (data['status'] == false || accessToken == null ||
          refreshToken == null || userId == null) return false;

      await Hive.box('SignInDatabase').putAll({
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userId': userId,
        'loginIdentifier': username,
        'roles': payload?['roles'] ?? <dynamic>[],
        'isGuest': true,
      });

      try {
        final userUri = Uri.parse('${AppConfig.baseUrl}/secured/user/get');
        final userHeaders = {
          'Content-Type': 'application/json',
          'x-access-token': accessToken,
        };
        final userBody = json.encode({'userId': userId});
        final userResponse = await (client == null
            ? http.post(userUri, headers: userHeaders, body: userBody)
            : client.post(userUri, headers: userHeaders, body: userBody))
            .timeout(const Duration(seconds: 5));
        if (userResponse.statusCode == 200) {
          final user = json.decode(userResponse.body) as Map<String, dynamic>;
          final name = user['name']?.toString();
          if (name != null && name.isNotEmpty) {
            await Hive.box('user').put('name', name);
          }
        }
      } catch (_) {
        // The authenticated session is still valid when profile loading fails.
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> migrateExistingSession({
    http.Client? client,
    Future<String> Function()? deviceId,
  }) async {
    final session = Hive.box('SignInDatabase');
    if (session.get('isGuest') == true || session.get('accessToken') == null) {
      return false;
    }

    String? name;
    final userId = session.get('userId')?.toString();
    if (userId != null) {
      try {
        Future<http.Response> load(String token) {
          final uri = Uri.parse('${AppConfig.baseUrl}/secured/user/get');
          final headers = {'Content-Type': 'application/json', 'x-access-token': token};
          final body = json.encode({'userId': userId});
          return client == null
              ? http.post(uri, headers: headers, body: body)
              : client.post(uri, headers: headers, body: body);
        }
        var response = await load(session.get('accessToken')?.toString() ?? '')
            .timeout(const Duration(seconds: 20));
        if (response.statusCode == 403) {
          response = await load(await RefreshTokenAPI.refresh())
              .timeout(const Duration(seconds: 20));
        }
        if (response.statusCode == 200) {
          name = (json.decode(response.body) as Map<String, dynamic>)['name']?.toString();
        }
      } catch (_) {
        // Keep the current session if the profile service is unavailable.
      }
    }
    name ??= Hive.box('user').get('name')?.toString();
    name ??= Hive.box('UserInformation').get('name')?.toString();
    if (name == null || name.trim().isEmpty) return false;

    await Hive.box('user').put('name', name.trim());
    await register(name.trim(), client: client, deviceId: deviceId);
    return true;
  }

  static Future<void> register(String name, {
    http.Client? client,
    Future<String> Function()? deviceId,
  }) async {
    final username = await (deviceId ?? DeviceId.get)();
    final uri = Uri.parse('${AppConfig.baseUrl}/auth/guest-signup');
    final headers = {
      'Content-Type': 'application/json',
      'x-access-token': AppConfig.Authorization,
    };
    final body = EncryptedbodyForApi({
      'name': name,
      'username': username,
      'password': _password,
      'appId': AppConfig.appID,
    });
    final response = await (client == null
        ? http.post(uri, headers: headers, body: body)
        : client.post(uri, headers: headers, body: body))
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Guest signup failed (${response.statusCode})');
    }
    final data = json.decode(response.body) as Map<String, dynamic>;
    final payload = data['payload'] as Map<String, dynamic>?;
    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;
    final userId = payload?['userId'] as String?;
    if (data['status'] == false || accessToken == null || refreshToken == null || userId == null) {
      throw const FormatException('Guest signup returned an incomplete session');
    }

    final signInBox = Hive.box('SignInDatabase');
    await signInBox.putAll({
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'userId': userId,
      'loginIdentifier': username,
      'roles': payload?['roles'] ?? <dynamic>[],
      'isGuest': true,
    });
    await Hive.box('user').put('name', name);
  }
}
