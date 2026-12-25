import 'package:flutter/material.dart';
import 'app/app_controller.dart';
import 'app/app_router.dart';
import 'app/app_theme.dart';
import 'data/http_mess_repository.dart';
import 'data/local_mess_repository.dart';
import 'data/mess_repository.dart';
import 'data/serverpod_mess_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Pass deployed backend URL at build time:
  //   flutter run --dart-define=API_URL=http://127.0.0.1:8080
  //   flutter build apk --release --dart-define=API_URL=https://mess-meter-backend.onrender.com
  const apiUrl = String.fromEnvironment('API_URL', defaultValue: '');
  const serverpodUrl = String.fromEnvironment('SERVERPOD_URL', defaultValue: '');
  final MessRepository repository = apiUrl.isNotEmpty
      ? HttpMessRepository(baseUrl: apiUrl)
      : serverpodUrl.isNotEmpty
          ? ServerpodMessRepository(serverUrl: serverpodUrl)
          : LocalMessRepository();

  final controller = AppController(repository: repository);
  runApp(MessMeterApp(controller: controller));
}

class MessMeterApp extends StatelessWidget {
  const MessMeterApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mess-Meter Agent',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: AppRouter(controller: controller),
    );
  }
}
