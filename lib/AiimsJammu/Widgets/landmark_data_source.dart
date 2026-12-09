import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;

import '../../config.dart';

/// Cached AIIMSJAMMU landmarks, refreshed from the venue API.
class LandmarkDataSource {
  static Future<Map<String, Map<String, dynamic>>>? _refreshInProgress;

  static bool _hasLandmarks(dynamic value) =>
      value is Map && value['landmarks'] is List;

  static Future<Map<String, Map<String, dynamic>>> readCachedVenue() async {
    final landmarkBox = await Hive.openBox('LandmarkDataBox');
    final buildingBox = await Hive.openBox('BuildingIds');
    final storedIds = buildingBox.get('buildingId');
    final ids = storedIds is List
        ? storedIds.map((id) => id.toString())
        : landmarkBox.keys
            .whereType<String>()
            .where((key) => key.startsWith('landmarkData_'))
            .map((key) => key.substring('landmarkData_'.length));
    final data = <String, Map<String, dynamic>>{};
    for (final id in ids) {
      final cached = landmarkBox.get('landmarkData_$id');
      if (_hasLandmarks(cached)) {
        data[id] = Map<String, dynamic>.from(cached as Map);
      }
    }
    return data;
  }

  static Future<Map<String, Map<String, dynamic>>> refreshVenue() {
    return _refreshInProgress ??= _fetchVenue().whenComplete(() {
      _refreshInProgress = null;
    });
  }

  static Future<Map<String, Map<String, dynamic>>> _fetchVenue() async {
    final response = await http.get(
      AppConfig.apiUri(
        '${AppConfig.baseUrl}/secured/get-indoor-geojson-venue/${AppConfig.venueName}'
        '?encryptionVersion=v2&expand=-1',
      ),
      headers: const {'Content-Type': 'application/json'},
    ).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw StateError('GeoJSON API returned ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    final payload = decoded is Map ? (decoded['data'] ?? decoded) : decoded;
    final features = payload is Map ? payload['features'] : payload;
    if (features is! List || features.isEmpty) {
      throw const FormatException('GeoJSON API returned no features');
    }

    final data = <String, Map<String, dynamic>>{};
    for (final feature in features) {
      final landmark = _toLandmark(feature);
      if (landmark == null) continue;
      final buildingId = landmark['building_ID'] as String;
      final building = data.putIfAbsent(
          buildingId,
          () => {
                'landmarkExist': true,
                'landmarks': <Map<String, dynamic>>[],
              });
      (building['landmarks'] as List).add(landmark);
    }
    if (data.isEmpty) {
      throw const FormatException('GeoJSON API returned no usable landmarks');
    }

    final landmarkBox = await Hive.openBox('LandmarkDataBox');
    final buildingBox = await Hive.openBox('BuildingIds');
    for (final entry in data.entries) {
      await landmarkBox.put('landmarkData_${entry.key}', entry.value);
    }
    await buildingBox.put('buildingId', data.keys.toList());
    await buildingBox.put('venueName', AppConfig.venueName);
    return data;
  }

  static Map<String, dynamic>? _toLandmark(dynamic feature) {
    if (feature is! Map) return null;
    final properties = feature['properties'];
    final geometry = feature['geometry'];
    if (properties is! Map || geometry is! Map) return null;
    final rawType = properties['type']?.toString() ?? '';
    final type = rawType.toLowerCase();
    const ignoredTypes = {
      'centroid',
      'wall',
      'beam',
      'beacon',
      'restricted area',
      'non walkable',
      'boundary',
      'piller',
      'door only',
      'room door',
    };
    if (ignoredTypes.contains(type) || type.isEmpty) return null;
    final name =
        (properties['renderName'] ?? properties['name'])?.toString().trim();
    if (name == null || name.isEmpty || name.toLowerCase() == 'undefined') {
      return null;
    }
    final buildingId = feature['building_ID']?.toString();
    final landmarkId = (properties['landmarkId'] ?? feature['_id'])?.toString();
    final polyId = (feature['id'] ?? landmarkId)?.toString();
    if (buildingId == null || landmarkId == null || polyId == null) return null;

    final centroid = properties['centroid'];
    final coordinates = centroid is List && centroid.length >= 2
        ? centroid
        : geometry['type'] == 'Point'
            ? geometry['coordinates']
            : null;
    if (coordinates is! List || coordinates.length < 2) return null;
    final longitude = num.tryParse(coordinates[0].toString());
    final latitude = num.tryParse(coordinates[1].toString());
    if (latitude == null || longitude == null) return null;

    final local = geometry['coordinnatesLocal'];
    final localRing = local is List && local.isNotEmpty && local.first is List
        ? local.first as List
        : null;
    final localPoint = localRing != null && localRing.isNotEmpty
        ? localRing.first
        : local;
    final x = localPoint is List && localPoint.isNotEmpty
        ? num.tryParse(localPoint[0].toString())?.round() ?? 0
        : 0;
    final y = localPoint is List && localPoint.length > 1
        ? num.tryParse(localPoint[1].toString())?.round() ?? 0
        : 0;
    final floor =
        num.tryParse(properties['floor']?.toString() ?? '')?.round() ?? 0;
    final isWashroom = type.contains('washroom') || type == 'restroom';
    final subtype = isWashroom
        ? 'restRoom'
        : type.contains('drinking water') ||
                type == 'drinkingwater' ||
                type == 'water point'
            ? 'drinkingWater'
            : type == 'pick up / drop off point'
                ? 'Pick-up / Drop-off Point'
                : rawType;
    final washroomType = type.contains('male') && !type.contains('female')
        ? 'Male'
        : type.contains('female')
            ? 'Female'
            : type.contains('accessible')
                ? 'Accessible'
                : null;

    return {
      '_id': landmarkId,
      'building_ID': buildingId,
      'name': name,
      'floor': floor,
      'buildingName': properties['buildingName']?.toString() ?? '',
      'venueName': AppConfig.venueName,
      'type': 'Feature',
      'geometryType': geometry['type'],
      'coordinateX': x,
      'coordinateY': y,
      'priority':
          num.tryParse(properties['priority']?.toString() ?? '')?.round() ?? 0,
      'element': {
        'type': type == 'room' ? 'Rooms' : 'Services',
        'subType': subtype,
      },
      'properties': {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'polyId': polyId,
        if (washroomType != null) 'washroomType': washroomType,
        if (properties['assignedTo'] != null)
          'assignedTo': properties['assignedTo'],
      },
    };
  }
}
