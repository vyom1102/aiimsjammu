import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iwaymaps/API/guest_signup.dart';
import 'package:iwaymaps/config.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('guest-signup-test');
    Hive.init(directory.path);
    await Hive.openBox('SignInDatabase');
    await Hive.openBox('user');
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('sends the agreed guest payload and saves the session', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), '${AppConfig.baseUrl}/auth/guest-signup');
      expect(request.headers['content-type'], 'application/json');
      expect(request.headers['x-access-token'], AppConfig.Authorization);
      final encryptedBody = json.decode(request.body) as Map<String, dynamic>;
      expect(encryptedBody.keys, ['encryptedData']);
      expect(json.decode(encryptDecrypt(encryptedBody['encryptedData'] as String)), {
        'name': 'Siva Kumar',
        'username': 'platform-device-id',
        'password': 'Guest-AIIMS',
        'appId': 'com.iwayplus.aiimsjammu',
      });
      return http.Response(json.encode({
        'status': true,
        'accessToken': 'access',
        'refreshToken': 'refresh',
        'payload': {'userId': 'user-1', 'roles': ['user']},
      }), 200);
    });

    await GuestSignup.register('Siva Kumar',
      client: client, deviceId: () async => 'platform-device-id');

    final session = Hive.box('SignInDatabase');
    expect(session.get('accessToken'), 'access');
    expect(session.get('refreshToken'), 'refresh');
    expect(session.get('userId'), 'user-1');
    expect(session.get('isGuest'), true);
    expect(Hive.box('user').get('name'), 'Siva Kumar');
  });

  test('does not create a session from an incomplete response', () async {
    final client = MockClient((_) async => http.Response('{}', 200));
    await expectLater(
      GuestSignup.register('Siva Kumar', client: client, deviceId: () async => 'device'),
      throwsFormatException,
    );
    expect(Hive.box('SignInDatabase').get('accessToken'), isNull);
  });

  test('restores an existing guest after reinstall without asking for a name', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/auth/signin2') {
        expect(request.headers['x-access-token'], AppConfig.Authorization);
        final encrypted = json.decode(request.body) as Map<String, dynamic>;
        expect(json.decode(encryptDecrypt(encrypted['encryptedData'] as String)), {
          'username': 'platform-device-id',
          'password': 'Guest-AIIMS',
          'appName': 'Aiims Jammu Navigation',
          'appId': 'com.iwayplus.aiimsjammu',
        });
        return http.Response(json.encode({
          'accessToken': 'restored-access',
          'refreshToken': 'restored-refresh',
          'payload': {'userId': 'returning-user', 'roles': ['user']},
        }), 200);
      }
      expect(request.url.path, '/secured/user/get');
      expect(request.headers['x-access-token'], 'restored-access');
      return http.Response(json.encode({'name': 'Returning Guest'}), 200);
    });

    expect(await GuestSignup.signInExistingGuest(
      client: client, deviceId: () async => 'platform-device-id'), true);
    expect(Hive.box('SignInDatabase').get('accessToken'), 'restored-access');
    expect(Hive.box('SignInDatabase').get('refreshToken'), 'restored-refresh');
    expect(Hive.box('SignInDatabase').get('userId'), 'returning-user');
    expect(Hive.box('SignInDatabase').get('isGuest'), true);
    expect(Hive.box('user').get('name'), 'Returning Guest');
  });

  test('shows Guest Entry when device sign-in fails', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/auth/signin2');
      return http.Response('{"message":"Not found"}', 401);
    });

    expect(await GuestSignup.signInExistingGuest(
      client: client, deviceId: () async => 'new-device'), false);
    expect(Hive.box('SignInDatabase').get('accessToken'), isNull);
  });

  test('silently migrates an existing user with their current name', () async {
    await Hive.openBox('UserInformation');
    await Hive.box('SignInDatabase').putAll({
      'accessToken': 'old-access',
      'refreshToken': 'old-refresh',
      'userId': 'old-id',
    });
    final client = MockClient((request) async {
      if (request.url.path == '/secured/user/get') {
        expect(request.headers['x-access-token'], 'old-access');
        return http.Response(json.encode({'name': 'Existing User'}), 200);
      }
      expect(request.url.path, '/auth/guest-signup');
      final encryptedBody = json.decode(request.body) as Map<String, dynamic>;
      final body = json.decode(encryptDecrypt(encryptedBody['encryptedData'] as String));
      expect(body['name'], 'Existing User');
      expect(body['username'], 'platform-device-id');
      return http.Response(json.encode({
        'accessToken': 'guest-access',
        'refreshToken': 'guest-refresh',
        'payload': {'userId': 'guest-id', 'roles': ['guest']},
      }), 200);
    });

    expect(await GuestSignup.migrateExistingSession(
      client: client, deviceId: () async => 'platform-device-id'), true);
    expect(Hive.box('SignInDatabase').get('accessToken'), 'guest-access');
    expect(Hive.box('SignInDatabase').get('isGuest'), true);
    expect(Hive.box('user').get('name'), 'Existing User');
  });

  test('keeps the old session when automatic guest signup fails', () async {
    await Hive.openBox('UserInformation');
    await Hive.box('SignInDatabase').putAll({
      'accessToken': 'old-access',
      'refreshToken': 'old-refresh',
      'userId': 'old-id',
    });
    await Hive.box('user').put('name', 'Existing User');
    final client = MockClient((request) async {
      if (request.url.path == '/secured/user/get') return http.Response('{}', 503);
      return http.Response('{"message":"Unavailable"}', 503);
    });

    await expectLater(
      GuestSignup.migrateExistingSession(
        client: client, deviceId: () async => 'platform-device-id'),
      throwsException,
    );
    expect(Hive.box('SignInDatabase').get('accessToken'), 'old-access');
    expect(Hive.box('SignInDatabase').get('userId'), 'old-id');
    expect(Hive.box('SignInDatabase').get('isGuest'), isNull);
  });
}
