import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../models/campus_model.dart';

class CampusZone {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String description;

  const CampusZone({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.description,
  });

  LatLng get position => LatLng(latitude, longitude);
}

class CampusConfig {
  static const List<String> defaultMeetupSpots = [
    'Main Library Gate',
    'Senate Building',
    'Main Campus Gate',
    'Faculty of Science Complex',
  ];

  static const List<CampusZone> fulafiaZones = [
    CampusZone(
      id: 'north_gate',
      name: 'North Gate (Main Entrance)',
      latitude: 8.5120,
      longitude: 8.5240,
      description: 'Major transport hub, commercial strip & main gate along Makurdi Road',
    ),
    CampusZone(
      id: 'gandu',
      name: 'Gandu Student Village',
      latitude: 8.5010,
      longitude: 8.5180,
      description: 'Largest student residential lodge community near campus',
    ),
    CampusZone(
      id: 'maraba',
      name: 'Maraba Akunza',
      latitude: 8.4950,
      longitude: 8.5140,
      description: 'High-density off-campus self-contains, shops & eateries',
    ),
    CampusZone(
      id: 'permanent_site',
      name: 'Permanent Site (Senate / Library)',
      latitude: 8.5060,
      longitude: 8.5227,
      description: 'Central academic faculties, lecture complexes & admin buildings',
    ),
    CampusZone(
      id: 'college_of_medicine',
      name: 'College of Medicine / DASH',
      latitude: 8.4890,
      longitude: 8.5160,
      description: 'Dalhatu Araf Specialist Hospital & medical students campus',
    ),
    CampusZone(
      id: 'take_off_campus',
      name: 'Take-Off Campus (Town Site)',
      latitude: 8.4980,
      longitude: 8.5110,
      description: 'Initial university campus & central Lafia town hub',
    ),
  ];

  /// Returns standard popular zones for a campus
  static List<CampusZone> getZonesForCampus(CampusModel campus) {
    if (campus.id == 'fulafia') {
      return fulafiaZones;
    }
    // Generic fallback zones around any university campus center
    return [
      CampusZone(
        id: 'main_gate',
        name: '${campus.shortName} Main Gate',
        latitude: campus.latitude + 0.002,
        longitude: campus.longitude + 0.001,
        description: 'Main campus entry & security gate',
      ),
      CampusZone(
        id: 'campus_center',
        name: '${campus.shortName} Academic Core',
        latitude: campus.latitude,
        longitude: campus.longitude,
        description: 'Central university libraries & lecture theaters',
      ),
      CampusZone(
        id: 'student_hostels',
        name: 'Off-Campus Student Area',
        latitude: campus.latitude - 0.003,
        longitude: campus.longitude - 0.002,
        description: 'Surrounding student lodges & residential area',
      ),
    ];
  }

  /// Returns recommended safe meetup spots for trading on a given campus
  static List<String> getMeetupSpotsForCampus(CampusModel campus) {
    if (campus.meetupSpots.isNotEmpty) {
      return campus.meetupSpots;
    }
    return defaultMeetupSpots;
  }

  /// Resolves coordinates from text (Gandu, Maraba, North Gate) with deterministic natural jitter
  static LatLng resolveCoordinatesForText(
    String? text, {
    required CampusModel campus,
    int seed = 0,
  }) {
    final lower = (text ?? '').toLowerCase();
    double baseLat = campus.latitude;
    double baseLng = campus.longitude;

    if (lower.contains('gandu')) {
      baseLat = 8.5010;
      baseLng = 8.5180;
    } else if (lower.contains('maraba') || lower.contains('mararaba')) {
      baseLat = 8.4950;
      baseLng = 8.5140;
    } else if (lower.contains('north gate') || lower.contains('main gate') || lower.contains('gate')) {
      baseLat = 8.5120;
      baseLng = 8.5240;
    } else if (lower.contains('medicine') || lower.contains('hospital') || lower.contains('dash')) {
      baseLat = 8.4890;
      baseLng = 8.5160;
    } else if (lower.contains('take-off') || lower.contains('town')) {
      baseLat = 8.4980;
      baseLng = 8.5110;
    }

    // Apply slight pseudo-random scatter (~30-80 meters) so pins don't overlap completely
    final angle = ((seed * 137.5) % 360) * (math.pi / 180);
    final distance = 0.0006 + ((seed % 5) * 0.0003); // ~60-120 meters
    final jitterLat = distance * math.cos(angle);
    final jitterLng = distance * math.sin(angle);

    return LatLng(baseLat + jitterLat, baseLng + jitterLng);
  }
}
