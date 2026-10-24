import 'package:plaza/core/utils/currency_helper.dart';

class PlazaShareFormatter {
  /// Format housing listing for WhatsApp class groups
  static String formatHousing({
    required String title,
    required int rentAmount,
    required String rentPeriod,
    String? address,
    bool noSuddenIncrement = false,
    bool hasVideo = false,
    required String deepLink,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('🏠 *$title* - FULAFIA Campus Accommodation');
    buffer.writeln('💰 Rent: ${PlazaCurrency.format(rentAmount)} / $rentPeriod (0% Agent Fee)');
    if (address != null && address.isNotEmpty) {
      buffer.writeln('📍 Location: $address');
    }
    buffer.writeln('🛡️ Zero-Inspection-Fee Guarantee • No advance viewing money');
    if (hasVideo) {
      buffer.writeln('🎥 Guided Video Tour available on Plaza');
    }
    if (noSuddenIncrement) {
      buffer.writeln('🤝 Stable Rent Pledge verified');
    }
    buffer.writeln();
    buffer.writeln('👉 View verified photos, map & contact caretaker directly on Plaza:');
    buffer.writeln(deepLink);
    return buffer.toString().trim();
  }

  /// Format marketplace item for WhatsApp status and groups
  static String formatMarketplace({
    required String title,
    required num price,
    String? condition,
    String? location,
    required String deepLink,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('📦 *$title* for sale on Campus!');
    buffer.writeln('💵 Price: ${PlazaCurrency.format(price.toInt())}');
    if (condition != null && condition.isNotEmpty) {
      buffer.writeln('✨ Condition: $condition');
    }
    buffer.writeln('📍 Safe Trade Spot: ${location ?? "FULAFIA Campus Safe-Trade Zone"}');
    buffer.writeln('🤝 Verified Student Seller • Escrow PIN Protected');
    buffer.writeln();
    buffer.writeln('👉 Inspect photos & make instant offer on Plaza:');
    buffer.writeln(deepLink);
    return buffer.toString().trim();
  }

  /// Format roommate matching request
  static String formatRoommate({
    required String name,
    required String lodgeName,
    required int budget,
    String? department,
    String? gender,
    required String deepLink,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('🤝 *Roommate Needed for FULAFIA Student!*');
    buffer.writeln('👤 Student: $name${department != null ? " ($department)" : ""}');
    buffer.writeln('🏠 Lodge: $lodgeName');
    buffer.writeln('💵 Split Share: ${PlazaCurrency.format(budget)}');
    if (gender != null) {
      buffer.writeln('🎯 Preference: $gender roommate');
    }
    buffer.writeln('🛡️ Student ID Verified on Plaza Campus OS');
    buffer.writeln();
    buffer.writeln('👉 View full room photos & connect on Plaza:');
    buffer.writeln(deepLink);
    return buffer.toString().trim();
  }

  /// Format past question / study material
  static String formatStudyMaterial({
    required String courseCode,
    required String courseTitle,
    required String faculty,
    required String materialType,
    required String fileSize,
    required String deepLink,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('📚 *$courseCode: $courseTitle*');
    buffer.writeln('🎓 FULAFIA $faculty • $materialType');
    buffer.writeln('⚡ 100% Free Offline PDF Download ($fileSize)');
    buffer.writeln('📖 Upvoted by course reps & exam study groups');
    buffer.writeln();
    buffer.writeln('👉 Download free past question on Plaza Academic Vault:');
    buffer.writeln(deepLink);
    return buffer.toString().trim();
  }
}
