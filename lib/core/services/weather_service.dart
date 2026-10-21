import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../models/campus_model.dart';
import '../providers/campus_provider.dart';

class CampusWeather {
  final double temperature;
  final int humidity;
  final String condition;
  final String icon;
  final String tip;

  CampusWeather({
    required this.temperature,
    required this.humidity,
    required this.condition,
    required this.icon,
    required this.tip,
  });

  factory CampusWeather.fallback([CampusModel? campus]) {
    final hour = DateTime.now().hour;
    final isDay = hour >= 6 && hour < 18;
    final campusName = campus?.shortName ?? 'Campus';
    return CampusWeather(
      temperature: isDay ? 31.0 : 25.0,
      humidity: 65,
      condition: isDay ? 'Sunny & Warm' : 'Mild Evening',
      icon: isDay ? '☀️' : '🌙',
      tip: isDay
          ? 'Great weather for classes at $campusName!'
          : 'Cool breeze on campus tonight.',
    );
  }
}

class WeatherService {
  // Legacy FULAFIA Campus coordinates
  static const double lat = 8.4932;
  static const double lon = 8.5153;
  static final Map<String, CampusWeather> _cachedWeatherByCampus = {};

  static Future<CampusWeather> fetchFulafiaWeather() async {
    return fetchWeatherForCampus(CampusModel.fulafia);
  }

  static Future<CampusWeather> fetchWeatherForCampus(CampusModel campus) async {
    try {
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=${campus.latitude}&longitude=${campus.longitude}&current=temperature_2m,relative_humidity_2m,weather_code',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final current = data['current'];
        final double temp = (current['temperature_2m'] as num).toDouble();
        final int hum = (current['relative_humidity_2m'] as num).toInt();
        final int code = (current['weather_code'] as num).toInt();

        final parsed = _mapWeatherCode(code, temp, campus.shortName);
        final weather = CampusWeather(
          temperature: temp,
          humidity: hum,
          condition: parsed['condition']!,
          icon: parsed['icon']!,
          tip: parsed['tip']!,
        );
        _cachedWeatherByCampus[campus.id] = weather;
        return weather;
      }
    } catch (_) {
      // Fallback on network timeout/offline
    }
    return _cachedWeatherByCampus[campus.id] ?? CampusWeather.fallback(campus);
  }

  static Map<String, String> _mapWeatherCode(int code, double temp, [String campusName = 'Campus']) {
    if (code == 0) {
      return {
        'condition': 'Clear Sky',
        'icon': '☀️',
        'tip': temp > 32
            ? 'Hot afternoon! Stay hydrated in class 🥤'
            : 'Pleasant weather for campus walks 🚶‍♂️',
      };
    } else if (code >= 1 && code <= 3) {
      return {
        'condition': 'Partly Cloudy',
        'icon': '⛅',
        'tip': 'Good weather for lectures today! 📚',
      };
    } else if (code >= 45 && code <= 48) {
      return {
        'condition': 'Misty / Foggy',
        'icon': '🌫️',
        'tip': 'Drive/walk carefully around campus gates.',
      };
    } else if (code >= 51 && code <= 67) {
      return {
        'condition': 'Light Rain / Drizzle',
        'icon': '🌦️',
        'tip': 'Carry an umbrella to lecture halls ☔',
      };
    } else if (code >= 80 && code <= 99) {
      return {
        'condition': 'Heavy Rain & Thunder',
        'icon': '⛈️',
        'tip': 'Rain on campus — find shelter in hostel/faculty!',
      };
    }
    return {
      'condition': 'Sunny',
      'icon': '☀️',
      'tip': 'Have a productive day at $campusName! 🎓',
    };
  }
}

final campusWeatherProvider = FutureProvider<CampusWeather>((ref) async {
  final activeCampus = ref.watch(activeCampusProvider);
  return WeatherService.fetchWeatherForCampus(activeCampus);
});
