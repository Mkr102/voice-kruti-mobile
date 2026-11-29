import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://rjovwlbovyrgkwqxhnvi.supabase.co',
    anonKey: 'sb_publishable_yc6FOe3aGKeWRHkveqVkFQ_FDF3yVzg',
  );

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
