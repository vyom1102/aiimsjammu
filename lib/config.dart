import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'AA/language.dart';

class AppConfig {
  static String appID = "com.iwayplus.aiimsjammu";

  static String get baseUrl {
    if (kDebugMode) {
      return 'https://maps.iwayplus.in';
    } else {
      return 'https://maps.iwayplus.in';
    }
  }

  static String get encryptionKey {
    if (baseUrl == 'https://dev.iwayplus.in') {
      return 'GeSrLvAGmj9bWAP6m1luJGSlyXjypUj+3KkBalrEEf4=';
    } else {
      return 'TtcuUZ1JK26FJ7rxqp36OCQflajb1RYIIiv481l764k=';
    }
  }

  static String get Authorization {
    if (baseUrl == 'https://dev.iwayplus.in') {
      return 'd52f6110-c69a-11ef-aa4e-e7aa7912987a';
    } else {
      return '98f13750-c905-11f0-b802-d78f56bdcf4f';
    }
  }

  /// Send the venue API key the same way as the kiosk app.
  static Uri apiUri(String url) {
    final uri = Uri.parse(url);
    final base = Uri.parse(baseUrl);
    if (uri.host != base.host || !uri.path.startsWith('/secured/')) {
      return uri;
    }
    return uri.replace(queryParameters: {
      ...uri.queryParameters,
      'api_key': Authorization,
    });
  }

  /// Venue loaded by the hosted Iwayplus map (see service/VenueMapScreen.dart).
  static const String venueName = 'AIIMSJAMMU';

  static Language _language = Language.english;
  static final ValueNotifier<String> languageNotifier = ValueNotifier('en');

  static setLanguage({required String value}) {
    _language = Language.fromString(value);
    languageNotifier.value = value;
  }

  static String get languageCode => _language.code;
}

String encryptDecrypt(String input) {
  String key = AppConfig.encryptionKey;
  StringBuffer result = StringBuffer();
  for (int i = 0; i < input.length; i++) {
// XOR each character of the input with the corresponding character of the key
    result.writeCharCode(input.codeUnitAt(i) ^ key.codeUnitAt(i % key.length));
  }
  return result.toString();
}

String EncryptedbodyForApi(Map<String, dynamic> data) {
  final jsonEncoder = JsonEncoder();
  var finalData = jsonEncoder.convert(data);
  final encryptedData = encryptDecrypt(finalData);
  return json.encode({"encryptedData": encryptedData});
}
