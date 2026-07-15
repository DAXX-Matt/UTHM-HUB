import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'dashboard_screen.dart';
import 'welcome_screen.dart';
import 'presence_service.dart';
import 'notification_service.dart';
import 'firestore_service.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasData) {
          // Logged in -> make sure the profile doc exists (Google sign-in can
          // reach here before its doc is created), then start presence
          // heartbeat + push notification token.
          FirestoreService().ensureCurrentUserDoc();
          PresenceService().start(snapshot.data!.uid);
          NotificationService().init(snapshot.data!.uid);
          return const DashboardScreen();
        }
        return const WelcomeScreen();
      },
    );
  }
}
