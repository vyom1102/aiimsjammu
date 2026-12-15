import 'package:flutter/services.dart';

class DeviceId {
  static const _channel = MethodChannel('com.iwayplus.aiimsjammu/device_id');

  static Future<String> get() async {
    final id = (await _channel.invokeMethod<String>('getDeviceId'))?.trim();
    if (id == null || id.isEmpty) {
      throw StateError('Device ID is unavailable');
    }
    return id;
  }
}
