import '../models/roommate_model.dart';

class CompatibilityResult {
  final int scorePercentage;
  final List<String> matchingHighlights;
  final List<String> frictionPoints;
  final String verdict;

  const CompatibilityResult({
    required this.scorePercentage,
    required this.matchingHighlights,
    required this.frictionPoints,
    required this.verdict,
  });
}

class CompatibilityCalculator {
  static CompatibilityResult calculate(
    RoommateHabits userHabits,
    RoommateHabits candidateHabits,
  ) {
    int score = 50; // base compatibility
    final matchingHighlights = <String>[];
    final frictionPoints = <String>[];

    // 1. Sleep Schedule (20 pts)
    if (userHabits.sleep == candidateHabits.sleep) {
      score += 20;
      if (userHabits.sleep == 'night_owl') {
        matchingHighlights.add('Both Night Owls 🌙 (Late night study)');
      } else if (userHabits.sleep == 'early_bird') {
        matchingHighlights.add('Both Early Birds 🌅 (Quiet nights)');
      } else {
        matchingHighlights.add('Flexible Sleep Schedules ⏰');
      }
    } else if (userHabits.sleep == 'flexible' || candidateHabits.sleep == 'flexible') {
      score += 10;
    } else {
      score -= 10;
      frictionPoints.add('Opposite sleep cycles (Early Bird vs Night Owl)');
    }

    // 2. Cleanliness (20 pts)
    if (userHabits.cleanliness == candidateHabits.cleanliness) {
      score += 20;
      if (userHabits.cleanliness == 'neat') {
        matchingHighlights.add('Both prioritize Ultra-Neat spaces 🧼');
      } else {
        matchingHighlights.add('Similar cleanliness standards ✨');
      }
    } else if ((userHabits.cleanliness == 'neat' && candidateHabits.cleanliness == 'relaxed') ||
        (userHabits.cleanliness == 'relaxed' && candidateHabits.cleanliness == 'neat')) {
      score -= 15;
      frictionPoints.add('Different tidiness habits (Neat vs Relaxed)');
    } else {
      score += 8;
    }

    // 3. Study Noise (15 pts)
    if (userHabits.studyNoise == candidateHabits.studyNoise) {
      score += 15;
      if (userHabits.studyNoise == 'silent') {
        matchingHighlights.add('Shared preference for Silent Study 🤫');
      } else {
        matchingHighlights.add('Compatible study noise tolerance 🎧');
      }
    } else if (userHabits.studyNoise == 'silent' && candidateHabits.studyNoise == 'music_ok') {
      score -= 10;
      frictionPoints.add('Study noise preference mismatch');
    } else {
      score += 5;
    }

    // 4. Visitors & Privacy (15 pts)
    if (userHabits.visitors == candidateHabits.visitors) {
      score += 15;
      if (userHabits.visitors == 'no_overnight') {
        matchingHighlights.add('Both prefer No Overnight Guests 🚫');
      } else {
        matchingHighlights.add('Aligned visitor & guest rules 👥');
      }
    } else if ((userHabits.visitors == 'no_overnight' && candidateHabits.visitors == 'welcome') ||
        (userHabits.visitors == 'welcome' && candidateHabits.visitors == 'no_overnight')) {
      score -= 15;
      frictionPoints.add('Visitor rules conflict (Private vs Frequent guests)');
    } else {
      score += 5;
    }

    // 5. Cooking & Grocery Sharing (15 pts)
    if (userHabits.cooking == candidateHabits.cooking) {
      score += 15;
      if (userHabits.cooking == 'cook_together') {
        matchingHighlights.add('Cook together & split grocery bills 🍲');
      } else {
        matchingHighlights.add('Independent meal preferences 🍳');
      }
    } else {
      score += 5;
    }

    // Clamp score between 25% and 99%
    final finalScore = score.clamp(25, 99);

    String verdict = 'Good Match';
    if (finalScore >= 85) {
      verdict = '🔥 Exceptional Roomie Match!';
    } else if (finalScore >= 70) {
      verdict = '⚡ High Compatibility';
    } else if (finalScore >= 50) {
      verdict = '🤝 Moderate Match';
    } else {
      verdict = '⚠️ Potential Habit Conflicts';
    }

    return CompatibilityResult(
      scorePercentage: finalScore,
      matchingHighlights: matchingHighlights,
      frictionPoints: frictionPoints,
      verdict: verdict,
    );
  }
}
