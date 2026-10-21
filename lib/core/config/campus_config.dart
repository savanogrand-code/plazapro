import '../models/campus_model.dart';

class CampusConfig {
  static const List<String> defaultMeetupSpots = [
    'Main Library Gate',
    'Senate Building',
    'Main Campus Gate',
    'Faculty of Science Complex',
  ];

  /// Returns recommended safe meetup spots for trading on a given campus
  static List<String> getMeetupSpotsForCampus(CampusModel campus) {
    if (campus.meetupSpots.isNotEmpty) {
      return campus.meetupSpots;
    }
    return defaultMeetupSpots;
  }
}
