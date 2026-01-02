import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../core/constants.dart';

/// Place model from Nominatim
class Place {
  final String placeId;
  final String displayName;
  final String name;
  final LatLng location;
  final String? type;
  final String? category;
  final String? address;
  final String? city;
  final String? country;
  final Map<String, dynamic>? addressDetails;

  Place({
    required this.placeId,
    required this.displayName,
    required this.name,
    required this.location,
    this.type,
    this.category,
    this.address,
    this.city,
    this.country,
    this.addressDetails,
  });

  factory Place.fromNominatim(Map<String, dynamic> json) {
    final address = json['address'] as Map<String, dynamic>?;
    
    String name = json['name'] ?? '';
    if (name.isEmpty) {
      name = json['display_name']?.split(',').first ?? 'Không có tên';
    }
    
    return Place(
      placeId: json['place_id'].toString(),
      displayName: json['display_name'] ?? '',
      name: name,
      location: LatLng(
        double.parse(json['lat'].toString()),
        double.parse(json['lon'].toString()),
      ),
      type: json['type'],
      category: json['category'],
      address: _formatAddress(address),
      city: address?['city'] ?? address?['town'] ?? address?['village'],
      country: address?['country'],
      addressDetails: address,
    );
  }

  static String? _formatAddress(Map<String, dynamic>? address) {
    if (address == null) return null;
    final parts = <String>[];
    if (address['road'] != null) parts.add(address['road']);
    if (address['suburb'] != null) parts.add(address['suburb']);
    if (address['city'] != null) parts.add(address['city']);
    return parts.isNotEmpty ? parts.join(', ') : null;
  }
}

/// Route model
class RouteInfo {
  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final String distanceText;
  final String durationText;
  final List<RouteStep> steps;

  RouteInfo({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.distanceText,
    required this.durationText,
    required this.steps,
  });
}

class RouteStep {
  final String instruction;
  final double distanceMeters;
  final String distanceText;
  final LatLng location;

  RouteStep({
    required this.instruction,
    required this.distanceMeters,
    required this.distanceText,
    required this.location,
  });
}

/// Map services using free APIs
class MapServices {
  static final MapServices _instance = MapServices._internal();
  factory MapServices() => _instance;
  MapServices._internal();

  final _client = http.Client();

  /// Search places by query using Nominatim
  Future<List<Place>> searchPlaces(String query, {LatLng? near}) async {
    if (query.isEmpty) return [];
    
    try {
      final params = {
        'q': query,
        'format': 'json',
        'addressdetails': '1',
        'limit': '10',
        'countrycodes': 'vn', // Focus on Vietnam
      };
      
      if (near != null) {
        params['viewbox'] = '${near.longitude - 0.5},${near.latitude + 0.5},${near.longitude + 0.5},${near.latitude - 0.5}';
        params['bounded'] = '0';
      }

      final uri = Uri.parse('${AppConfig.nominatimBaseUrl}/search').replace(
        queryParameters: params,
      );

      final response = await _client.get(uri, headers: {
        'User-Agent': 'MapsApp/1.0',
      });

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((item) => Place.fromNominatim(item)).toList();
      }
    } catch (e) {
      print('Search places error: $e');
    }
    return [];
  }

  /// Reverse geocode - get place from coordinates
  Future<Place?> reverseGeocode(LatLng location) async {
    try {
      final uri = Uri.parse('${AppConfig.nominatimBaseUrl}/reverse').replace(
        queryParameters: {
          'lat': location.latitude.toString(),
          'lon': location.longitude.toString(),
          'format': 'json',
          'addressdetails': '1',
        },
      );

      final response = await _client.get(uri, headers: {
        'User-Agent': 'MapsApp/1.0',
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['error'] == null) {
          return Place.fromNominatim(data);
        }
      }
    } catch (e) {
      print('Reverse geocode error: $e');
    }
    return null;
  }

  /// Get directions using OSRM
  Future<RouteInfo?> getDirections({
    required LatLng origin,
    required LatLng destination,
    String profile = 'driving', // driving, walking, cycling
  }) async {
    try {
      final coordinates = '${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';
      
      final uri = Uri.parse('${AppConfig.osrmBaseUrl}/route/v1/$profile/$coordinates').replace(
        queryParameters: {
          'overview': 'full',
          'geometries': 'geojson',
          'steps': 'true',
        },
      );

      final response = await _client.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['code'] == 'Ok' && data['routes'].isNotEmpty) {
          final route = data['routes'][0];
          final geometry = route['geometry']['coordinates'] as List;
          final legs = route['legs'] as List;
          
          // Parse route points
          final points = geometry.map<LatLng>((coord) {
            return LatLng(coord[1].toDouble(), coord[0].toDouble());
          }).toList();
          
          // Parse distance and duration
          final distanceMeters = route['distance'].toDouble();
          final durationSeconds = route['duration'].toDouble();
          
          // Parse steps
          final steps = <RouteStep>[];
          for (final leg in legs) {
            for (final step in leg['steps']) {
              final maneuver = step['maneuver'];
              steps.add(RouteStep(
                instruction: _getInstruction(maneuver, step['name'] ?? ''),
                distanceMeters: step['distance'].toDouble(),
                distanceText: _formatDistance(step['distance'].toDouble()),
                location: LatLng(
                  maneuver['location'][1].toDouble(),
                  maneuver['location'][0].toDouble(),
                ),
              ));
            }
          }
          
          return RouteInfo(
            points: points,
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            distanceText: _formatDistance(distanceMeters),
            durationText: _formatDuration(durationSeconds),
            steps: steps,
          );
        }
      }
    } catch (e) {
      print('Get directions error: $e');
    }
    return null;
  }

  String _getInstruction(Map<String, dynamic> maneuver, String streetName) {
    final type = maneuver['type'] ?? '';
    final modifier = maneuver['modifier'] ?? '';
    
    String instruction = '';
    
    switch (type) {
      case 'depart':
        instruction = 'Bắt đầu đi';
        break;
      case 'arrive':
        instruction = 'Đến nơi';
        break;
      case 'turn':
        if (modifier == 'left') {
          instruction = 'Rẽ trái';
        } else if (modifier == 'right') {
          instruction = 'Rẽ phải';
        } else if (modifier == 'slight left') {
          instruction = 'Chếch trái';
        } else if (modifier == 'slight right') {
          instruction = 'Chếch phải';
        } else if (modifier == 'sharp left') {
          instruction = 'Rẽ gắt trái';
        } else if (modifier == 'sharp right') {
          instruction = 'Rẽ gắt phải';
        } else if (modifier == 'uturn') {
          instruction = 'Quay đầu';
        } else {
          instruction = 'Tiếp tục';
        }
        break;
      case 'new name':
      case 'continue':
        instruction = 'Tiếp tục đi';
        break;
      case 'merge':
        instruction = 'Nhập làn';
        break;
      case 'roundabout':
        instruction = 'Đi vào vòng xuyến';
        break;
      case 'exit roundabout':
        instruction = 'Rời vòng xuyến';
        break;
      case 'fork':
        if (modifier == 'left') {
          instruction = 'Đi theo nhánh trái';
        } else {
          instruction = 'Đi theo nhánh phải';
        }
        break;
      default:
        instruction = 'Tiếp tục';
    }
    
    if (streetName.isNotEmpty && type != 'arrive') {
      instruction += ' vào $streetName';
    }
    
    return instruction;
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.toInt()} m';
  }

  String _formatDuration(double seconds) {
    final minutes = (seconds / 60).round();
    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final mins = minutes % 60;
      if (mins == 0) {
        return '$hours giờ';
      }
      return '$hours giờ $mins phút';
    }
    return '$minutes phút';
  }

  void dispose() {
    _client.close();
  }
}
