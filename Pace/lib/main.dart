import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_screen.dart';
import 'services/app_config.dart';
import 'services/assignment_controller.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ja_JP');

  final notifications = NotificationService();
  await notifications.initialize();

  SupabaseClient? supabase;
  if (AppConfig.hasSupabaseConfig) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
    );
    supabase = Supabase.instance.client;
  }

  final controller = AssignmentController(
    notifications: notifications,
    supabase: supabase,
  );
  await controller.initialize();
  runApp(PaceApp(controller: controller));
}

class PaceApp extends StatelessWidget {
  const PaceApp({required this.controller, super.key});

  final AssignmentController controller;

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xff3265d4);
    return MaterialApp(
      title: 'Pace - 提出物リスト',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ja', 'JP'),
      supportedLocales: const [Locale('ja', 'JP')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: blue),
        scaffoldBackgroundColor: const Color(0xfff5f8fd),
        useMaterial3: true,
        fontFamily: 'Noto Sans JP',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xfff5f8fd),
          foregroundColor: Color(0xff142c4f),
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xffffffff),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xffdce5f1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xffdce5f1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: blue, width: 1.5),
          ),
        ),
      ),
      home: HomeScreen(controller: controller),
    );
  }
}
