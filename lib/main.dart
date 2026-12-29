import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/notifications/push_service.dart';
import 'features/splash/splash_intro.dart';
import 'firebase_options.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _secureErrorsAndLogs();
  // Dark status-bar icons because the whole app has a white background.
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  runApp(const MediConnectApp());
}

/// Release builds: no log output (debug messages can contain names, ids or
/// Firestore errors), no stack traces or red error screens shown to users.
/// Debug builds keep everything for development.
void _secureErrorsAndLogs() {
  if (!kReleaseMode) return;
  debugPrint = (String? message, {int? wrapWidth}) {};
  FlutterError.onError = (FlutterErrorDetails details) {
    // Swallowed on purpose in release: nothing sensitive reaches logcat.
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    return true; // handled: keep the app running instead of crashing
  };
  ErrorWidget.builder = (FlutterErrorDetails details) => const Material(
        color: Colors.transparent,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Something went wrong on this screen. Please go back and try again.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
}

/// Connects to Firebase; runs while the opening animation plays.
Future<void> startFirebase() async {
  final FirebaseApp app = await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('Firebase connected: ${app.options.projectId}');
}

class MediConnectApp extends StatelessWidget {
  const MediConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediConnect',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: PushService.messengerKey,
      theme: AppTheme.light,
      home: SplashIntro(start: startFirebase, next: () => const AuthGate()),
    );
  }
}

