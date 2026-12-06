import 'dart:convert';
import 'dart:typed_data';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'device_auth_service.dart';

class AnalyticsService {
  // Private constructor
  AnalyticsService._();

  // Singleton instance
  static final AnalyticsService instance = AnalyticsService._();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  // Getter for the NavigatorObserver (used in MaterialApp)
  FirebaseAnalyticsObserver get observer =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  static const _prefKey = 'analyticsEnabled';

  /// Whether the user allows usage analytics (on by default; switchable in
  /// App Settings). Off means: no Firebase events, no location, and no scan
  /// record mirrored to the backend.
  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    await _analytics.setAnalyticsCollectionEnabled(enabled);
  }

  /// Applies the stored choice to Firebase. Deliberately does **not** ask for
  /// location: the privacy policy promises location is only read when the
  /// user performs a check, so the prompt belongs there.
  Future<void> init() async {
    await _analytics.setAnalyticsCollectionEnabled(await isEnabled());
  }

  /// Approximate position for a check: low accuracy, then rounded to two
  /// decimal places (~1 km) before it leaves this method. Never precise GPS.
  Future<({double lat, double lng})?> _getApproximateLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      double round2(double v) => (v * 100).roundToDouble() / 100;
      return (lat: round2(pos.latitude), lng: round2(pos.longitude));
    } catch (_) {
      return null;
    }
  }

  // Log a custom event
  Future<void> logCustomEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    await _analytics.logEvent(name: name, parameters: parameters);
  }

  Future<void> logDrugScan({
    required String drugName,
    required String regNumber,
    required String status,
    String? source,
  }) async {
    // Generate once here so a 401-refresh retry in authenticatedPost reuses
    // the same code and avoids creating a duplicate backend scan record.
    final uniqueCode = const Uuid().v4();

    if (!await isEnabled()) return;

    final pos = await _getApproximateLocation();
    String region = await _getRegion(pos);

    // Region only — coordinates and the device's user id are not sent to
    // Firebase.
    await _analytics.logEvent(
      name: 'drug_scan',
      parameters: {
        'drug_name': drugName,
        'reg_number': regNumber,
        'status': status,
        'source': '$source',
        'region': region,
      },
    );

    // Mirror the scan to the backend for server-side attribution.
    // Non-fatal: a backend failure must not break the scan flow.
    _postScanToBackend(
      drugName: drugName,
      regNumber: regNumber,
      status: status,
      source: source,
      pos: pos,
      region: region,
      uniqueCode: uniqueCode,
    ).catchError((Object e) async {
      await Sentry.captureException(e);
    });
  }

  Future<void> _postScanToBackend({
    required String drugName,
    required String regNumber,
    required String status,
    String? source,
    ({double lat, double lng})? pos,
    required String region,
    required String uniqueCode,
  }) async {
    final timestamp = DateTime.now().toIso8601String();

    final bodyBytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'drug_name': drugName,
          'status': status,
          'unique_code': uniqueCode,
          'timestamp': timestamp,
          'reg_number': regNumber,
          'latitude': pos?.lat.toString(),
          'longitude': pos?.lng.toString(),
          'region': region,
          'source': source,
        }),
      ),
    );

    await DeviceAuthService.instance.authenticatedPost(
      '/v1/analytics/scan',
      bodyBytes,
    );
  }

  Future<String> _getRegion(({double lat, double lng})? pos) async {
    String region = "Unknown";

    if (pos != null) {
      try {
        // Reverse geocode the coordinates to get the Region name
        List<Placemark> placemarks = await placemarkFromCoordinates(
          pos.lat,
          pos.lng,
        );

        if (placemarks.isNotEmpty) {
          // 'administrativeArea' usually maps to the Region (e.g., Ashanti Region)
          region = placemarks.first.administrativeArea ?? "Unknown";
        }
      } catch (e) {
        await Sentry.captureException(e);
      }
    }
    return region;
  }

  // Log screen views manually (useful if not using the observer)
  Future<void> setCurrentScreen(String screenName) async {
    await _analytics.logScreenView(screenName: screenName);
  }

  // Set User Properties (e.g., user_type: 'premium')
  Future<void> setUserProperty({
    required String name,
    required String value,
  }) async {
    await _analytics.setUserProperty(name: name, value: value);
  }
}
