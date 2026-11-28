import 'package:flutter/material.dart';
import 'main_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VoiceKrutiMobileApp());
}

class VoiceKrutiMobileApp extends StatelessWidget {
  const VoiceKrutiMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Voice to Kruti Dev 010',
      theme: ThemeData.dark(useMaterial3: true),
      home: const VoiceKrutiMainScreen(),
    );
  }
}
