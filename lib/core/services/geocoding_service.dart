import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class GeocodingService {
  static final GeocodingService _instance = GeocodingService._internal();
  factory GeocodingService() => _instance;
  GeocodingService._internal();

  /// All 64 districts of Bangladesh with approximate center coordinates (lat, lng).
  static const Map<String, ({double lat, double lng})> bangladeshDistricts = {
    'Bagerhat': (lat: 22.6516, lng: 89.7859),
    'Bandarban': (lat: 22.1953, lng: 92.2184),
    'Barguna': (lat: 22.1592, lng: 90.1256),
    'Barishal': (lat: 22.7010, lng: 90.3535),
    'Bhola': (lat: 22.6859, lng: 90.6482),
    'Bogura': (lat: 24.8465, lng: 89.3773),
    'Brahmanbaria': (lat: 23.9571, lng: 91.1119),
    'Chandpur': (lat: 23.2333, lng: 90.6713),
    'Chapainawabganj': (lat: 24.5965, lng: 88.2775),
    'Chattogram': (lat: 22.3569, lng: 91.7832),
    'Chuadanga': (lat: 23.6402, lng: 88.8418),
    'Cox\'s Bazar': (lat: 21.4272, lng: 92.0058),
    'Cumilla': (lat: 23.4607, lng: 91.1809),
    'Dhaka': (lat: 23.8103, lng: 90.4125),
    'Dinajpur': (lat: 25.6279, lng: 88.6332),
    'Faridpur': (lat: 23.6071, lng: 89.8429),
    'Feni': (lat: 23.0159, lng: 91.3976),
    'Gaibandha': (lat: 25.3288, lng: 89.5281),
    'Gazipur': (lat: 23.9999, lng: 90.4203),
    'Gopalganj': (lat: 23.0051, lng: 89.8266),
    'Habiganj': (lat: 24.3749, lng: 91.4155),
    'Jamalpur': (lat: 24.9375, lng: 89.9378),
    'Jashore': (lat: 23.1634, lng: 89.2182),
    'Jhalokati': (lat: 22.6406, lng: 90.1987),
    'Jhenaidah': (lat: 23.5450, lng: 89.1726),
    'Joypurhat': (lat: 25.0968, lng: 89.0227),
    'Khagrachhari': (lat: 23.1193, lng: 91.9847),
    'Khulna': (lat: 22.8456, lng: 89.5403),
    'Kishoreganj': (lat: 24.4449, lng: 90.7766),
    'Kurigram': (lat: 25.8054, lng: 89.6362),
    'Kushtia': (lat: 23.9013, lng: 89.1205),
    'Lakshmipur': (lat: 22.9447, lng: 90.8282),
    'Lalmonirhat': (lat: 25.9923, lng: 89.2847),
    'Madaripur': (lat: 23.1641, lng: 90.1897),
    'Magura': (lat: 23.4873, lng: 89.4199),
    'Manikganj': (lat: 23.8644, lng: 90.0047),
    'Meherpur': (lat: 23.7622, lng: 88.6318),
    'Moulvibazar': (lat: 24.4829, lng: 91.7774),
    'Munshiganj': (lat: 23.5422, lng: 90.5305),
    'Mymensingh': (lat: 24.7471, lng: 90.4203),
    'Naogaon': (lat: 24.7936, lng: 88.9318),
    'Narail': (lat: 23.1725, lng: 89.5127),
    'Narayanganj': (lat: 23.6238, lng: 90.5000),
    'Narsingdi': (lat: 23.9322, lng: 90.7154),
    'Natore': (lat: 24.4206, lng: 89.0003),
    'Netrokona': (lat: 24.8710, lng: 90.7279),
    'Nilphamari': (lat: 25.9318, lng: 88.8560),
    'Noakhali': (lat: 22.8696, lng: 91.0994),
    'Pabna': (lat: 24.0064, lng: 89.2372),
    'Panchagarh': (lat: 26.3411, lng: 88.5542),
    'Patuakhali': (lat: 22.3596, lng: 90.3299),
    'Pirojpur': (lat: 22.5841, lng: 89.9720),
    'Rajbari': (lat: 23.7574, lng: 89.6445),
    'Rajshahi': (lat: 24.3745, lng: 88.6042),
    'Rangamati': (lat: 22.7324, lng: 92.2985),
    'Rangpur': (lat: 25.7439, lng: 89.2752),
    'Satkhira': (lat: 22.7185, lng: 89.0705),
    'Shariatpur': (lat: 23.2423, lng: 90.4348),
    'Sherpur': (lat: 25.0205, lng: 90.0153),
    'Sirajganj': (lat: 24.4534, lng: 89.7007),
    'Sunamganj': (lat: 25.0658, lng: 91.3950),
    'Sylhet': (lat: 24.8949, lng: 91.8687),
    'Tangail': (lat: 24.2513, lng: 89.9167),
    'Thakurgaon': (lat: 26.0337, lng: 88.4617),
  };

  /// Common spelling aliases for Bangladesh districts.
  static const Map<String, String> _districtAliases = {
    'bogra': 'Bogura',
    'chittagong': 'Chattogram',
    'comilla': 'Cumilla',
    'jessore': 'Jashore',
    'barisal': 'Barishal',
    'coxs bazar': 'Cox\'s Bazar',
    'coxsbazar': 'Cox\'s Bazar',
    'chapai nawabganj': 'Chapainawabganj',
    'nawabganj': 'Chapainawabganj',
    'khagrachari': 'Khagrachhari',
    'jhalokathi': 'Jhalokati',
    'jhalakathi': 'Jhalokati',
  };

  /// Returns known center coordinates for a Bangladesh district name if matched.
  Map<String, double>? getDistrictCoordinates(String district) {
    final normalized = district.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    final aliased = _districtAliases[normalized];
    if (aliased != null) {
      final coords = bangladeshDistricts[aliased];
      if (coords != null) {
        return {'latitude': coords.lat, 'longitude': coords.lng};
      }
    }

    for (final entry in bangladeshDistricts.entries) {
      if (entry.key.toLowerCase() == normalized) {
        return {'latitude': entry.value.lat, 'longitude': entry.value.lng};
      }
    }
    return null;
  }

  /// Convert coordinates (latitude, longitude) to readable address string via Nominatim.
  Future<String?> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'format': 'json',
      });
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 8));
      request.headers.set('User-Agent', 'ChashiBhaiApp/1.0');
      request.headers.set('Accept', 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final display = decoded['display_name']?.toString().trim();
          if (display != null && display.isNotEmpty) {
            return display;
          }
        }
      }
      return null;
    } catch (e) {
      debugPrint('Reverse geocoding error: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Finds a Bangladesh district name inside free text (e.g. "Gazipur District").
  String? matchDistrict(String text) {
    final lower = text.toLowerCase();
    for (final name in bangladeshDistricts.keys) {
      if (lower.contains(name.toLowerCase())) return name;
    }
    for (final entry in _districtAliases.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return null;
  }

  /// Nearest known Bangladesh district centre to a coordinate.
  String? nearestDistrict(double latitude, double longitude) {
    String? nearest;
    double best = double.infinity;
    bangladeshDistricts.forEach((name, c) {
      final d = (c.lat - latitude) * (c.lat - latitude) +
          (c.lng - longitude) * (c.lng - longitude);
      if (d < best) {
        best = d;
        nearest = name;
      }
    });
    return nearest;
  }

  /// Reverse geocodes a map point into a readable address and a matched district.
  Future<({String? address, String? district})> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    final address = await getAddressFromCoordinates(latitude, longitude);
    String? district = address != null ? matchDistrict(address) : null;
    if (district == null) {
      // Fall back to the nearest known district centre.
      double best = double.infinity;
      bangladeshDistricts.forEach((name, c) {
        final d = (c.lat - latitude) * (c.lat - latitude) +
            (c.lng - longitude) * (c.lng - longitude);
        if (d < best) {
          best = d;
          district = name;
        }
      });
    }
    return (address: address, district: district);
  }

  /// Convert address + optional district string to coordinates via OpenStreetMap Nominatim,
  /// falling back to the Bangladesh district center if online lookup yields no result.
  Future<Map<String, double>?> getCoordinatesFromAddress(
    String address, {
    String? district,
  }) async {
    final cleanAddress = address.trim();
    final cleanDistrict = district?.trim() ?? '';
    final queryParts = <String>[
      if (cleanAddress.isNotEmpty) cleanAddress,
      if (cleanDistrict.isNotEmpty &&
          !cleanAddress.toLowerCase().contains(cleanDistrict.toLowerCase()))
        cleanDistrict,
      'Bangladesh',
    ];

    if (queryParts.length > 1) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': queryParts.join(', '),
          'format': 'json',
          'limit': '1',
          'countrycodes': 'bd',
        });
        final request =
            await client.getUrl(uri).timeout(const Duration(seconds: 8));
        request.headers.set('User-Agent', 'ChashiBhaiApp/1.0');
        request.headers.set('Accept', 'application/json');
        final response =
            await request.close().timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final body = await response.transform(utf8.decoder).join();
          final decoded = jsonDecode(body);
          if (decoded is List && decoded.isNotEmpty) {
            final first = decoded.first;
            if (first is Map<String, dynamic>) {
              final lat = double.tryParse(first['lat']?.toString() ?? '');
              final lon = double.tryParse(first['lon']?.toString() ?? '');
              if (lat != null && lon != null) {
                return {
                  'latitude': double.parse(lat.toStringAsFixed(6)),
                  'longitude': double.parse(lon.toStringAsFixed(6)),
                };
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Forward geocoding error: $e');
      } finally {
        client.close(force: true);
      }
    }

    // Fallback to known district coordinates if Nominatim didn't return a match
    if (cleanDistrict.isNotEmpty) {
      final districtCoords = getDistrictCoordinates(cleanDistrict);
      if (districtCoords != null) return districtCoords;
    }

    return null;
  }
}
