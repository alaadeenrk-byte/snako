import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_utils/shared_utils.dart';

/// One address suggestion from Google Places.
class PlaceSuggestion {
  final String placeId;
  final String mainText;
  final String secondaryText;

  const PlaceSuggestion({
    required this.placeId,
    required this.mainText,
    required this.secondaryText,
  });

  String get fullText =>
      secondaryText.isEmpty ? mainText : '$mainText, $secondaryText';
}

/// A resolved place: the address Google shows for it and its coordinates.
class PlaceLocation {
  final String address;
  final double latitude;
  final double longitude;
  final String? placeId;

  const PlaceLocation({
    required this.address,
    required this.latitude,
    required this.longitude,
    this.placeId,
  });
}

/// Address search and lookup with Google Places (New), limited to Algeria.
class PlacesService {
  static const _host = 'places.googleapis.com';

  /// Groups the keystrokes of one search with its final lookup, which Google
  /// bills as a single session.
  static String newSessionToken() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }

  static Map<String, String> _headers(String fieldMask) => {
    'Content-Type': 'application/json',
    'X-Goog-Api-Key': MapsConfig.apiKey,
    'X-Goog-FieldMask': fieldMask,
  };

  static const _timeout = Duration(seconds: 10);

  /// Google adds invisible direction marks (like U+200E) to addresses.
  /// They show nothing and only confuse text layout, so they are removed.
  static String cleanText(String text) =>
      text.replaceAll(RegExp('[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]'), '').trim();

  /// Suggestions for what the user has typed so far.
  static Future<List<PlaceSuggestion>> autocomplete(
    String input, {
    required String sessionToken,
    String languageCode = 'fr',
    double? nearLatitude,
    double? nearLongitude,
  }) async {
    final text = input.trim();
    if (text.length < 2) return const [];

    final body = <String, dynamic>{
      'input': text,
      'includedRegionCodes': [MapsConfig.regionCode],
      'languageCode': languageCode,
      'sessionToken': sessionToken,
    };
    if (nearLatitude != null && nearLongitude != null) {
      body['locationBias'] = {
        'circle': {
          'center': {'latitude': nearLatitude, 'longitude': nearLongitude},
          'radius': 30000.0,
        },
      };
    }

    final response = await http.post(
      Uri.https(_host, '/v1/places:autocomplete'),
      headers: _headers(
        'suggestions.placePrediction.placeId,'
        'suggestions.placePrediction.structuredFormat',
      ),
      body: jsonEncode(body),
    ).timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('Address search failed (${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final suggestions = (data['suggestions'] as List?) ?? const [];
    return [
      for (final item in suggestions)
        if ((item as Map)['placePrediction'] case final Map prediction)
          PlaceSuggestion(
            placeId: prediction['placeId'] as String,
            mainText: cleanText(
              (prediction['structuredFormat']?['mainText']?['text']
                      as String?) ??
                  '',
            ),
            secondaryText: cleanText(
              (prediction['structuredFormat']?['secondaryText']?['text']
                      as String?) ??
                  '',
            ),
          ),
    ];
  }

  /// The address and coordinates of a suggestion the user picked.
  static Future<PlaceLocation> details(
    String placeId, {
    String? sessionToken,
    String languageCode = 'fr',
  }) async {
    final response = await http.get(
      Uri.https(_host, '/v1/places/$placeId', {
        'languageCode': languageCode,
        if (sessionToken != null) 'sessionToken': sessionToken,
      }),
      headers: _headers('formattedAddress,location'),
    ).timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('Address lookup failed (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final location = data['location'] as Map<String, dynamic>;
    return PlaceLocation(
      address: cleanText(data['formattedAddress'] as String? ?? ''),
      latitude: (location['latitude'] as num).toDouble(),
      longitude: (location['longitude'] as num).toDouble(),
      placeId: placeId,
    );
  }

  /// The nearest known address to a point, for "use my location" and for
  /// moving the pin on the map. Returns null when Google has nothing close.
  static Future<String?> addressNear(
    double latitude,
    double longitude, {
    String languageCode = 'fr',
  }) async {
    final response = await http.post(
      Uri.https(_host, '/v1/places:searchNearby'),
      headers: _headers('places.formattedAddress'),
      body: jsonEncode({
        'maxResultCount': 1,
        'rankPreference': 'DISTANCE',
        'languageCode': languageCode,
        'locationRestriction': {
          'circle': {
            'center': {'latitude': latitude, 'longitude': longitude},
            'radius': 150.0,
          },
        },
      }),
    ).timeout(_timeout);
    if (response.statusCode != 200) return null;
    final places =
        (jsonDecode(response.body) as Map<String, dynamic>)['places'] as List?;
    if (places == null || places.isEmpty) return null;
    final address = (places.first as Map)['formattedAddress'] as String?;
    return address == null ? null : cleanText(address);
  }

  /// Best match for free text, used when an address was typed rather than
  /// picked from the suggestions.
  static Future<PlaceLocation?> findAddress(String address) async {
    final token = newSessionToken();
    final suggestions = await autocomplete(address, sessionToken: token);
    if (suggestions.isEmpty) return null;
    return details(suggestions.first.placeId, sessionToken: token);
  }
}
