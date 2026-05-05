import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'dart:math' as math;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru', null);
  runApp(const FishingProApp());
}

class FishingProApp extends StatelessWidget {
  const FishingProApp({super.key});
  
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Radar Fishing',
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'sans-serif',
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        ),
        home: const DashboardScreen(),
      );
}

class WeatherInfo {
  final double temp;
  final double windSpeed;
  final double pressure;
  final DateTime date;
  final int clouds;
  final double windDeg;
  final double pop;
  final int humidity;

  WeatherInfo({
    required this.temp,
    required this.windSpeed,
    required this.pressure,
    required this.date,
    required this.clouds,
    required this.windDeg,
    required this.pop,
    required this.humidity,
  });

  int get pressureMm => (pressure * 0.750062).round();

  String get windDir {
    const directions = ['С', 'С-В', 'В', 'Ю-В', 'Ю', 'Ю-З', 'З', 'С-З'];
    return directions[((windDeg / 45).round() % 8)];
  }
  
  String get windStrength {
    if (windSpeed <= 1) return "Штиль";
    if (windSpeed <= 3) return "Лёгкий";
    if (windSpeed <= 6) return "Умеренный";
    if (windSpeed <= 9) return "Сильный";
    return "Штормовой";
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool isLoading = true;
  String? errorMessage;
  List<WeatherInfo> allForecasts = [];
  List<WeatherInfo> dailySummaries = [];
  WeatherInfo? selectedDay;
  String selectedCity = "Серпухов";

  final Map<String, Map<String, double>> cityCoordinates = {
    "Серпухов": {"lat": 54.9167, "lon": 37.4000},
    "Чехов": {"lat": 55.1470, "lon": 37.4800},
    "Москва": {"lat": 55.7558, "lon": 37.6173},
    "СПб": {"lat": 59.9343, "lon": 30.3351},
    "Новосибирск": {"lat": 55.0084, "lon": 82.9357},
    "Екатеринбург": {"lat": 56.8389, "lon": 60.6057},
    "Казань": {"lat": 55.7887, "lon": 49.1221},
    "Нижний Новгород": {"lat": 56.2965, "lon": 43.9361},
    "Челябинск": {"lat": 55.1644, "lon": 61.4368},
    "Самара": {"lat": 53.1959, "lon": 50.1002},
    "Омск": {"lat": 54.9885, "lon": 73.3242},
    "Ростов-на-Дону": {"lat": 47.2221, "lon": 39.7203},
    "Уфа": {"lat": 54.7355, "lon": 55.9919},
    "Красноярск": {"lat": 56.0153, "lon": 92.8932},
    "Воронеж": {"lat": 51.6755, "lon": 39.2085},
    "Пермь": {"lat": 58.0105, "lon": 56.2294},
    "Волгоград": {"lat": 48.7080, "lon": 44.5133},
  };

  final List<Map<String, dynamic>> fishList = [
    {"name": "Окунь", "type": "хищник", "tempMin": 8, "tempMax": 22, "windMax": 5, "pressureMin": 745, "pressureMax": 765},
    {"name": "Щука", "type": "хищник", "tempMin": 5, "tempMax": 20, "windMax": 4, "pressureMin": 750, "pressureMax": 770},
    {"name": "Лещ", "type": "мирная", "tempMin": 12, "tempMax": 25, "windMax": 3, "pressureMin": 755, "pressureMax": 768},
    {"name": "Карась", "type": "мирная", "tempMin": 15, "tempMax": 28, "windMax": 2, "pressureMin": 752, "pressureMax": 762},
    {"name": "Плотва", "type": "мирная", "tempMin": 5, "tempMax": 20, "windMax": 4, "pressureMin": 748, "pressureMax": 765},
    {"name": "Голавль", "type": "полухищник", "tempMin": 10, "tempMax": 22, "windMax": 5, "pressureMin": 750, "pressureMax": 767},
    {"name": "Судак", "type": "хищник", "tempMin": 4, "tempMax": 18, "windMax": 6, "pressureMin": 752, "pressureMax": 770},
  ];

  @override
  void initState() {
    super.initState();
    fetchWeatherData();
  }

  Future<void> fetchWeatherData() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final coords = cityCoordinates[selectedCity]!;
      final weatherData = await fetchOpenMeteoForecast(coords['lat']!, coords['lon']!);
      
      setState(() {
        allForecasts = weatherData;
        dailySummaries = _getDailySummaries(weatherData);
        selectedDay = dailySummaries.isNotEmpty ? dailySummaries.first : null;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  List<WeatherInfo> _getDailySummaries(List<WeatherInfo> forecasts) {
    final Map<DateTime, WeatherInfo> daily = {};
    
    for (var forecast in forecasts) {
      final day = DateTime(forecast.date.year, forecast.date.month, forecast.date.day);
      if (!daily.containsKey(day)) {
        daily[day] = forecast;
      }
    }
    
    return daily.values.toList();
  }

  Future<List<WeatherInfo>> fetchOpenMeteoForecast(double lat, double lon) async {
    final url = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$lat&longitude=$lon'
      '&hourly=temperature_2m,relativehumidity_2m,wind_speed_10m,wind_direction_10m,'
      'cloudcover,precipitation_probability,pressure_msl'
      '&timezone=Europe/Moscow'
      '&forecast_days=7'  // ← ИЗМЕНЕНО на 7 дней
      '&wind_speed_unit=ms'
    );

    final response = await http.get(url);
    
    if (response.statusCode != 200) {
      throw Exception('Ошибка загрузки: ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final hourly = data['hourly'];
    
    if (hourly == null) {
      throw Exception('Нет данных о погоде');
    }

    final times = hourly['time'] as List;
    final temperatures = hourly['temperature_2m'] as List;
    final humidities = hourly['relativehumidity_2m'] as List;
    final windSpeeds = hourly['wind_speed_10m'] as List;
    final windDirs = hourly['wind_direction_10m'] as List;
    final cloudsCover = hourly['cloudcover'] as List;
    final pops = hourly['precipitation_probability'] as List;
    final pressures = hourly['pressure_msl'] as List;

    List<WeatherInfo> forecasts = [];

    // 7 дней × 24 часа = 168
    for (int i = 0; i < times.length && i < 168; i++) {
      final date = DateTime.parse(times[i]);
      
      if (i % 3 == 0) {
        forecasts.add(WeatherInfo(
          temp: (temperatures[i] as num).toDouble(),
          windSpeed: (windSpeeds[i] as num).toDouble(),
          pressure: (pressures[i] as num).toDouble(),
          date: date,
          clouds: (cloudsCover[i] as num).toInt(),
          windDeg: (windDirs[i] as num).toDouble(),
          pop: (pops[i] as num).toDouble() / 100,
          humidity: (humidities[i] as num).toInt(),
        ));
      }
    }

    if (forecasts.isEmpty) {
      throw Exception('Нет данных для отображения');
    }

    return forecasts;
  }

  int _getRegionZone() {
    const southCities = ["Ростов-на-Дону", "Волгоград"];
    const middleCities = ["Москва", "Чехов", "Серпухов", "Казань", "Самара", "Нижний Новгород", "Воронеж", "Пермь"];
    const uralSiberiaCities = ["Екатеринбург", "Челябинск", "Новосибирск", "Омск", "Красноярск", "Уфа"];
    const northCities = ["СПб"];
    
    if (southCities.contains(selectedCity)) return 1;
    if (middleCities.contains(selectedCity)) return 2;
    if (uralSiberiaCities.contains(selectedCity)) return 3;
    if (northCities.contains(selectedCity)) return 4;
    return 2;
  }

  String _getMoonPhase(DateTime date) {
    int year = date.year;
    int month = date.month;
    int day = date.day;
    int age = (day + (month * 30) + (year * 365)) % 30;
    
    if (age < 2) return "Новолуние";
    if (age < 7) return "Растущая";
    if (age < 9) return "1-я четверть";
    if (age < 14) return "Растущая";
    if (age < 16) return "Полнолуние";
    if (age < 21) return "Убывающая";
    if (age < 23) return "3-я четверть";
    if (age < 28) return "Убывающая";
    return "Новолуние";
  }
  
  String _getMoonEmoji(String phase) {
    if (phase == "Новолуние") return "🌑";
    if (phase == "Растущая") return "🌒";
    if (phase == "1-я четверть") return "🌓";
    if (phase == "Полнолуние") return "🌕";
    if (phase == "Убывающая") return "🌖";
    if (phase == "3-я четверть") return "🌗";
    return "🌙";
  }
  
  double _getMoonInfluence(DateTime date) {
    int year = date.year;
    int month = date.month;
    int day = date.day;
    int age = (day + (month * 30) + (year * 365)) % 30;
    
    if (age < 3 || (age > 13 && age < 17) || age > 27) return 1.15;
    if ((age >= 2 && age <= 3) || (age >= 15 && age <= 16)) return 0.85;
    return 1.0;
  }
  
  double _calculateBiteProbability(double fishingScore) {
    double probability = 50.0 + (fishingScore - 1.0) / 9.0 * 48.0;
    if (fishingScore > 7.0) {
      probability += (fishingScore - 7.0) * 2.5;
    }
    return probability.clamp(50.0, 98.0);
  }
  
  double _calculateFishScore(Map<String, dynamic> fish, WeatherInfo w) {
    double score = 10.0;
    double penalty = 0.0;
    
    if (w.temp < fish["tempMin"]) {
      double diff = (fish["tempMin"] - w.temp);
      penalty += diff * 1.5;
      if (diff > 5) penalty += 2.0;
    } else if (w.temp > fish["tempMax"]) {
      double diff = (w.temp - fish["tempMax"]);
      penalty += diff * 1.5;
      if (diff > 5) penalty += 2.0;
    }
    
    double optimalTemp = (fish["tempMin"] + fish["tempMax"]) / 2;
    if ((w.temp - optimalTemp).abs() <= 2) {
      score += 0.5;
    }
    
    if (w.windSpeed > fish["windMax"]) {
      double diff = (w.windSpeed - fish["windMax"]);
      penalty += diff * 2.0;
    }
    
    if (w.pressureMm < fish["pressureMin"]) {
      penalty += (fish["pressureMin"] - w.pressureMm) * 0.4;
    } else if (w.pressureMm > fish["pressureMax"]) {
      penalty += (w.pressureMm - fish["pressureMax"]) * 0.4;
    }
    
    if ((w.pressureMm - 760).abs() <= 3) {
      score += 0.5;
    }
    
    bool isMorning = w.date.hour >= 4 && w.date.hour <= 9;
    bool isEvening = w.date.hour >= 19 && w.date.hour <= 22;
    
    if (isMorning) score += 1.0;
    else if (isEvening) score += 0.5;
    else if (w.date.hour >= 11 && w.date.hour <= 15) {
      if (fish["name"] != "Карась") penalty += 1.0;
    }
    
    if (w.pop > 0.7) penalty += 3.0;
    else if (w.pop > 0.4) penalty += 1.5;
    else if (w.pop > 0.1) penalty -= 0.5;
    
    if (w.clouds < 20) {
      if (fish["type"] == "мирная") penalty += 1.0;
    } else if (w.clouds > 70) {
      if (fish["type"] == "хищник") score += 0.5;
    }
    
    if (fish["type"] == "хищник") {
      score *= _getMoonInfluence(w.date);
    }
    
    int month = w.date.month;
    if (month == 4 || month == 5 || month == 6) {
      penalty += 3.0;
    }
    
    score -= penalty;
    
    return score.clamp(1.0, 10.0);
  }
  
  Color _getFishScoreColor(double score) {
    if (score >= 7) return Colors.greenAccent;
    if (score >= 4) return Colors.yellowAccent;
    return Colors.redAccent;
  }

  double _calculateFishingScore(WeatherInfo w) {
    double score = 10.0;
    double penalty = 0.0;
    
    int regionZone = _getRegionZone();
    int month = w.date.month;
    int day = w.date.day;
    
    double seasonalMultiplier = 1.0;
    bool isSpawning = false;
    bool isBestSeason = false;
    bool isAutumn = false;
    
    if (regionZone == 1) {
      isSpawning = (month == 3) || (month == 4) || (month == 5) || (month == 6 && day <= 15);
      isBestSeason = (month == 6 && day >= 16) || (month == 7) || (month == 8) || (month == 9);
      isAutumn = (month == 10) || (month == 11) || (month == 12);
    }
    else if (regionZone == 2) {
      isSpawning = (month == 4) || (month == 5) || (month == 6 && day <= 15);
      isBestSeason = (month == 6 && day >= 16) || (month == 7) || (month == 8) || (month == 9);
      isAutumn = (month == 10) || (month == 11) || (month == 12);
    }
    else if (regionZone == 3) {
      isSpawning = (month == 5) || (month == 6 && day <= 20);
      isBestSeason = (month == 6 && day >= 21) || (month == 7) || (month == 8) || (month == 9);
      isAutumn = (month == 10) || (month == 11) || (month == 12);
    }
    else {
      isSpawning = (month == 5) || (month == 6) || (month == 7 && day <= 10);
      isBestSeason = (month == 7 && day >= 11) || (month == 8) || (month == 9);
      isAutumn = (month == 10) || (month == 11) || (month == 12);
    }
    
    if (isSpawning) {
      seasonalMultiplier = 0.25;
    } else if (isBestSeason) {
      seasonalMultiplier = 1.25;
    } else if (isAutumn) {
      seasonalMultiplier = 0.65;
    } else {
      seasonalMultiplier = 0.9;
    }
    
    double diffPressure = (w.pressureMm - 760).abs().toDouble();
    penalty += diffPressure * 0.5;
    
    if (w.windSpeed > 8) penalty += 4.0;
    else if (w.windSpeed > 5) penalty += 2.0;
    else if (w.windSpeed > 3) penalty += 0.8;
    
    if (w.pop > 0.7) penalty += 3.0;
    else if (w.pop > 0.4) penalty += 1.5;
    else if (w.pop >= 0.1 && w.pop <= 0.3) penalty -= 0.5;
    
    if (w.clouds < 20) penalty += 1.0;
    if (w.clouds > 80) penalty -= 0.5;
    
    if (w.date.hour >= 4 && w.date.hour <= 9) score += 1.5;
    if (w.date.hour >= 19 && w.date.hour <= 22) score += 0.5;
    
    score -= penalty;
    score *= seasonalMultiplier;
    score *= _getMoonInfluence(w.date);
    
    if (regionZone == 1) {
      score *= 1.4;
    }
    
    if (w.temp < -15) score *= 0.4;
    else if (w.temp < -5) score *= 0.6;
    else if (w.temp < 0) score *= 0.8;
    else if (w.temp > 30) score *= 0.5;
    else if (w.temp > 25) score *= 0.8;
    
    if (month >= 6 && month <= 8 && w.temp >= 16 && w.temp <= 24) {
      score *= 1.1;
    }
    
    return score.clamp(1.0, 10.0);
  }

  String _getFishingStatus(double score) {
    if (score <= 2.0) return "КЛЁВА НЕТ";
    if (score <= 4.0) return "ПЛОХОЙ КЛЁВ";
    if (score <= 6.0) return "СРЕДНИЙ КЛЁВ";
    if (score <= 8.0) return "ХОРОШИЙ КЛЁВ";
    if (score <= 9.5) return "ОТЛИЧНЫЙ КЛЁВ";
    return "БЕШЕНЫЙ ЖОР!";
  }

  Color _getFishingStatusColor(double score) {
    if (score <= 2.0) return Colors.redAccent;
    if (score <= 4.0) return Colors.orangeAccent;
    if (score <= 6.0) return Colors.yellowAccent;
    if (score <= 8.0) return Colors.lightGreenAccent;
    if (score <= 9.5) return Colors.greenAccent;
    return Colors.green;
  }

  String _getFishingAdvice(double score) {
    if (score <= 2.0) return "Остаться дома";
    if (score <= 4.0) return "Попробовать утром";
    if (score <= 6.0) return "Есть шанс";
    if (score <= 8.0) return "Хороший день!";
    return "Отличный день!";
  }

  void _showDetailedForecast() {
    if (selectedDay == null) return;
    
    final hourly = allForecasts
        .where((e) => e.date.year == selectedDay!.date.year &&
                     e.date.month == selectedDay!.date.month &&
                     e.date.day == selectedDay!.date.day)
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "ПРОГНОЗ: ${DateFormat('dd MMMM', 'ru').format(selectedDay!.date)}",
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  const SizedBox(width: 45, child: Text("ВРЕМЯ", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey))),
                  const SizedBox(width: 8),
                  const SizedBox(width: 40, child: Text("ТЕМП.", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey), textAlign: TextAlign.center)),
                  const SizedBox(width: 12),
                  const SizedBox(width: 70, child: Text("ОБЛАК./ОСАДКИ", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey))),
                  const Spacer(),
                  const SizedBox(width: 80, child: Text("ВЕТЕР/ДАВЛ.", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey), textAlign: TextAlign.right)),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE0E0E0)),
            const SizedBox(height: 6),
            Expanded(
              child: ListView.separated(
                itemCount: hourly.length,
                separatorBuilder: (_, __) => const Divider(height: 20, color: Color(0xFFF3F6F9)),
                itemBuilder: (context, i) {
                  final w = hourly[i];
                  final hourScore = _calculateFishingScore(w);
                  final hourStatus = _getFishingStatus(hourScore);
                  final statusColor = _getFishingStatusColor(hourScore);
                  
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 45,
                              child: Text(
                                DateFormat('HH:mm').format(w.date),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Colors.blueGrey,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 40,
                              child: Text(
                                "${w.temp.round()}°",
                                style: const TextStyle(
                                  fontSize: 16, 
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 70,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.cloud_outlined, size: 12, color: Colors.blueGrey),
                                      const SizedBox(width: 3),
                                      Text("${w.clouds}%", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      const Icon(Icons.water_drop, size: 11, color: Colors.cyan),
                                      const SizedBox(width: 3),
                                      Text("${(w.pop * 100).round()}%", style: const TextStyle(fontSize: 10, color: Colors.cyan, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            SizedBox(
                              width: 80,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  RichText(
                                    textAlign: TextAlign.right,
                                    text: TextSpan(
                                      children: [
                                        TextSpan(text: "${w.windSpeed.toStringAsFixed(1)}", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black87)),
                                        TextSpan(text: "м/с", style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w400, color: Colors.grey)),
                                        WidgetSpan(
                                          alignment: PlaceholderAlignment.middle,
                                          child: const SizedBox(width: 3),
                                        ),
                                        WidgetSpan(
                                          alignment: PlaceholderAlignment.middle,
                                          child: Transform.rotate(
                                            angle: (w.windDeg * math.pi / 180),
                                            child: const Icon(Icons.navigation, size: 11, color: Colors.grey),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  RichText(
                                    textAlign: TextAlign.right,
                                    text: TextSpan(
                                      children: [
                                        TextSpan(text: "${w.pressureMm}", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black87)),
                                        TextSpan(text: "мм", style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w400, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Container(
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(2.5),
                                  ),
                                  child: FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: hourScore / 10,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: statusColor,
                                        borderRadius: BorderRadius.circular(2.5),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 35,
                                child: Text(
                                  "${hourScore.toStringAsFixed(1)}/10",
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.black),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  hourStatus,
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.black),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F9),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "RADAR FISHING",
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 18),
        ),
        centerTitle: true,
        toolbarHeight: 54,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text("Загрузка прогноза...", style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 20),
              Text("Ошибка загрузки", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: () => fetchWeatherData(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A1C1E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                ),
                child: const Text("Повторить"),
              ),
            ],
          ),
        ),
      );
    }

    if (selectedDay == null || dailySummaries.isEmpty) {
      return const Center(child: Text("Нет данных о погоде"));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        children: [
          _buildHeroCard(),
          const SizedBox(height: 10),
          _buildMainList(selectedDay!),
          const SizedBox(height: 10),
          _buildDetailButton(),
        ],
      ),
    );
  }

  Widget _buildDetailButton() {
    return GestureDetector(
      onTap: _showDetailedForecast,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1C1E),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text(
            "ПОДРОБНЫЙ ПРОГНОЗ",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildFishScoreCompact() {
    final List<Map<String, dynamic>> fishScores = [];
    for (var fish in fishList) {
      double fishScore = _calculateFishScore(fish, selectedDay!);
      fishScores.add({"name": fish["name"], "score": fishScore});
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("ПРОГНОЗ ПО ВИДАМ", style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.white54, letterSpacing: 1)),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 4,
            children: fishScores.map((item) {
              double score = item["score"];
              Color scoreColor = _getFishScoreColor(score);
              return Container(
                width: (MediaQuery.of(context).size.width - 60) / 3.5,
                padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item["name"],
                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: Colors.white60),
                      ),
                    ),
                    Text(
                      score.toStringAsFixed(1),
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: scoreColor),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard() {
    final score = _calculateFishingScore(selectedDay!);
    final biteProb = _calculateBiteProbability(score);
    final statusColor = _getFishingStatusColor(score);
    final moonPhase = _getMoonPhase(selectedDay!.date);
    final moonEmoji = _getMoonEmoji(moonPhase);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C1E),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _darkDropdown<String>(
                  value: selectedCity,
                  items: cityCoordinates.keys.map((city) => DropdownMenuItem(value: city, child: Text(city, style: const TextStyle(fontSize: 12)))).toList(),
                  onChanged: (v) {
                    if (v != null && v != selectedCity) {
                      setState(() => selectedCity = v);
                      fetchWeatherData();
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _darkDropdown<WeatherInfo>(
                  value: selectedDay,
                  items: dailySummaries
                      .map((w) => DropdownMenuItem(value: w, child: Text(DateFormat('dd.MM').format(w.date), style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setState(() => selectedDay = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 110,
                height: 110,
                child: CircularProgressIndicator(
                  value: score / 10,
                  strokeWidth: 9,
                  backgroundColor: Colors.white24,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ),
              Column(
                children: [
                  Text(score.toStringAsFixed(1), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                  const Text("ИЗ 10", style: TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
            child: Text(_getFishingStatus(score), style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
          ),
          const SizedBox(height: 10),
          _buildFishScoreCompact(),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      const Text("🎣", style: TextStyle(fontSize: 16)),
                      const SizedBox(height: 2),
                      Text("Совет", style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.white54)),
                      Text(_getFishingAdvice(score), style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white70), textAlign: TextAlign.center),
                    ],
                  ),
                ),
                Container(width: 1, height: 35, color: Colors.white24),
                Expanded(
                  child: Column(
                    children: [
                      Text(moonEmoji, style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 2),
                      Text("Луна", style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.white54)),
                      Text(moonPhase, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor), textAlign: TextAlign.center),
                    ],
                  ),
                ),
                Container(width: 1, height: 35, color: Colors.white24),
                Expanded(
                  child: Column(
                    children: [
                      const Text("🐟", style: TextStyle(fontSize: 16)),
                      const SizedBox(height: 2),
                      Text("Шанс поклёвки", style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Colors.white54), textAlign: TextAlign.center),
                      Text("${biteProb.toStringAsFixed(0)}%", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainList(WeatherInfo w) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          _listRow(Icons.speed, "Давление", "${w.pressureMm} мм", Colors.orange),
          _divider(),
          _listRow(Icons.wb_sunny, "Температура", "${w.temp.round()}°C", Colors.redAccent),
          _divider(),
          _listRow(Icons.air, "Ветер", "${w.windSpeed.toStringAsFixed(1)} м/с (${w.windStrength})", Colors.blue),
          _divider(),
          _listRowDirection(Icons.explore_outlined, "Направление", w, Colors.teal),
          _divider(),
          _listRow(Icons.water_drop_outlined, "Влажность", "${w.humidity}%", Colors.indigo),
          _divider(),
          _listRow(Icons.cloud_outlined, "Облачность", "${w.clouds}%", Colors.blueGrey),
          _divider(),
          _listRow(Icons.water_drop, "Осадки", "${(w.pop * 100).round()}%", Colors.lightBlueAccent),
        ],
      ),
    );
  }

  Widget _listRow(IconData icon, String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _listRowDirection(IconData icon, String label, WeatherInfo w, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(w.windDir, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(width: 8),
          Transform.rotate(
            angle: (w.windDeg * math.pi / 180),
            child: const Icon(Icons.navigation, size: 14, color: Color(0xFF1A1C1E)),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Divider(height: 1, color: Colors.grey.withOpacity(0.08), indent: 46);
  }

  Widget _darkDropdown<T>({
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          items: items,
          onChanged: onChanged,
          dropdownColor: const Color(0xFF1A1C1E),
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54, size: 15),
        ),
      ),
    );
  }
}