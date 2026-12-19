
import 'package:flutter/material.dart';

import 'color.dart';
import 'screens/splash_screen.dart';
import 'services/tflite_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Load TFLite AI models asynchronously in the background so UI is not blocked
  TfliteService.loadModels().catchError((e) {
    debugPrint('WILDCARD AI MODEL INIT ERROR: $e');
  });

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('WILDCARD FLUTTER ERROR: ${details.exception}');
    debugPrintStack(stackTrace: details.stack);
  };

  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    debugPrint('WILDCARD ASYNC UNCAUGHT ERROR: $error');
    debugPrintStack(stackTrace: stack);
    return true; // Prevents process crash from unhandled async errors
  };

  runApp(const WildHackApp());
}

class WildHackApp extends StatelessWidget {
  const WildHackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WildCard',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const SplashScreen(),
      builder: (context, child) {
        return ColoredBox(
          color: const Color(0xFFF8F6EE),
          child: child ?? const Center(
            child: Text(
              'WILDCARD: No screen was returned',
              style: TextStyle(
                color: Color(0xFF24483B),
                fontSize: 18,
              ),
            ),
          ),
        );
      },
    );
  }
}