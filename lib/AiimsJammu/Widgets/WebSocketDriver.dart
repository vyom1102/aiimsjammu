import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../config.dart';

bool isDriverTrackingEnabled(Map<String, dynamic> user) =>
    user['userTracking'] == true &&
    user['userTypeForTracking']?.toString().trim().toLowerCase() == 'driver';

/// Sends a signed-in driver's GPS position to the vehicle socket feed.
class LocationTrackingService {
  LocationTrackingService._internal();
  static final LocationTrackingService _instance = LocationTrackingService._internal();
  factory LocationTrackingService() => _instance;

  static const String vehicleAppId = 'com.iwayplus.aiimsjammu-vehicle';

  io.Socket? _socket;
  Timer? _locationTimer;
  String? _userId;
  String? _name;
  bool _isTracking = false;
  bool _readingPosition = false;

  bool get isTracking => _isTracking;

  Future<bool> startTracking({required String userId, required String name}) async {
    if (_isTracking && _userId == userId && _name == name) return true;
    stopTracking();

    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) return false;

    _userId = userId;
    _name = name;
    _isTracking = true;
    _socket = io.io(AppConfig.baseUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
      'reconnection': true,
      'reconnectionAttempts': 5,
      'reconnectionDelay': 2000,
    });
    _socket!.onConnect((_) => _sendLocation());
    _socket!.connect();
    _locationTimer = Timer.periodic(
      const Duration(seconds: 3), (_) => _sendLocation(),
    );
    return true;
  }

  Future<void> _sendLocation() async {
    if (!_isTracking || _readingPosition || _socket?.connected != true) return;
    _readingPosition = true;
    final socket = _socket;
    final userId = _userId;
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!_isTracking || !identical(socket, _socket) || socket?.connected != true) return;
      socket!.emit('user-log-socket', <String, dynamic>{
        'appId': vehicleAppId,
        'name': _name,
        'userId': userId,
        'profile': 'driver',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'timestamp': DateTime.now().toIso8601String(),
        'beaconLat': '',
        'beaconLng': '',
      });
    } catch (error) {
      print('Driver location unavailable: $error');
    } finally {
      _readingPosition = false;
    }
  }

  void stopTracking() {
    _isTracking = false;
    _readingPosition = false;
    _locationTimer?.cancel();
    _locationTimer = null;
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _userId = null;
    _name = null;
  }
}
