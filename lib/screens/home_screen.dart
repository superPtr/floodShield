import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../services/auth_service.dart';
import 'tabs/create_report_tab.dart';
import 'tabs/alert_tab.dart';
import 'rescue/rescue_home_screen.dart';
import 'chat/flood_guidance_chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  int _chatSessionId = 0;

  List<Widget> _buildPages() {
    return [
      const HomeTab(),
      const MapTab(),
      const CreateReportTab(),
      const RescueTab(),
      const AlertTab(),
      FloodGuidanceChatScreen(
        key: ValueKey('chat_session_$_chatSessionId'),
      ),
    ];
  }

  // chat reset when user leaves the Chat tab
  void _onItemTapped(int index) {
    setState(() {
      if (_selectedIndex == 5 && index != 5) {
        _chatSessionId++;
      }

      _selectedIndex = index;
    });
  }

  String _getAppBarTitle() {
    switch (_selectedIndex) {
      case 0:
        return '';
      case 1:
        return 'Map'; // Keep app bar but remove duplicate "Map" title
      case 2:
        return '';
      case 3:
        return ''; // Rescue page already has its own heading
      case 4:
        return 'Alerts';
      case 5:
        return 'Interactive Chatbot';
      default:
        return 'FloodShield';
    }
  }

  List<BottomNavigationBarItem> _buildBottomItems() {
    return const [
      BottomNavigationBarItem(
        icon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.map_rounded),
        label: 'Map',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.add_box_rounded),
        label: 'Create',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.health_and_safety_rounded),
        label: 'Rescue',
      ),
      BottomNavigationBarItem(
        icon: AlertNavIcon(),
        label: 'Alert',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.chat_bubble_rounded),
        label: 'Chat',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appBarTitle = _getAppBarTitle();

    return Scaffold(
      appBar: appBarTitle.isEmpty
          ? AppBar()
          : AppBar(
              title: Text(appBarTitle),
            ),
      body: SafeArea(
        child: _buildPages()[_selectedIndex],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: Colors.blue,
        unselectedItemColor: Colors.grey,
        items: _buildBottomItems(),
      ),
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  
  final String _weatherApiKey = dotenv.env['WEATHER_API_KEY'] ?? '';

  bool _isLoadingWeather = true;
  String? _weatherError;
  Map<String, dynamic>? _weatherData;

  @override
  void initState() {
    super.initState();
    _loadWeatherInfo();
  }

  Future<void> _loadWeatherInfo() async {
    setState(() {
      _isLoadingWeather = true;
      _weatherError = null;
    });

    try {
      if (_weatherApiKey.isEmpty) {
        throw Exception('Weather API key is missing. Please check your .env file.');
      }

      String query = 'Kampar, Perak, Malaysia';

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        debugPrint('Location service disabled. Using default location: $query');
      } else {
        LocationPermission permission = await Geolocator.checkPermission();

        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }

        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          final position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );

          query = '${position.latitude},${position.longitude}';

          debugPrint('WeatherAPI using GPS: $query');

          final user = FirebaseAuth.instance.currentUser;
          if (user != null) {
            await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
              {
                'currentLatitude': position.latitude,
                'currentLongitude': position.longitude,
                'locationUpdatedAt': FieldValue.serverTimestamp(),
              },
              SetOptions(merge: true),
            );
          }
        } else {
          debugPrint('Location permission denied. Using default location: $query');
        }
      }

      debugPrint('Final WeatherAPI query: $query');

      final uri = Uri.https(
        'api.weatherapi.com',
        '/v1/forecast.json',
        {
          'key': _weatherApiKey,
          'q': query,
          'days': '3',
          'aqi': 'no',
          'alerts': 'yes',
        },
      );

      final response = await http.get(uri);

      if (response.statusCode != 200) {
        throw Exception('Weather request failed: ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() {
        _weatherData = data;
        _isLoadingWeather = false;
      });
    } catch (e) {
      debugPrint('Weather loading error: $e');

      if (!mounted) return;
      setState(() {
        _weatherError = 'Unable to load weather info. Please try again.';
        _isLoadingWeather = false;
      });
    }
  }

  String _floodRiskLabel({
    required double precipMm,
    required int chanceOfRain,
    required bool hasAlert,
  }) {
    if (hasAlert || precipMm >= 10 || chanceOfRain >= 80) {
      return 'High Risk';
    }
    if (precipMm >= 2 || chanceOfRain >= 60) {
      return 'Moderate Risk';
    }
    return 'Low Risk';
  }

  Color _floodRiskColor(String risk) {
    switch (risk) {
      case 'High Risk':
        return Colors.red;
      case 'Moderate Risk':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  IconData _weatherIcon(String condition) {
    final text = condition.toLowerCase();

    if (text.contains('thunder')) return Icons.thunderstorm_rounded;
    if (text.contains('rain') || text.contains('drizzle')) {
      return Icons.water_drop_rounded;
    }
    if (text.contains('cloud') || text.contains('overcast')) {
      return Icons.cloud_rounded;
    }
    if (text.contains('sun') || text.contains('clear')) {
      return Icons.wb_sunny_rounded;
    }
    return Icons.cloud_queue_rounded;
  }

  String _formatForecastDate(String dateText) {
    final date = DateTime.tryParse(dateText);
    if (date == null) return dateText;

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]}';
  }

  Widget _buildWelcomeCard() {
    final user = FirebaseAuth.instance.currentUser;
    final authService = AuthService();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade700,
            Colors.blue.shade400,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FloodShield',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user?.email ?? 'Community flood monitoring',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.88),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Monitor current weather, rainfall forecast, and flood risk indicators near your location.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.92),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loadWeatherInfo,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Refresh'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withOpacity(0.6)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await authService.signOut();
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Logout'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.blue.shade700,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeatherSection() {
    if (_isLoadingWeather) {
      return _buildInfoCard(
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (_weatherError != null || _weatherData == null) {
      return _buildInfoCard(
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 44,
              color: Colors.grey,
            ),
            const SizedBox(height: 10),
            Text(
              _weatherError ?? 'Weather information unavailable.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _loadWeatherInfo,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    final location = _weatherData!['location'] as Map<String, dynamic>;
    final current = _weatherData!['current'] as Map<String, dynamic>;
    final forecast = _weatherData!['forecast'] as Map<String, dynamic>;
    final forecastDays = List<Map<String, dynamic>>.from(
      forecast['forecastday'] as List,
    );
    final alerts = _weatherData!['alerts'] as Map<String, dynamic>?;
    final alertList = List<Map<String, dynamic>>.from(alerts?['alert'] ?? []);

    final today = forecastDays.first;
    final todayDay = today['day'] as Map<String, dynamic>;
    final condition = current['condition'] as Map<String, dynamic>;
    final conditionText = condition['text']?.toString() ?? 'Unknown';

    final precipMm = (current['precip_mm'] as num?)?.toDouble() ?? 0;
    final chanceOfRain = (todayDay['daily_chance_of_rain'] as num?)?.toInt() ?? 0;
    final risk = _floodRiskLabel(
      precipMm: precipMm,
      chanceOfRain: chanceOfRain,
      hasAlert: alertList.isNotEmpty,
    );
    final riskColor = _floodRiskColor(risk);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCurrentWeatherCard(
          locationName: '${location['name']}, ${location['region']}',
          conditionText: conditionText,
          tempC: (current['temp_c'] as num?)?.toDouble() ?? 0,
          feelsLikeC: (current['feelslike_c'] as num?)?.toDouble() ?? 0,
          humidity: (current['humidity'] as num?)?.toInt() ?? 0,
          windKph: (current['wind_kph'] as num?)?.toDouble() ?? 0,
          precipMm: precipMm,
          risk: risk,
          riskColor: riskColor,
          lastUpdated: current['last_updated']?.toString() ?? '-',
        ),
        const SizedBox(height: 14),
        _buildRainSummaryCard(
          chanceOfRain: chanceOfRain,
          totalRainMm: (todayDay['totalprecip_mm'] as num?)?.toDouble() ?? 0,
          maxTempC: (todayDay['maxtemp_c'] as num?)?.toDouble() ?? 0,
          minTempC: (todayDay['mintemp_c'] as num?)?.toDouble() ?? 0,
          avgHumidity: (todayDay['avghumidity'] as num?)?.toInt() ?? 0,
        ),
        const SizedBox(height: 14),
        _buildHourlyForecast(today),
        const SizedBox(height: 14),
        _buildDailyForecast(forecastDays),
        if (alertList.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildWeatherAlertCard(alertList.first),
        ],
      ],
    );
  }

  Widget _buildCurrentWeatherCard({
    required String locationName,
    required String conditionText,
    required double tempC,
    required double feelsLikeC,
    required int humidity,
    required double windKph,
    required double precipMm,
    required String risk,
    required Color riskColor,
    required String lastUpdated,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  _weatherIcon(conditionText),
                  color: Colors.blue.shade700,
                  size: 34,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      locationName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      conditionText,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: riskColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  risk,
                  style: TextStyle(
                    color: riskColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${tempC.toStringAsFixed(0)}°C',
                style: const TextStyle(
                  fontSize: 46,
                  fontWeight: FontWeight.bold,
                  height: 1,
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Feels ${feelsLikeC.toStringAsFixed(0)}°C',
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  icon: Icons.water_drop_rounded,
                  label: 'Rainfall',
                  value: '${precipMm.toStringAsFixed(1)} mm',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  icon: Icons.opacity_rounded,
                  label: 'Humidity',
                  value: '$humidity%',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  icon: Icons.air_rounded,
                  label: 'Wind',
                  value: '${windKph.toStringAsFixed(0)} km/h',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Last updated: $lastUpdated',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.blue.shade700, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRainSummaryCard({
    required int chanceOfRain,
    required double totalRainMm,
    required double maxTempC,
    required double minTempC,
    required int avgHumidity,
  }) {
    return _buildInfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Today\'s Monitoring Summary',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildSummaryItem(
                  icon: Icons.umbrella_rounded,
                  title: '$chanceOfRain%',
                  subtitle: 'Rain Chance',
                ),
              ),
              Expanded(
                child: _buildSummaryItem(
                  icon: Icons.flood_rounded,
                  title: '${totalRainMm.toStringAsFixed(1)} mm',
                  subtitle: 'Total Rain',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildSummaryItem(
                  icon: Icons.thermostat_rounded,
                  title: '${minTempC.toStringAsFixed(0)}° - ${maxTempC.toStringAsFixed(0)}°',
                  subtitle: 'Temperature',
                ),
              ),
              Expanded(
                child: _buildSummaryItem(
                  icon: Icons.opacity_rounded,
                  title: '$avgHumidity%',
                  subtitle: 'Avg Humidity',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: Colors.blue.shade700, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHourlyForecast(Map<String, dynamic> today) {
    final hours = List<Map<String, dynamic>>.from(today['hour'] as List);
    final now = DateTime.now();

    final upcomingHours = hours.where((hour) {
      final time = DateTime.tryParse(hour['time']?.toString() ?? '');
      if (time == null) return false;
      return time.hour >= now.hour;
    }).take(8).toList();

    final displayHours = upcomingHours.isEmpty ? hours.take(8).toList() : upcomingHours;

    return _buildInfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hourly Rain Forecast',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 118,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: displayHours.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = displayHours[index];
                final time = DateTime.tryParse(item['time']?.toString() ?? '');
                final tempC = (item['temp_c'] as num?)?.toDouble() ?? 0;
                final chanceRain = (item['chance_of_rain'] as num?)?.toInt() ?? 0;
                final rainMm = (item['precip_mm'] as num?)?.toDouble() ?? 0;

                return Container(
                  width: 82,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        time == null ? '-' : '${time.hour.toString().padLeft(2, '0')}:00',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Icon(
                        Icons.water_drop_rounded,
                        color: chanceRain >= 70 ? Colors.blue.shade700 : Colors.grey,
                        size: 20,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${tempC.toStringAsFixed(0)}°C',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '$chanceRain% • ${rainMm.toStringAsFixed(1)}mm',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 10,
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
    );
  }

  Widget _buildDailyForecast(List<Map<String, dynamic>> forecastDays) {
    return _buildInfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '3-Day Forecast',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...forecastDays.map((dayItem) {
            final day = dayItem['day'] as Map<String, dynamic>;
            final condition = day['condition'] as Map<String, dynamic>;
            final conditionText = condition['text']?.toString() ?? '-';
            final chanceRain = (day['daily_chance_of_rain'] as num?)?.toInt() ?? 0;
            final totalRain = (day['totalprecip_mm'] as num?)?.toDouble() ?? 0;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(
                      _formatForecastDate(dayItem['date']?.toString() ?? '-'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _weatherIcon(conditionText),
                      color: Colors.blue.shade700,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          conditionText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '$chanceRain% rain • ${totalRain.toStringAsFixed(1)}mm',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${(day['mintemp_c'] as num?)?.toStringAsFixed(0) ?? '-'}° / ${(day['maxtemp_c'] as num?)?.toStringAsFixed(0) ?? '-'}°',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildWeatherAlertCard(Map<String, dynamic> alert) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.red),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert['headline']?.toString() ?? 'Weather Alert',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  alert['desc']?.toString() ?? 'Severe weather warning is active.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey.shade800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey.shade100,
      child: RefreshIndicator(
        onRefresh: _loadWeatherInfo,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Home',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 12),
            _buildWelcomeCard(),
            const SizedBox(height: 18),
            const Text(
              'Weather Monitoring',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            _buildWeatherSection(),
          ],
        ),
      ),
    );
  }
}

class AlertNavIcon extends StatelessWidget {
  const AlertNavIcon({super.key});

  static const List<String> _activeStatuses = [
    'pending',
    'responding',
    'reached',
    'resolution_requested',
  ];

  bool _isRecentFlood(Map<String, dynamic> data) {
    final createdAt = data['createdAt'];

    if (createdAt == null || createdAt is! Timestamp) {
      return false;
    }

    final reportTime = createdAt.toDate();
    return DateTime.now().difference(reportTime).inHours <= 24;
  }

  bool _isAccepted(Map<String, dynamic> data) {
    final confirmCount = data['confirmCount'] ?? 0;
    final denyCount = data['denyCount'] ?? 0;

    return denyCount <= confirmCount;
  }

  double _riskRadiusKm(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return 5.0;
      case 'moderate':
        return 3.0;
      case 'low':
        return 1.0;
      default:
        return 2.0;
    }
  }

  bool _hasUnreadFlood({
    required List<QueryDocumentSnapshot> floodDocs,
    required List<String> readFloodIds,
    required double userLat,
    required double userLng,
  }) {
    for (final doc in floodDocs) {
      final data = doc.data() as Map<String, dynamic>;

      final latitude = data['latitude'];
      final longitude = data['longitude'];
      final severity = data['severity'] ?? 'Unknown';

      if (latitude == null || longitude == null) {
        continue;
      }

      if (!_isRecentFlood(data)) {
        continue;
      }

      if (!_isAccepted(data)) {
        continue;
      }

      if (readFloodIds.contains(doc.id)) {
        continue;
      }

      final distanceMeters = Geolocator.distanceBetween(
        userLat,
        userLng,
        (latitude as num).toDouble(),
        (longitude as num).toDouble(),
      );

      final distanceKm = distanceMeters / 1000;

      if (distanceKm <= _riskRadiusKm(severity)) {
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Icon(Icons.notifications_rounded);
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, userSnapshot) {
        final userData = userSnapshot.data?.data() as Map<String, dynamic>?;

        final userLat = userData?['currentLatitude'];
        final userLng = userData?['currentLongitude'];

        if (userLat == null || userLng == null) {
          return const Icon(Icons.notifications_rounded);
        }

        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('alert_reads')
              .doc(user.uid)
              .snapshots(),
          builder: (context, readSnapshot) {
            final readData =
                readSnapshot.data?.data() as Map<String, dynamic>?;

            final readFloodIds =
                List<String>.from(readData?['readFloodIds'] ?? []);
            final readSosIds =
                List<String>.from(readData?['readSosIds'] ?? []);

            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('sos_requests')
                  .where('status', whereIn: _activeStatuses)
                  .snapshots(),
              builder: (context, sosSnapshot) {
                final sosDocs = sosSnapshot.data?.docs ?? [];

                final hasUnreadSos = sosDocs.any((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final victimId = data['victimId'] ?? '';

                  if (victimId == user.uid) {
                    return false;
                  }

                  return !readSosIds.contains(doc.id);
                });

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('flood_reports')
                      .snapshots(),
                  builder: (context, floodSnapshot) {
                    final floodDocs = floodSnapshot.data?.docs ?? [];

                    final hasUnreadFlood = _hasUnreadFlood(
                      floodDocs: floodDocs,
                      readFloodIds: readFloodIds,
                      userLat: (userLat as num).toDouble(),
                      userLng: (userLng as num).toDouble(),
                    );

                    final hasUnread = hasUnreadSos || hasUnreadFlood;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(Icons.notifications_rounded),
                        if (hasUnread)
                          Positioned(
                            right: -1,
                            top: -1,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class MapTab extends StatefulWidget {
  const MapTab({super.key});

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  GoogleMapController? _mapController;
  LatLng? _currentLatLng;

  bool _isLoadingLocation = true;
  bool _isFloodMode = false;
  bool _showLegend = false;

  final TextEditingController _searchController = TextEditingController();

  Map<String, dynamic>? _selectedEvent;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  Future<void> _loadCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _currentLatLng = const LatLng(4.3300, 101.1500);
          _isLoadingLocation = false;
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition();

      setState(() {
        _currentLatLng = LatLng(position.latitude, position.longitude);
        _isLoadingLocation = false;
      });
    } catch (e) {
      setState(() {
        _currentLatLng = const LatLng(4.3300, 101.1500); // Kampar fallback
        _isLoadingLocation = false;
      });
    }
  }

  Future<void> _goToMyLocation() async {
    await _loadCurrentLocation();

    if (_currentLatLng == null || _mapController == null) return;

    _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: _currentLatLng!,
          zoom: 15,
        ),
      ),
    );
  }

  Future<void> _searchLocation() async {
    final query = _searchController.text.trim();

    if (query.isEmpty) {
      return;
    }

    try {
      final locations = await locationFromAddress(query);

      if (locations.isEmpty) {
        return;
      }

      final target = LatLng(
        locations.first.latitude,
        locations.first.longitude,
      );

      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: target,
            zoom: 15,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Location search failed: $e'),
        ),
      );
    }
  }

  bool _isReportRecent(Map<String, dynamic> data) {
    final createdAt = data['createdAt'];

    if (createdAt == null || createdAt is! Timestamp) {
      return false;
    }

    final reportTime = createdAt.toDate();
    final difference = DateTime.now().difference(reportTime);

    return difference.inHours <= 24;
  }

  bool _shouldShowFloodEvent(Map<String, dynamic> data) {
    final confirmCount = data['confirmCount'] ?? 0;
    final denyCount = data['denyCount'] ?? 0;

    return _isReportRecent(data) && denyCount <= confirmCount;
  }

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'moderate':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.blueGrey;
    }
  }

  double _severityRadiusKm(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return 5.0;
      case 'moderate':
        return 3.0;
      case 'low':
        return 1.0;
      default:
        return 2.0;
    }
  }

  BitmapDescriptor _markerIcon(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);
      case 'moderate':
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);
      case 'low':
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
      default:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet);
    }
  }

  String _formatTime(dynamic createdAt) {
    if (createdAt == null || createdAt is! Timestamp) {
      return 'Unknown time';
    }

    final dateTime = createdAt.toDate();

    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
        '${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildModeCard() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _isFloodMode = false;
                    _showLegend = false;
                    _selectedEvent = null;
                  });
                },
                icon: const Icon(Icons.my_location),
                label: const Text('Normal'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: !_isFloodMode ? Colors.blue : Colors.grey,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _isFloodMode = true;
                    _showLegend = false;
                  });
                },
                icon: const Icon(Icons.flood),
                label: const Text('Flood Events'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isFloodMode ? Colors.red : Colors.grey,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchCard() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 6,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search,
              color: Colors.blue,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Search location',
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _searchLocation(),
              ),
            ),
            TextButton(
              onPressed: _searchLocation,
              child: const Text('Go'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendCard() {
    Widget item(Color color, String label) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_pin,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(label),
        ],
      );
    }

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            item(Colors.green, 'Low'),
            item(Colors.orange, 'Moderate'),
            item(Colors.red, 'High'),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.my_location,
                  color: Colors.blue,
                ),
                SizedBox(width: 4),
                Text('You'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendToggleCard() {
    return Align(
      alignment: Alignment.centerRight,
      child: Card(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            setState(() {
              _showLegend = !_showLegend;
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _showLegend ? Icons.visibility_off : Icons.info_outline,
                  color: Colors.red,
                ),
                const SizedBox(width: 6),
                Text(
                  _showLegend ? 'Hide Legend' : 'Show Legend',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedEventCard() {
    final event = _selectedEvent;

    if (event == null) {
      return const SizedBox.shrink();
    }

    final severity = event['severity'] ?? 'Unknown';
    final color = _severityColor(severity);
    final imageUrl = event['imageUrl'];

    return Positioned(
      left: 12,
      right: 12,
      bottom: 18,
      child: Card(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        elevation: 6,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (imageUrl != null && imageUrl.toString().isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      imageUrl,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                if (imageUrl != null && imageUrl.toString().isNotEmpty)
                  const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.flood,
                      color: color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$severity Flood Event',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedEvent = null;
                        });
                      },
                      child: const Text('Close'),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  event['locationName'] ?? 'Unknown location',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  event['description'] ?? 'No description',
                ),
                const SizedBox(height: 10),
                Text(
                  'Reported at: ${_formatTime(event['createdAt'])}',
                ),
                const SizedBox(height: 6),
                Text(
                  'Confirm: ${event['confirmCount'] ?? 0} | Deny: ${event['denyCount'] ?? 0}',
                ),
                const SizedBox(height: 6),
                Text(
                  'Risk radius: ${_severityRadiusKm(severity).toStringAsFixed(0)} km',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingLocation || _currentLatLng == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance.collection('flood_reports').snapshots(),
      builder: (context, snapshot) {
        final Set<Marker> markers = {};
        final Set<Circle> circles = {};

        if (_isFloodMode && snapshot.hasData) {
          final docs = snapshot.data!.docs;

          for (final doc in docs) {
            final data = doc.data() as Map<String, dynamic>;

            final latitude = data['latitude'];
            final longitude = data['longitude'];

            if (latitude == null || longitude == null) {
              continue;
            }

            if (!_shouldShowFloodEvent(data)) {
              continue;
            }

            final locationName = data['locationName'] ?? 'Unknown location';
            final description = data['description'] ?? 'No description';
            final severity = data['severity'] ?? 'Unknown';
            final confirmCount = data['confirmCount'] ?? 0;
            final denyCount = data['denyCount'] ?? 0;
            final imageUrl = data['imageUrl'];

            final position = LatLng(
              (latitude as num).toDouble(),
              (longitude as num).toDouble(),
            );

            final color = _severityColor(severity);
            final radiusKm = _severityRadiusKm(severity);

            markers.add(
              Marker(
                markerId: MarkerId(doc.id),
                position: position,
                icon: _markerIcon(severity),
                infoWindow: InfoWindow(
                  title: locationName,
                  snippet: '$severity flood event',
                ),
                onTap: () {
                  setState(() {
                    _selectedEvent = {
                      'id': doc.id,
                      'locationName': locationName,
                      'description': description,
                      'severity': severity,
                      'confirmCount': confirmCount,
                      'denyCount': denyCount,
                      'createdAt': data['createdAt'],
                      'imageUrl': imageUrl,
                      'radiusKm': radiusKm,
                    };
                  });
                },
              ),
            );

            circles.add(
              Circle(
                circleId: CircleId(doc.id),
                center: position,
                radius: radiusKm * 1000,
                strokeColor: color,
                strokeWidth: 2,
                fillColor: color.withOpacity(0.16),
              ),
            );
          }
        }

        return Stack(
          children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _currentLatLng!,
                zoom: 15,
              ),
              markers: markers,
              circles: circles,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              onMapCreated: (controller) {
                _mapController = controller;
              },
              onTap: (_) {
                setState(() {
                  _selectedEvent = null;
                });
              },
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Column(
                children: [
                  _buildModeCard(),
                  const SizedBox(height: 8),

                  if (!_isFloodMode) _buildSearchCard(),

                  if (_isFloodMode) _buildLegendToggleCard(),

                  if (_isFloodMode && _showLegend) ...[
                    const SizedBox(height: 8),
                    _buildLegendCard(),
                  ],
                ],
              ),
            ),
            Positioned(
              right: 14,
              bottom: _selectedEvent != null ? 260 : 20,
              child: FloatingActionButton(
                mini: true,
                backgroundColor: Colors.white,
                foregroundColor: Colors.blue,
                onPressed: _goToMyLocation,
                child: const Icon(Icons.my_location),
              ),
            ),
            if (_isFloodMode && _selectedEvent != null)
              _buildSelectedEventCard(),
          ],
        );
      },
    );
  }
}

class RescueTab extends StatelessWidget {
  const RescueTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescueHomeScreen();
  }
}