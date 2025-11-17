import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';


final Dio dio = Dio();

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'Weather Dashboard'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  String _index = "224147J";
  late Calculations calc;
  bool isLoading = false;
  bool isCached = false;
  Map<String, dynamic>? weatherData;
  String errorMessage = "";

  late final TextEditingController indexController;

  @override
  void initState() {
    super.initState();
    calc = Calculations(_index);
    indexController = TextEditingController(text: _index);
    loadCache();
  }

  Future<void> loadCache([String? index]) async {
    final key = 'weather_cache_${index ?? _index}';
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(key);
    if (jsonString != null) {
      final cachedData = jsonDecode(jsonString);
      setState(() {
        weatherData = cachedData;
        isCached = true;
      });
    } else {
      setState(() {
        // no cached data for this index
        weatherData = null;
        isCached = false;
      });
    }
  }

  Future<dynamic> getData(String url, {Map<String, dynamic>? queryParams}) async {
    setState(() {
      isLoading = true;
    });

    try {
      final response = await dio.get(url, queryParameters: queryParams);

      if (response.statusCode == 200) {
        final data = response.data;
        data['last_updated'] = DateTime.now().toString();

        // Save to SharedPreferences using an index-specific key
        final prefs = await SharedPreferences.getInstance();
        final key = 'weather_cache_$_index';
        prefs.setString(key, jsonEncode(data));

        setState(() {
          weatherData = data;
          isCached = false;
          isLoading = false;
        });

        return data;
      } else {
        throw Exception("Failed with code ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });

      // Fallback to cached data for this index
      final prefs = await SharedPreferences.getInstance();
      final key = 'weather_cache_$_index';
      final cached = prefs.getString(key);
      if (cached != null) {
        setState(() {
          weatherData = jsonDecode(cached);
          isCached = true;
        });
        return weatherData;
      }

      rethrow;
    }
  }

  void getWeatherData(double lat, double lon) async {
    try {
      final data = await getData(
        'https://api.open-meteo.com/v1/forecast',
        queryParams: {
          'latitude': lat,
          'longitude': lon,
          'current_weather': true,
        },
      );
      setState(() {
        errorMessage = "";
      });
    }
    catch (e) {
      setState(() {
        errorMessage = "Error fetching data ";
      });
    }
  }

  String getURL(double lat, double lon) {
    return 'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true';
  }


  @override
  Widget build(BuildContext context) {
    final cw = weatherData?['current_weather'];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
        centerTitle: true,
      ),

      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // TOP
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Index:", style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),

                TextField(
                  controller: indexController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    setState(() {
                      _index = v;
                      calc = Calculations(_index);
                    });
                    // load cached data for the new index (if any)
                    loadCache();
                  },
                ),

                const SizedBox(height: 12),

                Text(
                  "Latitude: ${calc.latitude}\nLongitude: ${calc.longitude}",
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),

          // CENTER
          Expanded(
            child: Center(
              child: isLoading
                  ? const CircularProgressIndicator()
                  : (weatherData == null
                  ? const SizedBox()
                  : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    isCached
                        ? Text("(Cached)",
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith( color: Theme.of(context).colorScheme.error),
                    )
                        : const SizedBox(),
                    Text("Last Update: ${weatherData!['last_updated']}" ,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    Text(
                      "Req URL: ${getURL(calc.latitude, calc.longitude)}",
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text("Latitude: ${weatherData!['latitude']}"),
                    Text("Longitude: ${weatherData!['longitude']}"),
                    if (cw?['temperature'] != null)
                      Text("Temperature: ${cw['temperature']} °C"),
                    if (cw?['windspeed'] != null)
                      Text("Wind Speed: ${cw['windspeed']} km/h"),
                    if (cw?['winddirection'] != null)
                      Text("Wind Direction: ${cw['winddirection']}°"),
                    if (cw?['weathercode'] != null)
                      Text("Weather Code: ${cw['weathercode']}"),
                    if (cw?['time'] != null)
                      Text("Time: ${cw['time']}"),
                  ],
                ),
              )),
            ),
          ),

          // ERROR MESSAGE
          if (errorMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 100),
              child: Center(
                child: Text(
                  errorMessage,
                  style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold, fontSize: 16 ),
                ),
              ),
            ),
        ],
      ),

      // FLOATING BUTTONS
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 10, right: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton(
              onPressed: () {
                setState(() {
                  weatherData = null;
                  errorMessage = "";
                });
              },
              child: const Icon(Icons.cancel_outlined),
            ),
            const SizedBox(width: 12),
            FloatingActionButton(
              onPressed: () {
                getWeatherData(calc.latitude, calc.longitude);
              },
              child: const Icon(Icons.sync_outlined),
            ),
          ],
        ),
      ),
    );
  }
}

class Calculations {
  final String _idx;
  final double latitude;
  final double longitude;

  Calculations(String index)
      : _idx = index,
        latitude = getLatitude(index),
        longitude = getLongitude(index);

  static double getLatitude(String index) {
    int firstTwo = int.parse(index.substring(0, 2));
    return 5 + (firstTwo / 10.0);
  }

  static double getLongitude(String index) {
    int nextTwo = int.parse(index.substring(2, 4));
    return 79 + (nextTwo / 10.0);
  }

  String getIndex() => _idx;
}
