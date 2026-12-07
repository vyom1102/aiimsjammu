import 'package:flutter_test/flutter_test.dart';
import 'package:iwaymaps/AiimsJammu/Widgets/UserContact.dart';
import 'package:iwaymaps/AiimsJammu/Widgets/WebSocketDriver.dart';

void main() {
  test('tracking accepts explicit driver role when tracking type is absent', () {
    expect(isDriverTrackingEnabled({
      'userTracking': true,
      'roles': ['user', 'driver'],
    }), isTrue);
    expect(isDriverTrackingEnabled({
      'userTracking': true,
      'roles': ['user'],
    }), isFalse);
    expect(isDriverTrackingEnabled({
      'userTracking': false,
      'roles': ['driver'],
    }), isFalse);
    expect(isDriverTrackingEnabled({
      'userTracking': true,
      'userTypeForTracking': 'user',
      'roles': ['driver'],
    }), isFalse);
  });

  test('contact display skips blank username and uses email or phone', () {
    expect(firstAvailableContact([' ', 'driver@example.com', '1234']), 'driver@example.com');
    expect(firstAvailableContact([null, '', '1234']), '1234');
    expect(firstAvailableContact([null, ' ']), isNull);
  });
}
