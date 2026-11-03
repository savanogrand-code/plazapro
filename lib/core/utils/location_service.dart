import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/campus_model.dart';

final locationProvider = FutureProvider<Position?>((ref) async {
  bool serviceEnabled;
  LocationPermission permission;

  serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    return null; // Location services are not enabled
  }

  permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      return null;
    }
  }

  if (permission == LocationPermission.deniedForever) {
    return null;
  }

  return await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
  );
});

class LocationUtils {
  static const double campusLat = 8.5060;
  static const double campusLng = 8.5227;

  static double? distanceInKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2) / 1000;
  }

  /// Calculates distance in km from a location to a specific campus center
  static double? distanceToCampusInKm({
    required double lat,
    required double lng,
    required CampusModel campus,
  }) {
    return distanceInKm(campus.latitude, campus.longitude, lat, lng);
  }

  /// Formats distance into a clean student-friendly badge string
  static String formatDistance(double? km) {
    if (km == null) return 'Distance unavailable';
    if (km < 1.0) {
      final meters = (km * 1000).round();
      return '$meters m to gate';
    }
    return '${km.toStringAsFixed(1)} km to gate';
  }

  /// Estimates walking time from distance in km (~12.5 mins per km)
  static int estimateWalkingMinutes(double km) {
    return (km * 12.5).round();
  }

  /// Formats clean commute summary e.g. "450m • ~6 mins walk to gate"
  static String formatCommuteGuidance(double? km) {
    if (km == null) return 'Distance unavailable';
    final mins = estimateWalkingMinutes(km);
    if (km < 1.0) {
      final meters = (km * 1000).round();
      return '$meters m • ~$mins mins walk to gate';
    }
    return '${km.toStringAsFixed(1)} km • ~$mins mins walk';
  }

  /// Launches external native map walking directions
  static Future<bool> openWalkingDirections(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=walking');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
    return false;
  }
}
