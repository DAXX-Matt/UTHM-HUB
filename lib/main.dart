import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'firebase_options.dart';
import 'auth_gate.dart';

Future<void> main() async {
  // Run the whole app inside a guarded zone so any uncaught async error
  // is reported in one place instead of silently killing the app. When
  // you add Crashlytics or Sentry later, forward these two hooks to it.
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // Framework (build/layout/paint) errors.
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    };

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e, s) {
      // Show a readable screen instead of a blank crash if Firebase
      // can't start (bad config, no network on first run, etc.).
      debugPrint('Firebase init failed: $e\n$s');
      runApp(const _StartupErrorApp());
      return;
    }

    runApp(const UthmHubApp());
  }, (error, stack) {
    debugPrint('Uncaught zone error: $error\n$stack');
  });
}

class UthmHubApp extends StatelessWidget {
  const UthmHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UTHM Hub',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: '/',
      routes: {
        '/': (context) => const AuthGate(),
      },
    );
  }
}

/// Minimal fallback shown when the app can't start up.
class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.cloud_off, size: 48),
                SizedBox(height: 16),
                Text(
                  "Couldn't connect to the service.\n"
                  'Please check your internet connection and reopen the app.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
