import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

import 'firebase_options.dart';
import 'screens/session_gate.dart';
import 'core/providers/photo_state.dart';

import 'package:provider/provider.dart';

import 'core/providers/auth_state.dart';
import 'core/providers/garden_state.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthState()),
        ChangeNotifierProvider(create: (_) => GardenState()),
        ChangeNotifierProvider(create: (_) => PhotoState()),
      ],
      child: const GardenPlannerApp(),
    ),
  );
}

class GardenPlannerApp extends StatelessWidget {
  const GardenPlannerApp({super.key, this.navigatorObservers, this.home});
  final Widget? home;
  final List<NavigatorObserver>? navigatorObservers;

  static FirebaseAnalytics analytics = FirebaseAnalytics.instance;
  static FirebaseAnalyticsObserver observer = FirebaseAnalyticsObserver(
    analytics: analytics,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Garden Planner',
      debugShowCheckedModeBanner: false,
      navigatorObservers: navigatorObservers ?? [observer],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          primary: const Color(0xFF2E7D32),
        ),
        useMaterial3: true,
      ),
      home: home ?? const SessionGate(),
    );
  }
}
