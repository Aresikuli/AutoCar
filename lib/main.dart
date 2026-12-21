import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'controller.dart';
import 'dashboard.dart';
import 'radar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final rover = Rover(await SharedPreferences.getInstance());
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AutoCar',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xff091019),
        colorScheme: ColorScheme.fromSeed(
          seedColor: mint,
          brightness: Brightness.dark,
        ).copyWith(primary: mint, surface: panel),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: panel,
          indicatorColor: Color(0xff245449),
        ),
      ),
      home: Dashboard(rover),
    ),
  );
}
