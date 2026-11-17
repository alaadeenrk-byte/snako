/// Google Maps settings shared by the three apps.
class MapsConfig {
  /// Browser key for Maps JavaScript, Places (New) and Routes. Restrict it to
  /// the app domains in Google Cloud Console. Override at build time with
  /// --dart-define=GOOGLE_MAPS_API_KEY=...
  static const String apiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyAe2Zz6gY3Wb0-HhfFzXwpg1cVok-xW3Ks',
  );

  /// Address search is limited to Algeria.
  static const String regionCode = 'dz';

  /// Algiers, used when no location is known yet.
  static const double defaultLatitude = 36.7538;
  static const double defaultLongitude = 3.0588;

  /// Rough bounding box of Algeria, to catch placeholder or test locations.
  static bool isInAlgeria(double latitude, double longitude) =>
      latitude > 18.9 && latitude < 37.6 && longitude > -8.7 && longitude < 12.0;
}
