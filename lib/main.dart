import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const QRBotApp());
}

class QRBotApp extends StatelessWidget {
  const QRBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QRBot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
