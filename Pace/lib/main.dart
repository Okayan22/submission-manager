import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/assignment_controller.dart';
import 'services/notification_service.dart';
import 'theme/due_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ja_JP');

  final notifications = NotificationService();
  await notifications.initialize();

  final controller = AssignmentController(notifications);
  await controller.initialize();
  runApp(DueApp(controller: controller));
}

class DueApp extends StatelessWidget {
  const DueApp({required this.controller, super.key});

  final AssignmentController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Due - 提出物リスト',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ja', 'JP'),
      supportedLocales: const [Locale('ja', 'JP')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: DueTheme.light,
      home: HomeScreen(controller: controller),
    );
  }
}
